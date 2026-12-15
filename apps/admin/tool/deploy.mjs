import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'
import { get } from 'node:https'
import { buffer } from 'node:stream/consumers'
import { pathToFileURL } from 'node:url'
import { setTimeout as delay } from 'node:timers/promises'
import { worker } from './worker.mjs'

export function servingVersion(deployments) {
  if (!Array.isArray(deployments)) throw Error('Malformed Cloudflare response')
  if (!deployments.length) return null
  const versions = deployments[0].versions
  if (versions?.length !== 1 || versions[0].percentage !== 100 || !versions[0].version_id)
    throw Error('Refusing to replace split or unknown Worker traffic')
  return versions[0].version_id
}

export async function liveDigest(name, api) {
  const base = '/workers/scripts/' + name
  const data = await api(base + '/deployments', true)
  if (data === null) return null
  const id = servingVersion(data.deployments)
  if (!id) return null
  const version = await api(base + '/versions/' + encodeURIComponent(id))
  if (version.id !== id) throw Error('Unexpected Cloudflare version')
  const message = version.annotations?.['workers/message'] || ''
  return /^edaya-sha256:[a-f0-9]{64}$/.test(message) ? message.slice('edaya-sha256:'.length) : null
}

async function api(path, allowMissing = false) {
  const { CLOUDFLARE_ACCOUNT_ID: account, CLOUDFLARE_API_TOKEN: token } = process.env
  if (!account || !token) throw Error('Configure the Cloudflare account ID and deployment token')
  const response = await fetch('https://api.cloudflare.com/client/v4/accounts/' + encodeURIComponent(account) + path,
    { headers: { Authorization: 'Bearer ' + token }, signal: AbortSignal.timeout(15000) })
  const body = await response.json()
  if (allowMissing && response.status === 404 && body.errors?.some(e => e.code === 10007)) return null
  if (!response.ok || !body.success) throw Error('Worker lookup failed (HTTP ' + response.status + ')')
  return body.result
}

// Cloudflare Web Analytics can inject one empty script immediately before
// </body>. Match only its known attributes and leave every other byte intact.
const analyticsBeacon = new RegExp([
  '<script type="module"',
  String.raw`src="https://static\.cloudflareinsights\.com/beacon\.min\.js/v[a-f0-9]+"`,
  'integrity="sha512-[A-Za-z0-9+/]{86}=="',
  String.raw`data-cf-beacon='\{[^'<>]*\}'`,
  String.raw`crossorigin="anonymous"></script>\n(?=</body>)`,
].join(' '))

function requestAsset(host, path) {
  // Node fetch rewrites Sec-Fetch-Mode to 'cors'. The SPA fallback must
  // receive a navigation request, while missing scripts must return errors.
  return new Promise((accept, reject) => {
    get({ hostname: host, path, signal: AbortSignal.timeout(20000),
      headers: path === '/users' ? { Accept: 'text/html', 'Sec-Fetch-Mode': 'navigate' } : {},
    }, accept).on('error', reject)
  })
}

export async function smoke(host, manifest, request = requestAsset) {
  for (const path of [
    '/users', '/flutter_bootstrap.js', '/main.dart.js',
    '/main.dart.mjs', '/main.dart.wasm', '/assets/FontManifest.json',
  ]) {
    const response = await request(host, path)
    const file = path === '/users' ? '/index.html' : path
    const expected = manifest['.release/admin/web' + file]
    const type = response.headers['content-type']?.split(';')[0].trim().toLowerCase()
    if (response.statusCode !== 200 || (file === '/index.html' && type !== 'text/html') ||
        (path.endsWith('.wasm') && type !== 'application/wasm')) {
      response.destroy()
      throw Error(`Unexpected Admin ${path} response (HTTP ${response.statusCode}, ${type})`)
    }
    const hash = createHash('sha256')
    if (file === '/index.html') {
      const bytes = await buffer(response)
      if (createHash('sha256').update(bytes).digest('hex') === expected) continue
      // Latin-1 maps each byte to one character, preserving the original UTF-8 bytes.
      hash.update(bytes.toString('latin1').replace(analyticsBeacon, ''), 'latin1')
    } else {
      for await (const chunk of response) hash.update(chunk)
    }
    const actual = hash.digest('hex')
    if (actual !== expected)
      throw Error(`Admin ${path} SHA-256 mismatch (expected ${expected}, received ${actual})`)
  }
}

export async function publishAdmin(target, report, { lookup, upload, verify, pause = delay }) {
  const config = worker(target)
  if (!report.release || report.application !== 'admin' || report.environment !== target ||
      !/^[a-f0-9]{64}$/.test(report.webDigest)) throw Error('Invalid Admin release')
  const changed = await liveDigest(config.name, lookup) !== report.webDigest
  if (changed) await upload(target, report.webDigest)
  for (let attempt = 0; ; attempt++) {
    try {
      if (await liveDigest(config.name, lookup) !== report.webDigest) throw Error('Worker rollout incomplete')
      await verify(config.domains[0], report.artifacts.web_admin)
      return changed
    } catch (error) {
      if (attempt === 5) throw error
      await pause(5000)
    }
  }
}
if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const report = JSON.parse(readFileSync('.ci-evidence/qualification.json'))
  const changed = await publishAdmin(process.env.TARGET, report, {
    lookup: api,
    verify: smoke,
    upload: (target, digest) => execFileSync('node_modules/.bin/cf', [
      'deploy', resolve('.release/admin/web'), '--mode', target, '--message', 'edaya-sha256:' + digest,
    ], { cwd: resolve('apps/admin'), stdio: 'inherit' }),
  })
  console.log(changed ? 'Deployed Admin' : 'Admin unchanged', report.webDigest)
}

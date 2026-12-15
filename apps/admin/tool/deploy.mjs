import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'
import { get } from 'node:https'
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

async function smoke(host, manifest) {
  for (const path of [
    '/users', '/flutter_bootstrap.js', '/main.dart.js',
    '/main.dart.mjs', '/main.dart.wasm', '/assets/FontManifest.json',
  ]) {
    // Node fetch rewrites Sec-Fetch-Mode to 'cors'. The SPA fallback must
    // receive a navigation request, while missing scripts must return errors.
    const response = await new Promise((accept, reject) => {
      get({ hostname: host, path, signal: AbortSignal.timeout(20000),
        headers: path === '/users' ? { Accept: 'text/html', 'Sec-Fetch-Mode': 'navigate' } : {},
      }, accept).on('error', reject)
    })
    const file = path === '/users' ? '/index.html' : path
    const hash = createHash('sha256')
    for await (const chunk of response) hash.update(chunk)
    if (path.endsWith('.wasm') && response.headers['content-type']?.split(';')[0] !== 'application/wasm')
      throw Error('Unexpected Wasm content type for ' + path)
    if (response.statusCode !== 200 || hash.digest('hex') !== manifest['.release/admin/web' + file])
      throw Error('Unexpected response from Admin ' + path)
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

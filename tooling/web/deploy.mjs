import { execFileSync } from 'node:child_process'
import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'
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

export async function publishWeb(app, target, report, { lookup, upload, pause = delay }) {
  const config = worker(app, target)
  if (report.release !== true || report.application !== app || report.environment !== target ||
      !report.artifacts?.['web_' + app]?.['.release/' + app + '/web/index.html'] ||
      !/^[a-f0-9]{64}$/.test(report.webDigest)) throw Error('Invalid web release')
  const changed = await liveDigest(config.name, lookup) !== report.webDigest
  if (changed) await upload(target, report.webDigest)
  for (let attempt = 0; ; attempt++) {
    try {
      if (await liveDigest(config.name, lookup) !== report.webDigest) throw Error('Worker rollout incomplete')
      return changed
    } catch (error) {
      if (attempt === 5) throw error
      await pause(5000)
    }
  }
}
if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const report = JSON.parse(readFileSync('.ci-evidence/qualification.json'))
  const app = process.env.MOBILE_APP
  const changed = await publishWeb(app, process.env.TARGET, report, {
    lookup: api,
    upload: (target, digest) => execFileSync('node_modules/.bin/cf', [
      'deploy', resolve('.release', app, 'web'), '--mode', target, '--message', 'edaya-sha256:' + digest,
    ], { cwd: resolve('tooling/web'), stdio: 'inherit' }),
  })
  console.log(changed ? 'Deployed' : 'Verified existing', worker(app, process.env.TARGET).name, report.webDigest)
}

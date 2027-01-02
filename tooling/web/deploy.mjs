import { execFileSync } from 'node:child_process'
import { appendFileSync, readFileSync } from 'node:fs'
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

export async function liveWorker(name, api) {
  const base = '/workers/scripts/' + name
  const data = await api(base + '/deployments', true)
  if (data === null) return null
  const id = servingVersion(data.deployments)
  if (!id || !data.deployments[0].id) throw Error('Missing active deployment identity')
  const version = await api(base + '/versions/' + encodeURIComponent(id))
  if (version.id !== id) throw Error('Unexpected Cloudflare version')
  const message = version.annotations?.['workers/message'] || ''
  const digest = /^edaya-sha256:[a-f0-9]{64}$/.test(message) ? message.slice('edaya-sha256:'.length) : null
  return { deployment: data.deployments[0].id, version: id, digest }
}

export async function liveDigest(name, api) {
  return (await liveWorker(name, api))?.digest ?? null
}

export async function api(path, allowMissing = false) {
  const { CLOUDFLARE_ACCOUNT_ID: account, CLOUDFLARE_API_TOKEN: token } = process.env
  if (!account || !token) throw Error('Configure the Cloudflare account ID and deployment token')
  const response = await fetch('https://api.cloudflare.com/client/v4/accounts/' + encodeURIComponent(account) + path,
    { headers: { Authorization: 'Bearer ' + token }, signal: AbortSignal.timeout(15000) })
  const body = await response.json()
  if (allowMissing && response.status === 404 && body.errors?.some(e => e.code === 10007)) return null
  if (!response.ok || !body.success) throw Error('Worker lookup failed (HTTP ' + response.status + ')')
  return body.result
}

export async function publishWeb(app, target, report, { lookup, upload, approval, pause = delay }) {
  const config = worker(app, target)
  if (report.release !== true || report.application !== app || report.environment !== target ||
      !report.artifacts?.['web_' + app]?.['.release/' + app + '/web/index.html'] ||
      !/^[a-f0-9]{64}$/.test(report.webDigest)) throw Error('Invalid web release')
  const active = await liveWorker(config.name, lookup)
  // A rollback may serve the old version again under a new deployment ID.
  const previous = active ? active.deployment + ':' + active.version : 'absent'
  if (report.attempt !== '1' || !/^[1-9][0-9]*$/.test(report.runId) ||
      approval !== [config.name, report.runId, report.webDigest, previous].join(':'))
    throw Error('Missing approval for this Worker, run, artifact or active deployment')
  return rollout(config.name, target, report.webDigest, active, {lookup, upload, pause})
}

export async function rollout(name, target, digest, active, {lookup, upload, pause = delay}) {
  const changed = active?.digest !== digest
  if (changed) await upload(target, digest)
  for (let attempt = 0; ; attempt++) {
    try {
      const current = await liveWorker(name, lookup)
      if (current?.digest !== digest) throw Error('Worker rollout incomplete')
      return { worker: name, changed, ...current }
    } catch (error) {
      if (attempt === 5) throw error
      await pause(5000)
    }
  }
}
if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const report = JSON.parse(readFileSync('.ci-evidence/qualification.json'))
  const app = process.env.MOBILE_APP
  const result = await publishWeb(app, process.env.TARGET, report, {
    lookup: api,
    approval: process.env.EDAYA_WEB_PUBLICATION,
    upload: (target, digest) => execFileSync('node_modules/.bin/cf', [
      'deploy', resolve('.release', app, 'web'), '--mode', target, '--message', 'edaya-sha256:' + digest,
    ], { cwd: resolve('tooling/web'), stdio: 'inherit' }),
  })
  appendFileSync(process.env.GITHUB_OUTPUT, 'result=' + JSON.stringify(result) + '\n')
  console.log(result.changed ? 'Deployed' : 'Verified existing', result.worker, result.digest)
}

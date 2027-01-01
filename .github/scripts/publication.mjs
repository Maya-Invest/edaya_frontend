import { appendFileSync, readFileSync, writeFileSync } from 'node:fs'
import { pathToFileURL } from 'node:url'
import { webApps, worker } from '../../tooling/web/worker.mjs'

const env = process.env
const targets = ['android_guardian', 'ios_guardian', 'android_teacher', 'ios_teacher', ...webApps.map(app => 'web_' + app)]
const hex = /^[a-f0-9]{64}$/
async function github(path, body) {
  const response = await fetch('https://api.github.com/repos/' + env.GITHUB_REPOSITORY + '/' + path, {
    method: body ? 'POST' : 'GET',
    headers: { Authorization: 'Bearer ' + env.GH_TOKEN, 'Content-Type': 'application/json' },
    body: body && JSON.stringify(body),
  })
  if (!response.ok) throw Error('Publication state unavailable (HTTP ' + response.status + ')')
  return response.json()
}

export function destinationsFor(app, requested) {
  const keys = targets.filter(key => key.endsWith('_' + app))
  if (!keys.length) throw Error('Unknown release application')
  if (!requested) return keys
  // A web-only release must not depend on either store's history.
  const native = requested.includes('android') || requested.includes('ios')
  return keys.filter(key => key.startsWith('web_') ? requested.includes('web') : native)
}

export async function latest(key, target, api = github) {
  if (!targets.includes(key) || !['staging', 'production'].includes(target)) throw Error('Unknown publication destination')
  const task = 'flutter-' + key
  // Dedicated tasks are recorded only after the destination reports success.
  const rows = await api('deployments?environment=' + target + '&task=' + task + '&per_page=1')
  if (!Array.isArray(rows)) throw Error('Invalid publication response')
  if (!rows.length) return null
  const record = rows[0]
  const receipt = typeof record.payload === 'string' ? JSON.parse(record.payload) : record.payload
  if (record.environment !== target || record.task !== task || receipt?.key !== key ||
      receipt.source !== record.sha || !hex.test(receipt.input) || !hex.test(receipt.digest))
    throw Error('Unrecognized publication receipt')
  return receipt
}

export async function guard(key, plan, api = github, storeBuild = env.EDAYA_STORE_BUILD) {
  const { context, apps } = plan
  const [platform, app] = key.split('_')
  const branch = context.target === 'production' ? 'main' : 'staging'
  if (context.mode !== 'release' || context.app !== app || !apps[app].build[platform] ||
      (await api('git/ref/heads/' + branch)).object.sha !== context.source)
    throw Error('Superseded or ineligible release')
  const prior = await latest(key, context.target, api)
  if (platform !== 'web') {
    if (prior?.input === apps[app].hashes[platform]) return false
    // A faster qualification on the other branch can publish a higher number
    // before this release acquires the shared app/store lock.
    const other = await latest(key, context.target === 'production' ? 'staging' : 'production', api)
    if (!validStoreBuild(storeBuild) || [prior, other].some(receipt => receipt &&
        (!validStoreBuild(receipt.build) || Number(receipt.build) >= Number(storeBuild))))
      throw Error('Obsolete or invalid store allocation. Dispatch a fresh approved run at the current branch tip.')
  }
  return true
}

const validStoreBuild = value => /^[1-9][0-9]{0,7}$/.test(value) && Number(value) <= 99989999

export function bindStoreBuild(input, context, number) {
  if (!validStoreBuild(number) ||
      input.release !== true || 'storeBuild' in input || context.mode !== 'release' ||
      input.runId !== context.run || input.attempt !== context.attempt ||
      input.environment !== context.target || input.sourceCommit !== context.source ||
      input.backendCommit !== context.backend)
    throw Error('Invalid store build or prepared inputs')
  return { ...input, storeBuild: Number(number) }
}

async function run() {
  const [, , command] = process.argv
  if (command === 'history') {
    const { app, tasks } = JSON.parse(env.CI_CONTEXT)
    const keys = destinationsFor(app, tasks[app])
    const rows = await Promise.all(keys.map(async key => [key, await latest(key, env.TARGET)]))
    writeFileSync('.ci-evidence/history.json', JSON.stringify(Object.fromEntries(rows)))
    return
  }
  const plan = JSON.parse(env.CI_PLAN)
  const { context } = plan
  const key = env.PLATFORM + '_' + env.MOBILE_APP
  if (context.app !== env.MOBILE_APP || context.run !== env.GITHUB_RUN_ID || context.attempt !== env.GITHUB_RUN_ATTEMPT ||
      context.source !== env.GITHUB_SHA || context.target !== env.TARGET || context.mode !== 'release' ||
      env.GITHUB_REF !== 'refs/heads/' + (env.TARGET === 'production' ? 'main' : 'staging'))
    throw Error('Wrong publication identity')
  if (command === 'bind') {
    const file = '.ci-evidence/prepared.json'
    if (!plan.reserve || !['guardian', 'teacher'].includes(env.MOBILE_APP))
      throw Error('Unplanned native release')
    const input = bindStoreBuild(JSON.parse(readFileSync(file)), context, env.EDAYA_STORE_BUILD)
    writeFileSync(file, JSON.stringify(input))
    return
  }
  if (command === 'guard' || command === 'confirm') {
    const publish = await guard(key, plan)
    if (command === 'confirm') {
      if (!publish) throw Error('Publication state changed during setup')
      return
    }
    appendFileSync(env.GITHUB_OUTPUT, 'publish=' + publish + '\n')
    if (!publish) console.log(key + ' already published')
    return
  }
  if (command !== 'record') throw Error('Invalid publication command')
  const report = JSON.parse(readFileSync('.ci-evidence/qualification.json'))
  const files = report.artifacts[key]
  const digest = env.PLATFORM === 'web' ? report.webDigest :
    Object.entries(files).find(([path]) => path.endsWith(env.PLATFORM === 'ios' ? '.ipa' : '.aab'))?.[1]
  const input = plan.apps[env.MOBILE_APP].hashes[env.PLATFORM]
  if (!hex.test(digest) || !hex.test(input) || report.application !== env.MOBILE_APP ||
      report.release !== true || report.environment !== context.target || report.backendCommit !== context.backend ||
      report.runId !== context.run || report.attempt !== context.attempt || report.sourceCommit !== context.source)
    throw Error('Publication does not match qualification')
  const payload = { key, input, digest, source: context.source, run: context.run,
    attempt: context.attempt, build: env.PLATFORM === 'web' ? undefined : report.storeBuild }
  const result = env.PLATFORM === 'web' ? JSON.parse(env.WEB_RESULT) : undefined
  const action = await recordPublication(payload, context.target, result)
  appendFileSync(env.GITHUB_STEP_SUMMARY, key + ' ' + action + ' `' + digest + '`\n')
}

export async function recordPublication(payload, target, result, api = github) {
  const { key, input, digest, source } = payload
  if (key.startsWith('web_')) {
    if (result?.worker !== worker(key.slice(4), target).name || result.digest !== digest ||
        typeof result.changed !== 'boolean' || !result.deployment || !result.version)
      throw Error('Missing or mismatched Worker publication result')
    const { worker: name, deployment, version, changed: uploaded } = result
    if (!uploaded) {
      const prior = await latest(key, target, api)
      if (prior?.input === input && prior.digest === digest && prior.worker === name &&
          prior.deployment === deployment && prior.version === version)
        return 'verified existing release'
    }
    payload = { ...payload, worker: name, deployment, version, uploaded }
  }
  const record = await api('deployments', { task: 'flutter-' + key, environment: target,
    ref: source, payload, auto_merge: false, required_contexts: [],
    production_environment: target === 'production' })
  if (!record.id) throw Error('Missing deployment receipt ID')
  await api('deployments/' + record.id + '/statuses', { state: 'success', auto_inactive: false })
  return result?.changed === false ? 'verified existing release and recorded receipt' : 'published'
}
if (import.meta.url === pathToFileURL(process.argv[1]).href) await run()

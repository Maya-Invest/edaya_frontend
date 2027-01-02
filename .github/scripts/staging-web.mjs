// Promote only the static files checked in the same repository's dev PR.
// No code from an artifact runs in the staging job.
import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { appendFileSync, readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { resolve, relative } from 'node:path'
import { pathToFileURL } from 'node:url'
import { changedPaths, impact } from './gate.mjs'
import { pin } from './release.mjs'
import { latest, recordPublication } from './publication.mjs'
import { worker } from '../../tooling/web/worker.mjs'
import { api, liveWorker, rollout } from '../../tooling/web/deploy.mjs'

const repo = 'Maya-Invest/edaya_frontend'
const apps = ['admin','staff']
const git = (...args) => execFileSync('git', args, {encoding:'utf8'}).trim()
const read = path => JSON.parse(readFileSync(path))
const hash = bytes => createHash('sha256').update(bytes).digest('hex')
const revision = /^[a-f0-9]{40}$/
const env = process.env
function check(ok, message) {
  if (!ok) throw Error(message)
}

export function appsFor(paths) {
  check(paths, 'Cannot determine changed files')
  if (!paths.length) return []
  const {tasks} = impact(paths)
  return apps.filter(app => tasks[app]?.includes('web'))
}

export function plan({sha, tip, before, tree, pr, runs, forced, apps: selected}) {
  check(!forced && sha === tip && pr?.merge_commit_sha === sha && pr.merged_at &&
    pr.head.ref === 'dev' && pr.base.ref === 'staging' && pr.head.repo.full_name === repo &&
    pr.base.repo.full_name === repo && [sha, before, tree, pr.head.sha].every(s => revision.test(s)),
    'Expected the current merged dev to staging PR')
  // GitHub can return empty pull_requests arrays after merge. Match the PR
  // head, then verify the event number, base and tested tree inside the bundle.
  const checks = new Map()
  for (const run of runs) {
    check(run.event === 'pull_request' && run.head_branch === 'dev' && run.head_sha === pr.head.sha &&
      run.head_repository?.full_name === repo, 'Unexpected PR run source')
    if (!checks.has(run.path) || run.id > checks.get(run.path).id) checks.set(run.path, run)
  }
  check(checks.has('.github/workflows/staging-source.yml'), 'Missing staging source check')
  for (const run of checks.values()) {
    check(run.status === 'completed' && run.conclusion === 'success' &&
      Date.parse(run.updated_at) <= Date.parse(pr.merged_at), 'PR check missing or late: ' + run.path)
  }
  return selected.map(app => {
    const run = checks.get('.github/workflows/' + app + '-pr.yml')
    check(apps.includes(app) && run?.id && run.run_attempt, 'Missing web PR run')
    return {app, pr:pr.number, head:pr.head.sha, before, tree, run:run.id, attempt:run.run_attempt}
  })
}

export function bundle(app, dir) {
  check(apps.includes(app), 'Unexpected application')
  const files = {}
  const entries = readdirSync(dir, {recursive:true, withFileTypes:true})
  const paths = entries.filter(entry => {
    check(entry.isDirectory() || entry.isFile(), 'Unexpected web asset type')
    return entry.isFile()
  }).map(entry => relative(dir, resolve(entry.parentPath,entry.name))).sort()
  for (const path of paths) files['.release/' + app + '/web/' + path] = hash(readFileSync(resolve(dir,path)))
  for (const path of ['index.html','main.dart.js','main.dart.wasm','main.dart.mjs','flutter_bootstrap.js'])
    check(paths.includes(path), 'Missing ' + path)
  // Same webDigest as tooling/repo/lib/src/pipeline.dart.
  const tools = ['cloudflare.config.ts','worker.mjs','package-lock.json']
  return {digest:hash(JSON.stringify(['staging', files, ...tools.map(file => hash(readFileSync('tooling/web/' + file)))]))}
}

export function verifyBundle(expected, report, dir) {
  const wanted = {...expected, target:'staging', backend:pin.commit, schema:pin.schemaFingerprint,
    ...bundle(expected.app,dir)}
  for (const [key,value] of Object.entries(wanted))
    check(report[key] === value, 'PR artifact mismatch: ' + key)
}

function seal(app, event) {
  const pr = event.pull_request
  const inputs = read('.ci-evidence/prepared.json')
  check(env.GITHUB_EVENT_NAME === 'pull_request' && pr.head.repo.full_name === repo &&
    pr.base.ref === 'staging' && pr.head.ref === 'dev' && inputs.sourceCommit === env.GITHUB_SHA &&
    git('rev-parse','HEAD') === env.GITHUB_SHA && inputs.environment === 'staging' &&
    inputs.apiUrl === 'https://staging.api.edayaplus.com' && inputs.backendCommit === pin.commit &&
    inputs.schemaFingerprint === pin.schemaFingerprint && inputs.runId === env.GITHUB_RUN_ID &&
    inputs.attempt === env.GITHUB_RUN_ATTEMPT, 'Wrong web build identity')
  const record = {app, pr:pr.number, head:pr.head.sha, before:pr.base.sha, tree:git('rev-parse','HEAD^{tree}'),
    run:Number(env.GITHUB_RUN_ID), attempt:Number(env.GITHUB_RUN_ATTEMPT), target:'staging',
    backend:inputs.backendCommit, schema:inputs.schemaFingerprint, ...bundle(app,'.release/' + app + '/web')}
  writeFileSync('.ci-evidence/staging-web.json',JSON.stringify(record))
}

function github(path) {
  return JSON.parse(execFileSync('gh',['api','repos/' + repo + '/' + path], {encoding:'utf8'}))
}
function tip() { return github('git/ref/heads/staging').object.sha }

function select(event) {
  check(event.after === env.GITHUB_SHA && git('rev-parse','HEAD') === event.after, 'Checkout mismatch')
  const selected = appsFor(changedPaths(event.before,event.after))
  if (!selected.length) return []
  const prs = github('pulls?state=closed&base=staging&head=Maya-Invest:dev&sort=updated&direction=desc&per_page=30').filter(pr => pr.merge_commit_sha === event.after)
  check(prs.length === 1, 'Expected a single merged staging PR')
  const pr = prs[0]
  const runs = github('actions/runs?event=pull_request&head_sha=' + pr.head.sha + '&per_page=100')
  check(runs.total_count === runs.workflow_runs.length, 'Incomplete check history')
  return plan({sha:event.after, before:event.before, forced:event.forced, tree:git('rev-parse','HEAD^{tree}'),
    pr, tip:tip(), runs:runs.workflow_runs, apps:selected})
}

// The last manual receipts predate deployment IDs. Only those exact versions
// can bootstrap the first promotion. Subsequent runs use recorded IDs.
const initial = {
  admin:['89d7f8eb-7d4d-4161-9c82-c74b60aa96a4','a6de2599-6fb7-4029-8ea0-650df56978dc'],
  staff:['309da6c9-ee96-428c-a320-469e1eda76ee','4be4def9-f033-4fa5-b3b0-046023dda91c'],
}
export function verifyPrevious(app, prior, live) {
  const name = worker(app,'staging').name
  check(prior && live && live.worker === name && live.digest && prior.digest === live.digest, 'Unknown live Worker')
  const first = prior.source === '8d6e286aafc6ed6453da35c3784391e5c5113ebe' && !prior.worker
  // PR 29 published Admin before the in-place rename. Trust only that receipt
  // across the name change. The next successful receipt uses the current name.
  const renamed = app === 'admin' && name === 'edaya-staging-admin' &&
    prior.worker === 'edaya-webadmin-dart-staging' &&
    prior.source === '9db0c30316a8cb55b0fd8545b4c8660b31a24e43' &&
    prior.deployment === '38f35eab-1d88-407a-b251-a213137f6e89' &&
    prior.version === '71587a3f-40e9-483d-94eb-56e7e8dd60ce' &&
    prior.digest === 'c090a06e067d88f7c1f56b2aa2c3753439d1976ea27852ae557db09b0a098184'
  const [deployment,version] = first ? initial[app] : [prior.deployment,prior.version]
  check((first || renamed || prior.worker === name) && deployment === live.deployment && version === live.version,
    'Staging Worker changed outside the release')
}

async function publish(app, event) {
  const expected = select(event).find(x => x.app === app)
  check(expected && apps.includes(app), 'Not an affected staging application')
  const incoming = resolve(env.RUNNER_TEMP,'incoming')
  const dir = resolve(incoming,'.release',app,'web')
  const report = read(resolve(incoming,'.ci-evidence/staging-web.json'))
  verifyBundle(expected,report,dir)
  const name = worker(app,'staging').name
  const key = 'web_' + app
  const prior = await latest(key,'staging')
  const active = await liveWorker(name,api)
  verifyPrevious(app, prior, {...active,worker:name})
  check(tip() === event.after, 'Staging advanced')
  const result = await rollout(name,'staging',report.digest,active,{
    lookup:api,
    upload:() => execFileSync('node_modules/.bin/cf',[
      'deploy',dir,'--mode','staging','--message','edaya-sha256:' + report.digest,
    ],{cwd:resolve('tooling/web'),stdio:'inherit'}),
  })
  const action = await recordPublication({key, input:report.digest,digest:report.digest,source:event.after,
    run:env.GITHUB_RUN_ID,attempt:'1',pr:report.pr,qualifiedRun:report.run},'staging',result)
  appendFileSync(env.GITHUB_STEP_SUMMARY, name + ' ' + action + ' ' + result.version + ' from PR #' + report.pr + '\n')
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  check(env.GITHUB_REPOSITORY === repo,'Wrong repository')
  const event = read(env.GITHUB_EVENT_PATH)
  const command = process.argv[2]
  if (command === 'seal') seal(env.MOBILE_APP,event)
  else {
    check(env.GITHUB_EVENT_NAME === 'push' && env.GITHUB_REF === 'refs/heads/staging' &&
      env.GITHUB_RUN_ATTEMPT === '1' && !event.deleted && !event.created && !event.forced,'Not a staging merge')
    if (command === 'plan') appendFileSync(env.GITHUB_OUTPUT,'apps=' + JSON.stringify(select(event)) + '\n')
    else if (command === 'publish') await publish(env.MOBILE_APP,event)
    else throw Error('Unknown action')
  }
}

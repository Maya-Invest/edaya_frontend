import { appendFileSync } from 'node:fs'
import { pathToFileURL } from 'node:url'

// A skipped reusable workflow can leave a green run. Verify the exact graph
// for this entry independently of the qualification artifact.
export function validate(results, app, event, ref) {
  const protectedRef = ['refs/heads/main', 'refs/heads/staging'].includes(ref)
  const branch = event === 'push' && !protectedRef
  const pr = event === 'pull_request'
  const deploy = event === 'workflow_dispatch' || (event === 'push' && protectedRef)
  const entry = app === 'entry'
  const native = ['guardian', 'teacher'].includes(app)
  const integrated = native || app === 'admin'
  const platforms = native ? ['android', 'ios', 'web'] : ['web']
  const expected = new Set(['prepare', 'qualification'])
  if (!entry) {
    expected.add('quality')
    expected.add('unit')
  }
  if (pr && integrated) expected.add('rust')
  if (!branch && integrated) expected.add('integration')
  if (!branch || entry) for (const platform of platforms) expected.add(platform)
  if (deploy) {
    expected.add('browser')
    if (!entry) expected.add('release_checks')
    if (native) expected.add('reserve')
    for (const platform of platforms) expected.add('publish_' + platform)
  }
  for (const name of Object.keys(results))
    if (!expected.has(name)) throw Error('Unexpected job ' + name)
  for (const name of expected) {
    if (!Object.hasOwn(results, name)) throw Error('Missing job ' + name)
    // Show the original scheduling problem before any dependent skipped jobs.
    if (results[name]?.result === 'abandoned')
      throw Error(name + ' was abandoned by GitHub Actions. Check the runner annotations and re-run all jobs so the evidence belongs to one attempt.')
  }

  function requireJob(name, wanted = true) {
    const actual = results[name]?.result
    const expected = wanted ? 'success' : 'skipped'
    if (actual !== expected)
      throw Error('Unexpected result for ' + name + '. Expected ' + expected + ', got ' + actual)
  }
  requireJob('prepare')
  const {ctx, plan: encoded, release} = results.prepare.outputs
  const rust = pr && integrated ? results.rust.outputs?.revision : results.prepare.outputs.rust
  const context = JSON.parse(ctx)
  const {mode, selected, tasks} = context
  const publishingRef = protectedRef && release === 'true' &&
    (event === 'workflow_dispatch' || (event === 'push' && ref === 'refs/heads/staging'))
  const expectedMode = branch ? 'branch' : publishingRef ? 'release' : 'pr'
  if ((!branch && !deploy && event !== 'pull_request') || context.app !== app ||
      mode !== expectedMode || release !== String(publishingRef))
    throw Error('Mismatched workflow identity')
  if (context.docs) {
    if (selected.length || encoded || rust) throw Error('Invalid empty selection')
    for (const name of Object.keys(results)) if (name !== 'prepare') requireJob(name, false)
    return
  }
  const plan = JSON.parse(encoded)
  if (JSON.stringify(plan.context) !== JSON.stringify(context) ||
      selected.length !== 1 || selected[0] !== app || Object.keys(plan.apps).length !== 1 || !plan.apps[app])
    throw Error('Mismatched application scope')
  const row = plan.apps[app]
  let building = false
  let reserve = false
  const requested = tasks[app]
  const nativeRequested = requested.includes('ios') || requested.includes('android')
  for (const platform of platforms) {
    const key = platform + '_' + app
    const input = row.hashes[platform]
    let build = mode === 'branch' ? entry : requested.includes(platform)
    if (mode === 'release' && platform !== 'web') {
      build = nativeRequested && plan.previous[key]?.input !== input
      reserve ||= build
    }
    if (!input || row.build[platform] !== build) throw Error('Invalid build scope for ' + key)
    building ||= build
    if (!branch || entry) requireJob(platform, build)
    if (deploy && platform === 'web') requireJob('browser', build)
    if (deploy) requireJob('publish_' + platform, mode === 'release' && build)
  }
  const shared = !entry && mode === 'release' && building
  const verify = !entry && (shared || branch || requested.includes('verify'))
  const integration = integrated && (shared || (!branch && requested.includes('integration')))
  const check = verify || integration || building
  const fixture = integration || shared
  if (pr && integrated) requireJob('rust', fixture)
  if (row.check !== check || row.verify !== verify || row.integration !== integration ||
      plan.common !== shared || plan.api !== shared || plan.reserve !== reserve ||
      plan.rust !== fixture || (rust || '') !== (fixture ? context.backend : ''))
    throw Error('Mismatched preparation or verification plan')
  if (deploy && native) requireJob('reserve', reserve)
  if (deploy && !entry) requireJob('release_checks', shared)
  if (!entry) {
    requireJob('quality', verify)
    requireJob('unit', verify)
  }
  if (!branch && integrated) requireJob('integration', integration)
  requireJob('qualification', check)
}

// Native PRs run qualification as a step inside the final report job.
// Pass its actual outcome through the same validation as a separate job.
export function withQualification(results, outcome, app, event) {
  if (outcome === undefined) return results
  if (!['guardian', 'teacher'].includes(app) || event !== 'pull_request' || Object.hasOwn(results, 'qualification'))
    throw Error('Unexpected inline qualification')
  return {...results, qualification: {result: outcome}}
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const results = withQualification(JSON.parse(process.env.RESULTS),
    process.env.QUALIFICATION_RESULT, process.env.APP, process.env.GITHUB_EVENT_NAME)
  const summary = ['## ' + process.env.APP + ' CI', '', '| Task | Result |', '|---|---|']
  for (const [name, job] of Object.entries(results)) summary.push('| ' + name + ' | ' + job.result + ' |')
  appendFileSync(process.env.GITHUB_STEP_SUMMARY, summary.join('\n') + '\n')
  validate(results, process.env.APP, process.env.GITHUB_EVENT_NAME, process.env.GITHUB_REF)
}

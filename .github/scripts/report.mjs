import { appendFileSync } from 'node:fs'
import { pathToFileURL } from 'node:url'

// Validate the outer graph independently of GitHub's skipped-job propagation.
export function validate(results, mode) {
  function requireJob(name, wanted = true) {
    if (results[name]?.result !== (wanted ? 'success' : 'skipped'))
      throw Error('Unexpected result for ' + name)
  }
  requireJob('shared')
  const {ctx, plan: encoded, rust} = results.shared.outputs
  const context = JSON.parse(ctx)
  if (context.mode !== mode) throw Error('Mismatched execution mode')
  if (context.docs) {
    if (context.selected.length || context.common || context.api || encoded || rust) throw Error('Invalid docs scope')
    for (const name of Object.keys(results)) if (name !== 'shared') requireJob(name, false)
    return
  }
  const plan = JSON.parse(encoded)
  if (JSON.stringify(plan.context) !== JSON.stringify(context)) throw Error('Mismatched gate and plan')
  let common = context.common, api = context.api, fixture = false, nativeRequired = false
  requireJob('qualification', mode !== 'release')
  for (const app of ['admin', 'guardian', 'teacher']) {
    const row = plan.apps[app]
    const tasks = context.tasks[app] || []
    if (context.selected.includes(app) !== (tasks.length > 0)) throw Error('Invalid selection for ' + app)
    let building = false
    for (const platform of app === 'admin' ? ['web'] : ['android', 'ios']) {
      const key = platform + '_' + app
      const build = row.build[platform]
      if (mode === 'release') {
        const input = row.hashes[platform]
        const required = plan.previous[key]?.input !== input || (platform === 'web' && tasks.includes('web'))
        if (!input || build !== required) throw Error('Unverified exclusion or extra build for ' + key)
      } else if (build !== (mode === 'pr' && tasks.includes(platform))) {
        throw Error('Invalid build scope for ' + key)
      }
      building ||= build
      requireJob('publish_' + key, mode === 'release' && build)
    }
    const publishing = mode === 'release' && building
    if (publishing) {
      common = api = true
      if (app !== 'admin') nativeRequired = true
    }
    const verify = publishing || tasks.includes('verify')
    const integration = publishing || (mode !== 'branch' && tasks.includes('integration'))
    const check = verify || integration || building
    if (row.check !== check || row.verify !== verify || row.integration !== integration)
      throw Error('Incomplete application scope for ' + app)
    fixture ||= integration
    requireJob(app, check)
    requireJob('qualify_' + app, check && mode === 'release')
  }
  fixture ||= api
  if (plan.common !== common || plan.api !== api || plan.rust !== fixture ||
      (rust || '') !== (fixture ? context.backend : '')) throw Error('Mismatched shared preparation')
  for (const name of ['quality', 'unit']) requireJob(name, common)
  requireJob('api', api)
  if (plan.reserve !== nativeRequired) throw Error('Mismatched native reservation')
  requireJob('reserve', nativeRequired)
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const results = JSON.parse(process.env.RESULTS)
  const summary = ['## Flutter CI', '', '| Task | Result |', '|---|---|']
  for (const [name, job] of Object.entries(results)) summary.push('| ' + name + ' | ' + job.result + ' |')
  if (results.shared?.outputs?.plan) {
    const plan = JSON.parse(results.shared.outputs.plan)
    summary.push('', '### Planned work', '', '| App | Analysis and unit tests | Rust integration | Builds |',
      '|---|---|---|---|')
    for (const [name, app] of Object.entries(plan.apps)) {
      const targets = Object.keys(app.build).filter(p => app.build[p])
      summary.push('| ' + [name, app.verify ? 'yes' : 'no', app.integration ? 'yes' : 'no',
        targets.join(', ') || 'none'].join(' | ') + ' |')
    }
  }
  appendFileSync(process.env.GITHUB_STEP_SUMMARY, summary.join('\n') + '\n')
  validate(results, process.env.MODE)
}

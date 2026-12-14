import { appendFileSync } from 'node:fs'
import { pathToFileURL } from 'node:url'

// Validate the outer graph independently of GitHub's skipped-job propagation.
export function validate(results, mode) {
  function requireJob(name, wanted = true) {
    if (results[name]?.result !== (wanted ? 'success' : 'skipped'))
      throw Error('Unexpected result for ' + name)
  }
  requireJob('gate')
  const context = JSON.parse(results.gate.outputs.ctx)
  if (context.mode !== mode) throw Error('Mismatched execution mode')
  if (mode === 'branch' && context.docs && context.selected.length === 0) {
    for (const name of Object.keys(results)) if (name !== 'gate') requireJob(name, false)
    return
  }
  for (const name of ['prepare', 'fingerprint', 'quality', 'unit']) requireJob(name)
  for (const name of ['api', 'rust']) requireJob(name, mode !== 'branch')
  const plan = JSON.parse(results.fingerprint.outputs.plan)
  if (JSON.stringify(plan.context) !== JSON.stringify(context)) throw Error('Mismatched gate and plan')
  requireJob('reserve', plan.reserve === true)
  requireJob('qualification', mode !== 'release')
  let nativeRequired = false
  for (const app of ['admin', 'guardian', 'teacher']) {
    const row = plan.apps[app]
    const affected = context.selected.includes(app)
    if (typeof row.check !== 'boolean' || (!row.check && (mode === 'pr' || affected)))
      throw Error('Incomplete application scope for ' + app)
    if (!row.check && row.reason !== (mode === 'branch' ? 'outside-change' : 'published'))
      throw Error('Missing exclusion reason for ' + app)
    requireJob(app, row.check)
    requireJob('integration_' + app, row.check && mode !== 'branch')
    requireJob('qualify_' + app, row.check && mode === 'release')
    for (const platform of app === 'admin' ? ['web'] : ['android', 'ios']) {
      const key = platform + '_' + app
      const build = row.build[platform]
      if (typeof build !== 'boolean' || (build && (!row.check || mode === 'branch')) ||
          (!build && mode === 'pr')) throw Error('Invalid build scope for ' + key)
      if (mode === 'release' && !build) {
        const input = row.hashes[platform]
        if (!input || plan.previous[key]?.input !== input || (platform === 'web' && affected))
          throw Error('Unverified exclusion for ' + key)
      }
      if (build && mode === 'release' && platform !== 'web') nativeRequired = true
      requireJob('publish_' + key, mode === 'release' && build)
    }
  }
  if (plan.reserve !== nativeRequired) throw Error('Mismatched native reservation')
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const results = JSON.parse(process.env.RESULTS)
  const summary = ['## Flutter CI', '', '| Task | Result |', '|---|---|']
  for (const [name, job] of Object.entries(results)) summary.push('| ' + name + ' | ' + job.result + ' |')
  if (results.fingerprint?.outputs?.plan) {
    const plan = JSON.parse(results.fingerprint.outputs.plan)
    for (const [name, app] of Object.entries(plan.apps)) {
      const targets = Object.keys(app.build).filter(p => app.build[p])
      summary.push('', '**' + name + '** — ' + app.reason + ', builds ' + (targets.join(', ') || 'none'))
    }
  }
  appendFileSync(process.env.GITHUB_STEP_SUMMARY, summary.join('\n') + '\n')
  validate(results, process.env.MODE)
}

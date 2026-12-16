import { appendFileSync } from 'node:fs'
import { pathToFileURL } from 'node:url'

// A skipped reusable workflow can leave a green run. Verify the exact graph
// for this entry independently of the qualification artifact.
export function validate(results, app, event) {
  function requireJob(name, wanted = true) {
    if (results[name]?.result !== (wanted ? 'success' : 'skipped'))
      throw Error('Unexpected result for ' + name)
  }
  // PRs have no release jobs at all. A push or dispatch must still prove
  // that every release job was either successful or intentionally skipped.
  const pullRequest = event === 'pull_request'
  function requireReleaseJob(name, wanted) {
    if (!pullRequest) return requireJob(name, wanted)
    if (wanted || name in results) throw Error('Unexpected PR release job ' + name)
  }
  requireJob('prepare')
  const {ctx, plan: encoded, rust, release} = results.prepare.outputs
  const context = JSON.parse(ctx)
  const {mode, selected, tasks} = context
  if ((pullRequest && mode !== 'pr') || context.app !== app || (release === 'true') !== (mode === 'release'))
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
  for (const platform of app === 'admin' ? ['web'] : ['android', 'ios']) {
    const key = platform + '_' + app
    const input = row.hashes[platform]
    const build = mode === 'release'
      ? plan.previous[key]?.input !== input || (platform === 'web' && tasks[app].includes(platform))
      : mode === 'pr' && tasks[app].includes(platform)
    if (!input || row.build[platform] !== build) throw Error('Invalid build scope for ' + key)
    building ||= build
    requireJob(platform, build)
    if (platform === 'web') requireJob('browser', build)
    requireReleaseJob('publish_' + platform, mode === 'release' && build)
  }
  const publishing = mode === 'release' && building
  const verify = publishing || mode === 'branch' || tasks[app].includes('verify')
  const integration = publishing || (mode !== 'branch' && tasks[app].includes('integration'))
  const check = verify || integration || building
  const reserve = publishing && app !== 'admin'
  if (row.check !== check || row.verify !== verify || row.integration !== integration ||
      plan.common !== publishing || plan.api !== publishing || plan.reserve !== reserve ||
      plan.rust !== integration || (rust || '') !== (integration ? context.backend : ''))
    throw Error('Mismatched preparation or verification plan')
  if (app !== 'admin') requireReleaseJob('reserve', reserve)
  requireReleaseJob('release_checks', publishing)
  requireJob('quality', verify)
  requireJob('unit', verify)
  requireJob('integration', integration)
  requireJob('qualification', check)
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const results = JSON.parse(process.env.RESULTS)
  const summary = ['## ' + process.env.APP + ' CI', '', '| Task | Result |', '|---|---|']
  for (const [name, job] of Object.entries(results)) summary.push('| ' + name + ' | ' + job.result + ' |')
  appendFileSync(process.env.GITHUB_STEP_SUMMARY, summary.join('\n') + '\n')
  validate(results, process.env.APP, process.env.GITHUB_EVENT_NAME)
}

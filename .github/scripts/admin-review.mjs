import { readFileSync } from 'node:fs'
import { setTimeout as delay } from 'node:timers/promises'
import { pathToFileURL } from 'node:url'

// The next job reads environment secrets at startup. No secrets are used here.
export async function reviewAdmin(report, env, log = console.log, wait = delay) {
  if (env.GITHUB_EVENT_NAME !== 'workflow_dispatch' || env.GITHUB_REF !== 'refs/heads/staging' ||
      env.GITHUB_RUN_ATTEMPT !== '1' || env.RELEASE_MODE !== 'true' ||
      env.MOBILE_APP !== 'admin' || env.TARGET !== 'staging' ||
      report.application !== env.MOBILE_APP || report.environment !== env.TARGET ||
      report.release !== true || report.attempt !== '1' || report.runId !== env.GITHUB_RUN_ID ||
      report.sourceCommit !== env.GITHUB_SHA || report.backendCommit !== env.CI_BACKEND_SHA ||
      typeof report.webDigest !== 'string' || !/^[a-f0-9]{64}$/.test(report.webDigest))
    throw Error('Wrong qualification for staging Admin review')
  log('Staging Admin run ' + report.runId + ' qualified web digest ' + report.webDigest)
  log('Review the qualification artifact now. Publishing checks start in ten minutes and require explicit authorization.')
  await wait(10 * 60 * 1000)
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  await reviewAdmin(JSON.parse(readFileSync('.ci-evidence/qualification.json')), process.env)
}

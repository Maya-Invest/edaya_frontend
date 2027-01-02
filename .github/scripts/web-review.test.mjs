import test from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { reviewWeb } from './web-review.mjs'

const env = {
  GITHUB_RUN_ID:'202', GITHUB_RUN_ATTEMPT:'1', GITHUB_SHA:'f'.repeat(40),
  CI_BACKEND_SHA:'b'.repeat(40), GITHUB_REF:'refs/heads/staging',
  GITHUB_EVENT_NAME:'workflow_dispatch', TARGET:'staging', MOBILE_APP:'admin', RELEASE_MODE:'true',
}
const report = {
  application:'admin', environment:'staging', release:true, runId:'202', attempt:'1',
  sourceCommit:env.GITHUB_SHA, backendCommit:env.CI_BACKEND_SHA, webDigest:'c'.repeat(64),
}
test('operator sees the tested digest before the ten minute staging Admin interval', async () => {
  const events = []
  await reviewWeb(report, env, line => events.push(line), async ms => events.push(ms))
  assert.match(events[0], /202/)
  assert.ok(events[0].includes(report.webDigest))
  assert.equal(events.at(-1), 600000)
})

test('do not present an unrelated or malformed qualification for review', async () => {
  for (const change of [
    {application:'staff'}, {environment:'production'}, {release:false}, {runId:'201'},
    {attempt:'2'}, {sourceCommit:'0'.repeat(40)}, {backendCommit:'0'.repeat(40)},
    {webDigest:'invalid'}, {webDigest:undefined},
  ]) {
    await assert.rejects(reviewWeb({...report, ...change}, env, assert.fail, assert.fail), /Wrong qualification/)
  }
  for (const change of [
    {GITHUB_EVENT_NAME:'push'}, {GITHUB_REF:'refs/heads/main'}, {GITHUB_RUN_ATTEMPT:'2'},
    {TARGET:'production'}, {MOBILE_APP:'teacher'}, {RELEASE_MODE:'false'},
  ]) {
    await assert.rejects(reviewWeb(report, {...env, ...change}, assert.fail, assert.fail), /Wrong qualification/)
  }
})

test('the staging web interval follows the artifact upload and precedes the environment job', () => {
  const workflow = name => readFileSync(new URL('../workflows/' + name + '.yml', import.meta.url), 'utf8')
  const qualify = workflow('_qualify_app')
  const review = qualify.indexOf('node .github/scripts/web-review.mjs')
  assert.ok(review > qualify.indexOf('actions/upload-artifact@') && qualify.includes('actions/upload-artifact@'))
  const step = qualify.slice(qualify.lastIndexOf('- name:', review), review)
  for (const condition of ["(inputs.app == 'admin' || inputs.app == 'staff' || inputs.app == 'entry')", "env.TARGET == 'staging'", "env.RELEASE_MODE == 'true'",
    "github.event_name == 'workflow_dispatch'", "github.run_attempt == '1'"]) assert.ok(step.includes(condition))
  assert.doesNotMatch(qualify, /secrets\.|^    environment:/m)
  assert.match(workflow('admin-deploy'), /publish_web:\s+needs: \[prepare, qualification\][^]*?needs.qualification.result == 'success'/)
  assert.match(workflow('_deploy_cloudflare'), /EDAYA_WEB_PUBLICATION: .*secrets.EDAYA_WEB_PUBLICATION/)
})

for (const application of ['staff','entry']) {
  test('staging ' + application + ' has its own review before publication', async () => {
    const lines = []
    await reviewWeb({...report, application}, {...env, MOBILE_APP:application},
      line => lines.push(line), async ms => lines.push(ms))
    assert.match(lines[0].toLowerCase(), new RegExp('staging ' + application + ' run 202'))
    assert.ok(lines[0].includes(report.webDigest))
    assert.equal(lines.at(-1), 600000)
    const workflow = readFileSync(new URL('../workflows/' + application + '-deploy.yml', import.meta.url), 'utf8')
    assert.match(workflow, /publish_web:\s+needs: \[prepare, qualification\][^]*?needs.qualification.result == 'success'/)
  })
}
for (const application of ['teacher','guardian','common']) {
  test('no web decision for ' + application, async () => {
    await assert.rejects(reviewWeb({...report, application}, {...env, MOBILE_APP:application},
      assert.fail, assert.fail), /Wrong qualification/)
  })
}

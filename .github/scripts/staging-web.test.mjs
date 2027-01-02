import test from 'node:test'
import assert from 'node:assert/strict'
import { plan, verifyBundle, bundle, appsFor, verifyPrevious } from './staging-web.mjs'
import { pin } from './release.mjs'
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

const repo = 'Maya-Invest/edaya_frontend'
const sha = 'a'.repeat(40), head = 'b'.repeat(40), before = 'c'.repeat(40), tree = 'd'.repeat(40)
const run = (name, id) => ({
  event:'pull_request', path:'.github/workflows/' + name + '.yml', id, head_branch:'dev',
  head_sha: head, head_repository:{full_name:repo}, status:'completed', conclusion:'success',
  updated_at:'2027-01-02T05:00:00Z', run_attempt:1,
})
const snapshot = () => ({
  sha, before, tree, tip:sha, forced:false, apps:['staff','admin'],
  pr:{number:42,merged_at:'2027-01-02T05:01:00Z',merge_commit_sha:sha,
    head:{sha:head,ref:'dev',repo:{full_name:repo}},base:{ref:'staging',repo:{full_name:repo}}},
  runs:[run('staging-source',2),run('staff-pr',3),run('admin-pr',4),run('common-pr',5)],
})
test('only changed web apps are eligible', () => {
  assert.deepEqual(appsFor(['apps/admin/lib/a.dart']), ['admin'])
  assert.deepEqual(appsFor(['apps/staff/lib/a.dart']), ['staff'])
  assert.deepEqual(appsFor(['packages/edaya_workbench/lib/a.dart']), ['admin','staff'])
  assert.deepEqual(appsFor(['.github/workflows/staging-web.yml']), ['admin','staff'])
  for (const path of ['apps/staff/test/a.dart','apps/admin/test/a.dart','apps/teacher/lib/main.dart','docs/a.md','apps/entry/index.html'])
    assert.deepEqual(appsFor([path]), [])
})
test('only a checked same-repository dev merge can select PR runs', () => {
  assert.deepEqual(plan(snapshot()).map(x=>x.run), [3,4])
  for (const change of [
    x=>x.pr=null, x=>x.pr.head.repo.full_name='fork', x=>x.pr.head.ref='feature',
    x=>x.pr.base.ref='main', x=>x.tip=head, x=>x.forced=true, x=>x.pr.merge_commit_sha=before,
    x=>x.pr.merged_at=null, x=>x.runs.shift(), x=>x.runs.splice(1,1),
    x=>x.runs[1].head_sha=sha, x=>x.runs[1].event='push', x=>x.runs[1].head_repository.full_name='fork',
    x=>x.runs[3].conclusion='failure', x=>x.runs[2].status='in_progress',
    x=>x.runs[1].updated_at='2027-01-02T05:02:00Z', x=>x.apps=['teacher'],
  ]) {
    const x=snapshot(); change(x); assert.throws(()=>plan(x))
  }
})
test('bind downloaded bytes to PR, merge tree, previous tip, backend and staging destination', t => {
  const dir = mkdtempSync(join(tmpdir(),'staging-web-'))
  t.after(()=>rmSync(dir,{recursive:true,force:true}))
  for(const path of ['index.html','main.dart.js','main.dart.wasm','main.dart.mjs','flutter_bootstrap.js'])
    writeFileSync(join(dir,path),path)
  const expected=plan(snapshot())[0]
  const report={...expected,...bundle('staff',dir),backend:pin.commit,schema:pin.schemaFingerprint,target:'staging'}
  verifyBundle(expected,report,dir)
  for(const key of ['app','run','attempt','tree','head','before','pr','backend','schema','target','digest'])
    assert.throws(()=>verifyBundle(expected,{...report,[key]:'changed'},dir))
  writeFileSync(join(dir,'index.html'),'changed')
  assert.throws(()=>verifyBundle(expected,report,dir))
})
test('refuse drift or missing receipt, even for an otherwise valid version', () => {
  const prior={worker:'edaya-staging-staff',deployment:'abc',version:'def',digest:'a'.repeat(64)}
  verifyPrevious('staff',prior,prior)
  for(const key of ['worker','deployment','version','digest'])
    assert.throws(()=>verifyPrevious('staff',prior,{...prior,[key]:'wrong'}))
  assert.throws(()=>verifyPrevious('staff',null,prior))
})

test('Admin accepts the verified PR 29 deployment under its new staging name only', () => {
  const prior = {
    worker: 'edaya-webadmin-dart-staging',
    source: '9db0c30316a8cb55b0fd8545b4c8660b31a24e43',
    deployment: '38f35eab-1d88-407a-b251-a213137f6e89',
    version: '71587a3f-40e9-483d-94eb-56e7e8dd60ce',
    digest: 'c090a06e067d88f7c1f56b2aa2c3753439d1976ea27852ae557db09b0a098184',
  }
  const live = {...prior, worker:'edaya-staging-admin'}
  verifyPrevious('admin', prior, live)
  assert.throws(() => verifyPrevious('staff', prior, {...live, worker:'edaya-staging-staff'}))
  assert.throws(() => verifyPrevious('admin', prior, prior))
  for (const key of ['worker','source','deployment','version','digest']) {
    const changed = {...prior, [key]:'other'}
    assert.throws(() => verifyPrevious('admin', changed, live), key)
    if (key !== 'worker')
      assert.throws(() => verifyPrevious('admin', changed, {...live, [key]:'other'}), key)
  }
  for (const key of ['worker','deployment','version','digest'])
    assert.throws(() => verifyPrevious('admin', prior, {...live, [key]:'other'}), key)
  const next = {...live, deployment:'new', version:'new', digest:'b'.repeat(64)}
  verifyPrevious('admin', next, next)
  assert.throws(() => verifyPrevious('admin', prior, next))
})

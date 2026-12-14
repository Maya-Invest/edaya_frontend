import test from 'node:test'
import assert from 'node:assert/strict'
import { affected, rustRevision, validateTarget } from './gate.mjs'
import { bindStoreBuild, guard, latest } from './publication.mjs'
import { validate } from './report.mjs'
import { measure, summarize } from './timings.mjs'
import { liveDigest, publishAdmin, servingVersion } from '../../apps/admin/tool/deploy.mjs'
import { worker } from '../../apps/admin/tool/worker.mjs'

const apps = ['admin', 'guardian', 'teacher']
test('only this release attempt can bind a single valid store number', () => {
  const context = {mode:'release', run:'123', attempt:'2', source:'abc', backend:'def', target:'staging'}
  const data = {release:true, runId:'123', attempt:'2', sourceCommit:'abc', backendCommit:'def', environment:'staging'}
  const result = bindStoreBuild(data, context, '21697886')
  assert.deepEqual(result, {...data, storeBuild:21697886})
  for (const input of [result, {...data, release:false}, {...data, attempt:'1'}, {...data, environment:'production'}])
    assert.throws(() => bindStoreBuild(input, context, '21697886'))
  for (const number of ['0', '-2', '1.2', '99990000', undefined])
    assert.throws(() => bindStoreBuild(data, context, number))
})
test('timings separate overlapping work, qualification and publication', () => {
  const at = seconds => new Date(seconds * 1000).toISOString()
  const job = (name, start, end, label = 'ubuntu') => ({
    name, labels: [label], conclusion: 'success', started_at: at(start), completed_at: at(end),
  })
  const run = {conclusion: 'success', created_at: at(0), updated_at: at(55)}
  const jobs = [
    job('pipeline / qualify_admin / qualification', 2, 10),
    job('pipeline / publish_web_admin / publish', 11, 18),
    job('pipeline / qualify_teacher / qualification', 3, 22),
    job('pipeline / publish_ios_teacher / publish', 24, 54, 'macos-15'),
  ]
  const metrics = measure(run, jobs)
  assert.equal(metrics.qualification, 22)
  assert.equal(metrics.total, 55)
  assert.equal(metrics.runner, 64)
  assert.equal(metrics.publication, 37)
  assert.equal(metrics.macOS, 30)
  assert.throws(() => measure(run, [jobs[1]]))
  assert.throws(() => summarize([metrics]))
  assert.deepEqual(summarize([3, 9, 2, 1, 4].map(total => ({total}))).total, {median: 3, p95: 9})
})
test('change scope expands on shared files, unknown changes and missing history', () => {
  assert.deepEqual(affected(['apps/admin/lib/main.dart', 'README.md']), ['admin'])
  assert.deepEqual(affected(['apps/teacher/test/grading.dart']), ['teacher'])
  assert.deepEqual(affected(['docs/reference/setup.md']), [])
  for (const paths of [undefined, [], ['packages/edaya_auth/lib/auth.dart'], ['pubspec.lock'], ['.github/workflows/_pipeline.yml']])
    assert.deepEqual(affected(paths), apps)
})
test('a missing matching Rust branch falls back to dev and pins its commit', async () => {
  const sha = 'a'.repeat(40)
  for (const status of [404, 422]) {
    const refs = []
    const result = await rustRevision('feature/admin', true, 'test-token', async (url, options) => {
      assert.equal(options.headers.Authorization, 'Bearer test-token')
      refs.push(url.split('/').at(-1))
      return refs.length === 1 ? {status} : {ok: true, json: async () => ({sha})}
    })
    assert.deepEqual(refs, ['feature%2Fadmin', 'dev'])
    assert.equal(result, sha)
  }
})
test('an inaccessible Rust fallback identifies the repository, final ref and required secret', async () => {
  await assert.rejects(rustRevision('feature/admin', true, 'test-token', async () => ({status: 404})),
    /"dev" in Maya-Invest\/edaya_backend_rust.*404.*BACKEND_CHECKOUT_TOKEN/)
  await assert.rejects(rustRevision('dev', true, ''), /BACKEND_CHECKOUT_TOKEN is required/)
})
test('authorization errors and explicit Rust refs never select a substitute', async () => {
  for (const [match, status] of [[true, 403], [false, 404], [false, 422]]) {
    const request = async () => ({status})
    await assert.rejects(rustRevision('staging', match, 'test-token', request), /ref "staging"/)
  }
})
test('manual and automatic releases are confined to their own branch tip', () => {
  validateTarget('release', 'production', 'refs/heads/main', 'a', 'a', 'push')
  validateTarget('release', 'staging', 'refs/heads/staging', 'a', 'a', 'workflow_dispatch')
  for (const ref of ['refs/heads/staging','refs/tags/main'])
    assert.throws(() => validateTarget('release', 'production', ref, 'a', 'a', 'push'))
  assert.throws(() => validateTarget('release', 'production', 'refs/heads/main', 'a', 'b', 'workflow_dispatch'))
  assert.throws(() => validateTarget('release', 'production', 'refs/heads/main', 'a', 'a', 'pull_request'))
})
const payload = {key:'android_teacher', source:'a', build:123, input:'c'.repeat(64), digest:'f'.repeat(64)}
const prior = { environment:'staging', task:'flutter-android_teacher', sha:'a', payload }
test('missing publication history is distinct from a failed or mismatched lookup', async () => {
  assert.equal(await latest(payload.key,'staging',async()=>[]),null)
  assert.deepEqual(await latest(payload.key,'staging',async()=>[prior]), payload)
  await assert.rejects(latest('android_guardian','staging',async()=>[prior]))
  await assert.rejects(latest(payload.key,'staging',async()=>{throw Error('403')}))
})
test('a competing successful upload skips publication under the store lock', async () => {
  const plan = {context:{ mode:'release', target:'staging', source:'tip' },
    apps:{teacher:{build:{android:true}, hashes:{android:payload.input}}}}
  const api = async path => path.startsWith('git/') ? {object:{sha:'tip'}} :
    path.includes('environment=production') ? [{...prior,environment:'production',payload:{...payload,build:125}}] : [prior]
  assert.equal(await guard(payload.key,plan,api,'126'),false)
  plan.apps.teacher.hashes.android='d'.repeat(64)
  await assert.rejects(guard(payload.key,plan,api,'124'),/Obsolete/)
  assert.equal(await guard(payload.key,plan,api,'126'),true)
  plan.context.source='stale'
  await assert.rejects(guard(payload.key,plan,api,'126'),/Superseded/)
})
test('Admin compares the active Worker after a rollback and rejects split traffic', async () => {
  const live = {versions:[{version_id:'active',percentage:100}]}
  const api = async path => path.endsWith('/deployments') ? {deployments:[live,{versions:[]}]} :
    {id:'active',annotations:{'workers/message':'edaya-sha256:'+payload.digest}}
  assert.equal(await liveDigest(worker('staging').name,api),payload.digest)
  assert.equal(await liveDigest(worker('production').name,async()=>null),null)
  assert.throws(()=>servingVersion([{versions:[{version_id:'new',percentage:20}]}]))
  assert.throws(()=>worker('local'))
  assert.equal(worker('staging').domains[0],'staging.admin-dart.edayaplus.com')
  assert.equal(worker('production').name,'edaya-webadmin-dart')
})
test('Admin deploys once, checks an unchanged site, and recovers after a rollback', async () => {
  const report = {environment:'staging', release:true, application:'admin', webDigest:payload.digest,
    artifacts:{web_admin:{}}}
  let active = null, uploads = 0, checks = 0
  const ops = {
    lookup: async path => !active ? null : path.endsWith('/deployments')
      ? {deployments:[{versions:[{percentage:100,version_id:'live'}]}]}
      : {id:'live',annotations:{'workers/message':'edaya-sha256:'+active}},
    upload: async (target, digest) => { uploads++; active = digest },
    verify: async host => { checks++; assert.equal(host, 'staging.admin-dart.edayaplus.com') },
    pause: async () => {},
  }
  assert.equal(await publishAdmin('staging',report,ops),true)
  assert.equal(await publishAdmin('staging',report,ops),false)
  active = 'a'.repeat(64)
  assert.equal(await publishAdmin('staging',report,ops),true)
  await assert.rejects(publishAdmin('production',report,ops))
  await assert.rejects(publishAdmin('staging',report,{...ops,lookup:async()=>{throw Error('403')}}))
  assert.deepEqual([uploads, checks], [2, 3])
})
test('planned skips are allowed, unexpected job omissions or failures are rejected',()=>{
  const context={mode:'release',selected:['admin']}
  const plan={context,reserve:false,previous:{},apps:{admin:{check:true,build:{web:true}}}}
  for (const app of ['guardian','teacher']) {
    plan.apps[app]={check:false,reason:'published',build:{android:false,ios:false},hashes:{}}
    for (const platform of ['android','ios']) {
      const key=platform+'_'+app
      plan.previous[key]={input:key}
      plan.apps[app].hashes[platform]=key
    }
  }
  const results={}
  for (const name of ['gate','prepare','fingerprint','quality','unit','rust','api','admin','integration_admin','qualify_admin','publish_web_admin'])
    results[name]={result:'success'}
  for (const name of ['reserve','qualification','guardian','teacher','integration_guardian','integration_teacher','qualify_guardian','qualify_teacher','publish_android_teacher','publish_ios_teacher','publish_android_guardian','publish_ios_guardian'])
    results[name]={result:'skipped'}
  results.gate.outputs={ctx:JSON.stringify(context)}
  results.fingerprint.outputs={plan:JSON.stringify(plan)}
  validate(results,'release')
  for(const name of ['quality','api','integration_admin','qualify_admin','publish_web_admin'])
    for(const result of ['skipped','failure','cancelled',undefined])
      assert.throws(()=>validate({...results,[name]:{result}},'release'))
  delete plan.previous.ios_guardian
  results.fingerprint.outputs.plan=JSON.stringify(plan)
  assert.throws(()=>validate(results,'release'),/Unverified exclusion/)
})

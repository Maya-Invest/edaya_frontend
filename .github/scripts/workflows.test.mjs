import test from 'node:test'
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { tmpdir } from 'node:os'
import { Readable } from 'node:stream'
import { changedPaths, impact, rustRevision, validateTarget } from './gate.mjs'
import { bindStoreBuild, destinationsFor, guard, latest } from './publication.mjs'
import { validate } from './report.mjs'
import { measure, summarize } from './timings.mjs'
import { liveDigest, publishAdmin, servingVersion, smoke } from '../../apps/admin/tool/deploy.mjs'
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
    job('qualification / qualification', 3, 22),
    job('publish_ios / publish', 24, 54, 'macos-15'),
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
test('selection unions paths and accounts for the trigger and destination', () => {
  const dart = ['apps/guardian/lib/screens/home.dart']
  assert.deepEqual(impact(dart).tasks, {guardian: ['android','integration','verify']})
  assert.deepEqual(impact(dart, {mode:'branch'}).tasks, {guardian:['verify']})
  assert.deepEqual(impact(dart, {target:'production'}).tasks.guardian, ['android','integration','ios','verify'])
  assert.deepEqual(impact(['apps/guardian/lib/firebase_options.dart']).tasks.guardian, ['android','integration','ios','verify'])
  assert.deepEqual(impact(['apps/teacher/ios/Runner/a.swift','apps/admin/test/integration/a.dart',
    'apps/guardian/test/home.dart','docs/a.md']).tasks,
    {admin:['integration'],guardian:['verify'],teacher:['ios']})
  assert.deepEqual(impact(['tooling/apple/release.rb']).tasks, {guardian:['ios'],teacher:['ios']})
  assert.deepEqual(impact(['apps/guardian/android/app/build.gradle']).tasks, {guardian:['android']})
  assert.deepEqual(impact(['apps/admin/tool/release-check.ts']).tasks, {admin:['web']})
  assert.deepEqual(impact(['tooling/integration_tests/lib/src/config/integration_config.dart']).selected, apps)
  assert.deepEqual(impact(['.github/workflows/_integration_api.yml']).selected, [])
  assert.deepEqual(impact(['.github/workflows/_integration_app.yml']).tasks,
    {admin:['integration'], guardian:['integration'], teacher:['integration']})
  assert.deepEqual(impact(['.github/workflows/_build_android.yml']).tasks,
    {guardian:['android'], teacher:['android']})
  assert.deepEqual(impact(['tooling/flutter_integration/route_inventory.dart']).tasks,
    {admin:['verify'], guardian:['verify'], teacher:['verify']})
  assert.equal(impact(['packages/edaya_shared/test/widget_test.dart']).docs, false)
  assert.deepEqual(impact(['packages/edaya_shared/test/widget_test.dart']).selected, [])
  for (const mode of ['pr','branch','release']) assert.equal(impact(['README.md'],{mode}).docs,true)
  assert.deepEqual(impact(undefined, {app:'teacher'}).tasks, {teacher:['android','integration','ios','verify']})
  assert.throws(() => impact(undefined, {app:'unknown'}))
  for (const paths of [undefined, [], ['packages/edaya_auth/lib/auth.dart'], ['pubspec.lock'], ['.github/workflows/_shared.yml']]) {
    assert.deepEqual(impact(paths).selected, apps)
    assert.equal(impact(paths).api, true)
    assert.equal(impact(paths).common, true)
  }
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
  const plan = {context:{ app:'teacher', mode:'release', target:'staging', source:'tip' },
    apps:{teacher:{build:{android:true}, hashes:{android:payload.input}}}}
  const api = async path => path.startsWith('git/') ? {object:{sha:'tip'}} :
    path.includes('environment=production') ? [{...prior,environment:'production',payload:{...payload,build:125}}] : [prior]
  assert.equal(await guard(payload.key,plan,api,'126'),false)
  plan.apps.teacher.hashes.android='d'.repeat(64)
  await assert.rejects(guard(payload.key,plan,api,'124'),/Obsolete/)
  assert.equal(await guard(payload.key,plan,api,'126'),true)
  await assert.rejects(guard(payload.key, {...plan, context:{...plan.context, app:'guardian'}}, api,'126'),/ineligible/)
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
test('Admin verifies the exact shell with or without one Cloudflare analytics beacon', async () => {
  const beacon = '<script type="module" src="https://static.cloudflareinsights.com/beacon.min.js/v123abc" ' +
    `integrity="sha512-${'A'.repeat(86)}==" data-cf-beacon='{"version":"2024.11.0","token":"abc"}' ` +
    'crossorigin="anonymous"></script>\n'
  const shell = '<body>École\n</body>\n'
  const injected = shell.replace('</body>', beacon + '</body>')
  const files = {
    '/index.html': shell, '/flutter_bootstrap.js': 'bootstrap', '/main.dart.js': 'js',
    '/main.dart.mjs': 'module', '/main.dart.wasm': Buffer.from([0, 255]), '/assets/FontManifest.json': '[]',
  }
  const manifest = Object.fromEntries(Object.entries(files).map(([path, body]) =>
    ['.release/admin/web' + path, createHash('sha256').update(body).digest('hex')]))
  const check = (html, overrides = {}) => smoke('example.test', manifest, async (_, path) => {
    const body = path === '/users' ? html : files[path]
    const type = path === '/users' ? 'text/html; charset=utf-8' : 'application/wasm'
    const { data = body, status = 200, mime = type } = overrides[path] ?? {}
    const bytes = Buffer.from(data)
    return Object.assign(Readable.from([bytes.subarray(0, 20), bytes.subarray(20)]), {
      statusCode: status, headers: { 'content-type': mime },
    })
  })
  await check(shell)
  await check(injected)
  for (const unexpected of [
    injected.replace('École', 'stale'), injected.replace('cloudflareinsights.com', 'example.test'),
    injected.replace('type="module"', 'type="module" onload="extra()"'),
    injected.replace(beacon, beacon + beacon), injected + '<script>extra()</script>',
  ]) await assert.rejects(check(unexpected), /users SHA-256 mismatch/)
  await assert.rejects(check(shell, { '/users': { status: 404 } }), /users.*HTTP 404/)
  await assert.rejects(check(shell, { '/users': { mime: 'text/plain' } }), /users.*text\/plain/)
  await assert.rejects(check(shell, { '/main.dart.wasm': { mime: 'text/html' } }), /wasm.*text\/html/)
  await assert.rejects(check(shell, { '/main.dart.js': { data: 'stale' } }), /main.dart.js SHA-256 mismatch/)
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
test('the diff includes both sides of cross-app moves and preserves legal filenames', t => {
  const cwd = mkdtempSync(join(tmpdir(), 'mobile-gate-'))
  t.after(() => rmSync(cwd, {recursive:true, force:true}))
  const git = (...args) => execFileSync('git', args, {cwd, encoding:'utf8'}).trim()
  git('init', '-q')
  for (const app of ['guardian','teacher']) mkdirSync(join(cwd, 'apps', app, 'lib'), {recursive:true})
  const before = 'apps/guardian/lib/first.dart'
  const after = 'apps/teacher/lib/line\nbreak.dart'
  writeFileSync(join(cwd, before), 'example')
  git('add','apps')
  const base = git('write-tree')
  git('mv',before,after)
  const paths = changedPaths(base, git('write-tree'), cwd)
  assert.deepEqual(paths, [before,after])
  assert.deepEqual(impact(paths).selected, ['guardian','teacher'])
  assert.equal(changedPaths('0'.repeat(40),'HEAD',cwd), undefined)
})
test('diff, fallback and release history remain within a single workflow', () => {
  for (const app of apps) {
    const foreign = apps.find(other => other !== app)
    const paths = ['apps/' + foreign + '/lib/main.dart', 'apps/' + app + '/test/a.dart']
    for (const mode of ['pr', 'branch', 'release']) {
      assert.deepEqual(impact(paths, {app,mode}).tasks, {[app]: ['verify']})
      assert.deepEqual(impact(undefined, {app,mode}).selected, [app])
      assert.deepEqual(impact(['pubspec.lock'], {app,mode}).selected, [app])
      assert.equal(impact(paths.slice(0,1), {app,mode}).docs,true)
    }
    assert.deepEqual(destinationsFor(app), app === 'admin' ? ['web_admin'] : ['android_'+app,'ios_'+app])
  }
  assert.throws(() => destinationsFor('common'))
  assert.throws(() => impact(undefined,{app:'common',mode:'release'}))
  assert.deepEqual(impact(['pubspec.lock'], {app:'common'}).selected, [])
})
test('an Admin release checks every prerequisite and only its own jobs', () => {
  const context = {mode:'release', backend:'rust', ...impact(['apps/admin/lib/main.dart'],{app:'admin',mode:'release'})}
  const admin = {check:true,verify:true,integration:true,hashes:{web:'input'},build:{web:true}}
  const plan = {context,reserve:false,common:true,api:true,rust:true,previous:{},apps:{admin}}
  const results = {}
  for (const job of ['prepare','quality','unit','release_checks','integration','web','browser','qualification','publish_web'])
    results[job] = {result:'success'}
  results.prepare.outputs = {ctx:JSON.stringify(context),rust:context.backend,release:'true',plan:JSON.stringify(plan)}
  validate(results,'admin')
  assert.throws(() => validate(results,'teacher'))
  for (const job of Object.keys(results))
    for (const result of ['skipped','failure','cancelled',undefined])
      assert.throws(() => validate({...results,[job]:{result}},'admin'))
  results.prepare.outputs.rust = 'other'
  assert.throws(() => validate(results,'admin'))
})
test('a Teacher iOS PR needs no Android, web, store or other application work', () => {
  const context = {mode:'pr',backend:'rust',...impact(['apps/teacher/ios/Runner/App.swift'],{app:'teacher'})}
  const teacher = {check:true,verify:false,integration:false,build:{ios:true,android:false},hashes:{ios:'a',android:'b'}}
  const plan = {context,common:false,api:false,rust:false,reserve:false,apps:{teacher}}
  const results = {prepare:{result:'success',outputs:{ctx:JSON.stringify(context),plan:JSON.stringify(plan),release:'false'}},
    qualification:{result:'success'},ios:{result:'success'}}
  const skip = {result:'skipped'}
  for (const job of ['reserve','quality','unit','release_checks','integration','android','publish_ios','publish_android'])
    results[job] = skip
  validate(results,'teacher')
  assert.throws(() => validate({...results,ios:skip},'teacher'))
  assert.throws(() => validate({...results,android:{result:'success'}},'teacher'))
  plan.apps.teacher.build.ios = false
  results.prepare.outputs.plan = JSON.stringify(plan)
  assert.throws(() => validate(results,'teacher'),/Invalid build scope/)
})

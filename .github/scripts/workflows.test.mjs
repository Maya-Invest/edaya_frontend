import test from 'node:test'
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { cpSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { tmpdir } from 'node:os'
import { changedPaths, impact, rustRevision, validateTarget } from './gate.mjs'
import { bindStoreBuild, destinationsFor, guard, latest, recordPublication } from './publication.mjs'
import { validate, withQualification } from './report.mjs'
import { cacheStats, measure, summarize } from './timings.mjs'
import { liveDigest, publishWeb, servingVersion } from '../../tooling/web/deploy.mjs'
import { worker, webApps } from '../../tooling/web/worker.mjs'

const apps = ['admin', 'guardian', 'teacher']
test('the grouped sources reproduce all workflows and actions and detect obsolete outputs', t => {
  const dir = mkdtempSync(join(tmpdir(), 'edaya-entries-'))
  t.after(() => rmSync(dir, {recursive:true, force:true}))
  cpSync(new URL('../ci/', import.meta.url), join(dir, 'ci'), {recursive:true})
  const output = join(dir, 'workflows')
  const generate = (...args) => execFileSync(process.execPath, [join(dir, 'ci/entries.mjs'), ...args],
    {cwd:dir, stdio:'pipe'})
  generate()
  generate('--check')
  const entries = readdirSync(output).filter(name => !name.startsWith('_') && !['cache-warm.yml','staging-source.yml','staging-web.yml'].includes(name))
  assert.equal(entries.length, 18)
  for (const app of [...webApps, 'common']) {
    for (const event of ['push', 'pr', 'deploy']) assert.ok(entries.includes(app + '-' + event + '.yml'))
  }
  for (const folder of ['workflows', 'actions']) {
    const files = path => readdirSync(path, {recursive:true}).filter(name => name.endsWith('.yml')).sort()
    const expected = new URL('../' + folder + '/', import.meta.url)
    const actual = join(dir, folder)
    assert.deepEqual(files(actual), files(expected))
    for (const name of files(actual))
      assert.deepEqual(readFileSync(join(actual, name)), readFileSync(new URL(name, expected)))
  }
  const edited = ['workflows/staff-pr.yml', 'workflows/_gate.yml', 'actions/setup/action.yml']
  for (const file of edited) writeFileSync(join(dir, file), 'local edit')
  assert.throws(() => generate('--check'), error =>
    edited.every(file => error.stderr.toString().includes(file)))
  for (const file of edited) assert.equal(readFileSync(join(dir, file), 'utf8'), 'local edit')
  generate()
  generate('--check')
  const extra = join(output, 'retired-deploy.yml')
  writeFileSync(extra, 'retired')
  assert.throws(() => generate('--check'), /retired-deploy.yml/)
  assert.equal(readFileSync(extra, 'utf8'), 'retired')
})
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
test('cache stats distinguish exact restores, fallbacks and misses inside Flutter setup', () => {
  const logs = [
    'Cache hit for: flutter-linux-abc\nCache hit for restore-key: flutter-pub-linux-xyz',
    'Cache not found for input keys: flutter-macos-abc\nCache hit for: flutter-pub-macos-abc',
    'Cache hit for: flutter-linux-abc\nCache not found for input keys: flutter-pub-linux-abc',
    'Cache hit for: flutter-pub-linux-abc\nFlutter SDK cache hit `true`, Pub cache `fallback`',
    'Flutter SDK cache hit `false`, Pub cache `exact`',
    'Flutter SDK cache hit `true`, Pub cache `miss`',
  ]
  const jobs = logs.map((_,id) => ({id,conclusion:'success',steps:[{
    name:'Run ./.github/actions/' + (id ? 'setup' : 'flutter'),conclusion:'success',
    started_at:new Date(0).toISOString(),completed_at:new Date(5000).toISOString(),
  }]}))
  assert.deepEqual(cacheStats(jobs,id => logs[id]),{
    setups:6,setupSeconds:30,sdkHits:4,sdkMisses:2,pubHits:2,pubFallbacks:2,pubMisses:2,
  })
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
  const report = {...job('report / report', 3, 24), steps:[
    job('Validate Guardian PR evidence', 7, 20),
    job('Report Guardian PR results', 20, 21),
  ]}
  assert.equal(measure(run,[report]).qualification,20)
  assert.equal(measure(run,[{...report,steps:[job('Validate native PR evidence',7,19)]}]).qualification,19)
  assert.throws(() => measure(run, [jobs[1]]))
  assert.throws(() => summarize([metrics]))
  assert.deepEqual(summarize([3, 9, 2, 1, 4].map(total => ({total}))).total, {median: 3, p95: 9})
})
test('selection unions paths and accounts for the trigger and destination', () => {
  const dart = ['apps/guardian/lib/screens/home.dart']
  assert.deepEqual(impact(dart).tasks, {guardian: ['android','integration','verify','web']})
  assert.deepEqual(impact(dart, {mode:'branch'}).tasks, {guardian:['verify']})
  assert.deepEqual(impact(dart, {target:'production'}).tasks.guardian, ['android','integration','ios','verify','web'])
  assert.deepEqual(impact(['apps/guardian/lib/firebase_options.dart']).tasks.guardian, ['android','integration','ios','verify','web'])
  assert.deepEqual(impact(['apps/teacher/ios/Runner/a.swift','apps/admin/test/integration/a.dart',
    'apps/guardian/test/home.dart','docs/a.md']).tasks,
    {admin:['integration'],guardian:['verify'],teacher:['ios']})
  assert.deepEqual(impact(['tooling/apple/release.rb']).tasks, {guardian:['ios'],teacher:['ios']})
  assert.deepEqual(impact(['apps/guardian/android/app/build.gradle']).tasks, {guardian:['android']})
  assert.deepEqual(impact(['apps/admin/web/index.html']).tasks, {admin:['web']})
  for (const file of ['.github/workflows/_pr_web.yml','tooling/web/worker.mjs'])
    assert.deepEqual(impact([file]).tasks, Object.fromEntries(webApps.map(app => [app, ['web']])))
  for (const app of ['guardian','teacher','entry'])
    assert.deepEqual(impact(['apps/'+app+'/web/index.html'], {app, mode:'release'}).tasks, {[app]:['web']})
  for (const app of ['guardian', 'teacher'])
    assert.deepEqual(impact(['apps/'+app+'/tool/main_web.dart'], {app,mode:'release'}).tasks, {[app]:['web']})
  assert.deepEqual(impact(['.github/actions/checks/chromium/action.yml']).tasks,
    {admin:['web'], guardian:['integration','web'], teacher:['web'], staff:['verify','web'],entry:['web']})
  assert.deepEqual(impact(['tooling/integration_tests/lib/src/config/integration_config.dart']).selected, apps)
  assert.equal(impact(['.github/workflows/_integration.yml'], {app: 'common'}).api, true)
  for (const path of ['.github/actions/checks/rust/action.yml','.github/actions/build-fixture/action.yml',
    '.github/actions/checks/bun/action.yml','.github/scripts/fixture.mjs']) {
    assert.deepEqual(impact([path]).tasks, {admin:['integration'], guardian:['integration'], teacher:['integration']})
    assert.equal(impact([path], {app:'common'}).api,true)
  }
  for (const path of ['.github/workflows/cache-warm.yml','.github/scripts/timings.mjs']) {
    assert.deepEqual(impact([path]).selected,[])
    assert.equal(impact([path]).common,true)
    assert.equal(impact([path]).api,false)
  }
  assert.deepEqual(impact(['.github/workflows/_build_android.yml']).tasks,
    {guardian:['android'], teacher:['android']})
  for (const platform of ['android','ios'])
    assert.deepEqual(impact(['.github/workflows/_pr_' + platform + '.yml']).tasks,
      {guardian:[platform], teacher:[platform]})
  assert.deepEqual(impact(['tooling/flutter_integration/route_inventory.dart']).tasks,
    {admin:['verify'], guardian:['verify'], teacher:['verify']})
  assert.equal(impact(['packages/edaya_shared/test/widget_test.dart']).docs, false)
  assert.deepEqual(impact(['packages/edaya_shared/test/widget_test.dart']).selected, [])
  for (const mode of ['pr','branch','release']) assert.equal(impact(['README.md'],{mode}).docs,true)
  assert.deepEqual(impact(undefined, {app:'teacher'}).tasks, {teacher:['android','integration','ios','verify','web']})
  assert.throws(() => impact(undefined, {app:'unknown'}))
  for (const paths of [undefined, [], ['pubspec.lock'], ['.github/workflows/_shared.yml']]) {
    assert.deepEqual(impact(paths).selected, [...apps, 'staff', 'entry'])
    assert.equal(impact(paths).api, true)
    assert.equal(impact(paths).common, true)
  }
})
test('shared inputs select just their consumers before resolving Rust', () => {
  const flutter = [...apps, 'staff']
  const shared = ['guardian', 'teacher', 'staff']
  for (const app of flutter) {
    const changed = impact(['apps/' + app + '/pubspec.yaml'])
    assert.equal(changed.common, true)
    assert.deepEqual(changed.selected, [app])
  }
  for (const [path, consumers] of Object.entries({
    'edaya_workbench/lib/panel.dart': ['admin', 'staff'],
    'edaya_shared/lib/session.dart': shared,
    'edaya_shared/lib/fonts/Inter-Bold.ttf': shared,
    'edaya_shared/lib/fonts/Inter-Regular.ttf': [...shared, 'entry'],
    'edaya_shared/assets/brand/edaya-horizontal-couleur.png': [...shared, 'entry'],
    'edaya_api_client/lib/client.dart': flutter,
    'edaya_auth/pubspec.yaml': flutter,
    'edaya_workbench/test/panel.dart': [],
  })) {
    const files = ['packages/' + path]
    assert.deepEqual(impact(files).selected, consumers, path)
    assert.equal(impact(files, {app:'common'}).common, true)
    for (const mode of ['branch', 'pr', 'release']) {
      for (const app of [...flutter, 'entry']) {
        assert.equal(impact(files, {app, mode}).docs, !consumers.includes(app), mode + ' ' + app + ' ' + path)
      }
    }
  }
  assert.deepEqual(impact(['packages/new_package/lib/code.dart']).selected.slice(0, 4), flutter)
  assert.deepEqual(impact(['apps/teacher/ios/Info.plist', 'packages/edaya_workbench/lib/a.dart']).tasks,
    {admin:['integration','verify','web'],teacher:['ios'],staff:['verify','web']})
})
test('Common requests the API fixture only for the shared packages used by that suite', () => {
  const design = 'packages/edaya_workbench/lib/theme.dart'
  const auth = 'packages/edaya_auth/lib/session.dart'
  for (const name of ['edaya_shared','edaya_workbench'])
    assert.equal(impact(['packages/' + name + '/lib/theme.dart'], {app:'common'}).api, false)
  for (const paths of [[auth, design], [design, auth], ['packages/edaya_api_client/lib/api.dart'], ['packages/new/lib/a.dart']])
    assert.equal(impact(paths, {app:'common'}).api, true)
})

test('Staff tests keep the checks but do not request a browser build on their own', () => {
  const test = 'apps/staff/test/draft_test.dart'
  assert.deepEqual(impact([test]).tasks, {staff:['verify']})
  assert.deepEqual(impact([test,'apps/staff/lib/main.dart']).tasks, {staff:['verify','web']})
  assert.deepEqual(impact(['apps/staff/tool/release_browser.mjs']).tasks, {staff:['verify','web']})
})
test('entry names, web packages and Staff changes keep their own scope', () => {
  for (const event of ['push', 'pr', 'deploy']) {
    const path = '.github/workflows/teacher-' + event + '.yml'
    assert.deepEqual(impact([path]).selected, ['teacher'])
    assert.equal(impact([path], {app:'guardian'}).docs, true)
  }
  const android = ['.github/ci/native/build_android.workflow.yml', '.github/workflows/_build_android.yml']
  assert.deepEqual(impact(android, {app:'teacher'}).tasks, {teacher:['android']})
  assert.equal(impact(android.slice(0,1), {app:'common'}).common, true)
  assert.deepEqual(impact(['apps/staff/lib/main.dart']).selected, ['staff'])
  for (const name of ['_staff'])
    assert.deepEqual(impact(['.github/workflows/' + name + '.yml']).selected, ['staff'])
  assert.equal(impact(['apps/admin/lib/main.dart'], {app:'staff'}).docs, true)
  assert.equal(impact(['apps/staff/docs/setup.md'], {app:'staff'}).docs, true)
  assert.deepEqual(impact(['apps/staff/lib/main.dart', 'apps/teacher/test/day.dart'],
    {app:'teacher'}).tasks, {teacher:['verify']})
  assert.deepEqual(impact(['apps/staff/lib/main.dart'], {app:'staff'}).tasks, {staff:['verify', 'web']})
  assert.deepEqual(impact(undefined, {app:'staff', mode:'branch'}).tasks, {staff:['verify']})
  for (const app of ['staff','entry']) {
    assert.deepEqual(impact(undefined, {app,mode:'release'}).selected, [app])
    assert.deepEqual(destinationsFor(app),['web_' + app])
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
    /"dev" in Maya-Invest\/edaya_backend \(HTTP 404\).*BACKEND_CHECKOUT_TOKEN/)
  await assert.rejects(rustRevision('dev', true, ''), /BACKEND_CHECKOUT_TOKEN is required/)
})
test('authorization errors and explicit Rust refs never select a substitute', async () => {
  for (const [match, status] of [[true, 403], [false, 404], [false, 422]]) {
    const request = async () => ({status})
    await assert.rejects(rustRevision('staging', match, 'test-token', request), /ref "staging"/)
  }
})
test('only manual dispatches can release their own branch tip', () => {
  assert.throws(() => validateTarget('release', 'production', 'refs/heads/main', 'a', 'a', 'push'))
  validateTarget('release', 'staging', 'refs/heads/staging', 'a', 'a', 'workflow_dispatch')
  assert.throws(() => validateTarget('release', 'staging', 'refs/heads/staging', 'a', 'a', 'push'))
  for (const ref of ['refs/heads/dev','refs/heads/main','refs/tags/staging'])
    assert.throws(() => validateTarget('release', 'staging', ref, 'a', 'a', 'push'))
  assert.throws(() => validateTarget('release', 'staging', 'refs/heads/staging', 'a', 'b', 'push'))
  assert.throws(() => validateTarget('release', 'staging', 'refs/heads/staging', 'a', 'a', 'pull_request'))
  for (const ref of ['refs/heads/staging','refs/tags/main'])
    assert.throws(() => validateTarget('release', 'production', ref, 'a', 'a', 'push'))
  assert.throws(() => validateTarget('release', 'production', 'refs/heads/main', 'a', 'b', 'workflow_dispatch'))
  assert.throws(() => validateTarget('release', 'production', 'refs/heads/main', 'a', 'a', 'pull_request'))
})
test('staging and production pushes can neither reserve store builds nor publish', () => {
  for (const name of ['_shared','_reserve_store_build','_deploy_cloudflare','_publish_play','_upload_testflight','_submit_app_review']) {
    const workflow = readFileSync(new URL('../workflows/' + name + '.yml', import.meta.url), 'utf8')
    assert.doesNotMatch(workflow, /github.event_name == 'push'/, name)
    assert.match(workflow, /github.event_name == 'workflow_dispatch'/, name)
  }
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
test('unbound Workers are distinct for every application and environment', () => {
  const names = new Set()
  for (const target of ['staging', 'production']) {
    for (const app of webApps) {
      const config = worker(app, target)
      assert.ok(!['edaya-webadmin','edaya-webadmin-staging','edaya-webapp-prod','edaya-webapp-staging'].includes(config.name))
      assert.equal(config.name, app === 'admin' && target === 'staging' ?
        'edaya-webadmin-dart-staging' : 'edaya-' + target + '-' + (app === 'entry' ? 'app' : app))
      assert.equal(config.domains, undefined)
      assert.equal(config.routes, undefined)
      assert.equal(config.workersDev, false)
      assert.equal(config.previewUrls, false)
      assert.equal(config.assets.notFoundHandling, 'single-page-application')
      names.add(config.name)
    }
  }
  assert.equal(names.size, 10)
  assert.throws(() => worker('admin', 'local'))
  assert.throws(() => worker('api', 'production'))
  assert.throws(() => worker('../staff', 'staging'))
})
test('web publication compares the active Worker and rejects split traffic', async () => {
  const live = {id:'current',versions:[{version_id:'active',percentage:100}]}
  const api = async path => path.endsWith('/deployments') ? {deployments:[live,{versions:[]}]} :
    {id:'active',annotations:{'workers/message':'edaya-sha256:'+payload.digest}}
  assert.equal(await liveDigest(worker('admin','staging').name,api),payload.digest)
  assert.equal(await liveDigest(worker('staff','production').name,async()=>null),null)
  assert.throws(()=>servingVersion([{versions:[{version_id:'new',percentage:20}]}]))
})
for (const app of webApps) test(app + ' requires a fresh decision for the active deployment, including after rollback', async () => {
  const report = {environment:'staging', release:true, application:app, webDigest:payload.digest, runId:'18', attempt:'1',
    artifacts:{['web_' + app]:{['.release/' + app + '/web/index.html']:payload.digest}}}
  const name = worker(app,'staging').name
  const authorization = name + ':18:' + payload.digest + ':'
  const ops = {
    approval: authorization + 'absent',
    lookup: async path => {
      assert(path.startsWith('/workers/scripts/' + name + '/'))
      return !active ? null : path.endsWith('/deployments')
        ? {deployments:[{id:active.deployment,versions:[{percentage:100,version_id:active.version}]}]}
        : {id:active.version,annotations:{'workers/message':'edaya-sha256:'+active.digest}}
    },
    upload: async (target, digest) => {
      uploads++
      active = {deployment:'new', version:'next', digest}
    },
    pause: async () => {},
  }
  let active = null, uploads = 0
  for (const approval of [undefined, '', 'other:18:' + payload.digest + ':absent'])
    await assert.rejects(publishWeb(app,'staging',report,{...ops,approval}))
  assert.equal(uploads, 0)
  assert.equal((await publishWeb(app,'staging',report,ops)).changed,true)
  ops.approval = authorization + 'new:next'
  assert.equal((await publishWeb(app,'staging',report,ops)).changed,false)
  active = {deployment:'restored', version:'old', digest:'a'.repeat(64)}
  await assert.rejects(publishWeb(app,'staging',report,ops))
  await assert.rejects(publishWeb(app,'staging',report,{...ops,approval:authorization+'original:old'}))
  ops.approval = authorization + 'restored:old'
  for (const change of [{runId:'19'}, {attempt:'2'}, {webDigest:'e'.repeat(64)}, {artifacts:{}}, {application:'other'}])
    await assert.rejects(publishWeb(app,'staging',{...report,...change},ops))
  await assert.rejects(publishWeb(app,'production',report,ops))
  await assert.rejects(publishWeb(app,'staging',report,{...ops,lookup:async()=>{throw Error('403')}}))
  assert.equal(uploads, 1)
  const result = await publishWeb(app,'staging',report,ops)
  assert.deepEqual(result,{worker:name,changed:true,deployment:'new',version:'next',digest:payload.digest})
  assert.equal(uploads, 2)
  await assert.rejects(publishWeb(app,'staging',report,{...ops,approval:authorization+'absent',lookup:async()=>null}),/incomplete/)
})
test('a real upload after rollback records the new Worker deployment even when the last receipt has the same digest', async () => {
  const key = 'web_admin'
  const receipt = {key,source:'a',digest:payload.digest,input:payload.input,run:'18',attempt:'1'}
  const old = {...receipt,run:'17',deployment:'first',version:'original'}
  const result = {worker:'edaya-webadmin-dart-staging',changed:true,deployment:'redeployed',version:'next',digest:receipt.digest}
  const history = [{environment:'staging',task:'flutter-web_admin',sha:'a',payload:old}]
  const statuses = []
  const api = async (path, body) => {
    if (path.startsWith('deployments?')) return history
    if (path === 'deployments') {
      history.unshift({...body,sha:body.ref})
      return {id:43}
    }
    assert.equal(path, 'deployments/43/statuses')
    statuses.push(body.state)
  }
  assert.equal(await recordPublication(receipt,'staging',result,api),'published')
  assert.equal(history.length,2)
  assert.deepEqual(statuses,['success'])
  assert.equal(history[0].payload.uploaded, true)
  assert.equal(history[0].payload.deployment, 'redeployed')
  assert.equal(history[0].payload.version, 'next')
  assert.equal(history[0].payload.run, '18')
  assert.equal(await recordPublication(receipt,'staging',{...result,changed:false},api),'verified existing release')
  for (const wrong of [null, {...result,digest:'wrong'}, {...result,version:''}, {...result,worker:'wrong'}])
    await assert.rejects(recordPublication(receipt,'staging',wrong,api))
  assert.equal(history.length,2)
})
test('a missing receipt for an unchanged Worker reports verification and backfill without claiming an upload', async () => {
  const receipt = {key:'web_admin',source:'a',digest:payload.digest,input:payload.input,run:'18',attempt:'1'}
  const result = {worker:'edaya-webadmin-dart-staging',changed:false,deployment:'current',version:'live',digest:receipt.digest}
  const writes = []
  const api = async (path, body) => {
    if (path.startsWith('deployments?')) return []
    if (path === 'deployments') {
      writes.push(body.payload)
      return {id:44}
    }
    assert.equal(path, 'deployments/44/statuses')
  }
  assert.equal(await recordPublication(receipt,'staging',result,api),'verified existing release and recorded receipt')
  assert.equal(writes.length,1)
  assert.equal(writes[0].uploaded,false)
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
    assert.deepEqual(destinationsFor(app, ['web']), ['web_' + app])
    if (app !== 'admin') {
      assert.deepEqual(destinationsFor(app, ['android']), ['android_' + app, 'ios_' + app])
      assert.deepEqual(destinationsFor(app, ['verify']), [])
    }
    assert.deepEqual(destinationsFor(app), app === 'admin' ? ['web_admin'] : ['android_'+app,'ios_'+app,'web_'+app])
  }
  assert.throws(() => destinationsFor('common'))
  assert.throws(() => impact(undefined,{app:'common',mode:'release'}))
  assert.deepEqual(impact(['pubspec.lock'], {app:'common'}).selected, [])
})
test('branch reports require only verification jobs, even for platform changes', () => {
  for (const app of apps) {
    const path = app === 'admin' ? 'web/index.html' : 'ios/Runner/App.swift'
    const context = {mode:'branch', backend:'rust', ...impact(['apps/' + app + '/' + path],{app,mode:'branch'})}
    const hashes = app === 'admin' ? {web:'w'} : {android:'a',ios:'i',web:'w'}
    const build = Object.fromEntries(Object.keys(hashes).map(platform => [platform, false]))
    const row = {check:true,verify:true,integration:false,hashes,build}
    const plan = {context,common:false,api:false,rust:false,reserve:false,apps:{[app]:row}}
    const success = {result:'success'}
    const results = {prepare:{...success,outputs:{ctx:JSON.stringify(context),plan:JSON.stringify(plan),release:'false'}},
      quality:success,unit:success,qualification:success}
    const check = jobs => validate(jobs,app,'push','refs/heads/feature')
    check(results)
    for (const name of ['release_checks','integration','reserve','android','ios','web','browser','publish_ios'])
      assert.throws(() => check({...results,[name]:{result:'skipped'}}), /Unexpected job/)
    for (const name of Object.keys(results)) {
      const missing = {...results}
      delete missing[name]
      assert.throws(() => check(missing), /Missing job/)
      assert.throws(() => check({...results,[name]:{result:'skipped'}}), /Unexpected result/)
    }
    assert.throws(() => validate(results,app,'push','refs/heads/staging'))
    assert.throws(() => validate(results,app,'pull_request'))
    assert.throws(() => validate(results,app,'workflow_dispatch'))
  }
})
test('a documentation-only push can skip verification but cannot include release jobs', () => {
  const context = {mode:'branch', ...impact(['docs/help.md'],{app:'admin',mode:'branch'})}
  const skipped = {result:'skipped'}
  const results = {prepare:{result:'success',outputs:{ctx:JSON.stringify(context),release:'false'}},
    quality:skipped, unit:skipped, qualification:skipped}
  const check = jobs => validate(jobs,'admin','push','refs/heads/topic')
  check(results)
  assert.throws(() => check({...results,publish_web:skipped}), /Unexpected job/)
  assert.throws(() => check({...results,quality:{result:'success'}}), /Unexpected result/)
})
test('a release with current receipts keeps the deployment graph and skips delivery', () => {
  const context = {mode:'release', backend:'rust',
    ...impact(['apps/guardian/ios/Runner/App.swift'],{app:'guardian',mode:'release'})}
  const guardian = {check:false,verify:false,integration:false,hashes:{ios:'a',android:'b',web:'w'},build:{ios:false,android:false,web:false}}
  const previous = {ios_guardian:{input:'a'},android_guardian:{input:'b'}}
  const plan = {context,common:false,api:false,rust:false,reserve:false,previous,apps:{guardian}}
  const results = {prepare:{result:'success',outputs:{ctx:JSON.stringify(context),release:'true',plan:JSON.stringify(plan)}}}
  for (const name of ['quality','unit','integration','release_checks','reserve','android','ios',
    'web','browser','publish_web','qualification','publish_ios','publish_android']) results[name] = {result:'skipped'}
  const check = jobs => validate(jobs,'guardian','workflow_dispatch','refs/heads/staging')
  check(results)
  assert.throws(() => check({...results,publish_ios:{result:'success'}}), /Unexpected result/)
  delete results.reserve
  assert.throws(() => check(results), /Missing job/)
})
for (const app of ['guardian','teacher']) test(app + ' PRs validate the exact job list and qualification step', () => {
  const context = {mode:'pr',backend:'rust',
    ...impact(['apps/'+app+'/ios/Runner/App.swift'],{app})}
  const row = {check:true,verify:false,integration:false,build:{ios:true,android:false,web:false},hashes:{ios:'a',android:'b',web:'w'}}
  const plan = {context,common:false,api:false,rust:false,reserve:false,previous:{},apps:{[app]:row}}
  const skipped = {result:'skipped'}
  const success = {result:'success'}
  const results = {prepare:{...success,outputs:{ctx:JSON.stringify(context),plan:JSON.stringify(plan),release:'false'}},
    rust:skipped,quality:skipped,unit:skipped,integration:skipped,android:skipped,ios:success,web:skipped}
  const check = (needs, outcome) => validate(withQualification(needs,outcome,app,'pull_request'),
    app,'pull_request','refs/pull/15/merge')
  check(results,'success')
  for (const result of ['skipped','failure','cancelled','abandoned',undefined]) {
    assert.throws(() => check(results,result))
    assert.throws(() => check({...results,ios:{result}},'success'))
  }
  assert.throws(() => check({...results,integration:success},'success'), /integration/)
  assert.throws(() => check({...results,qualification:success},'success'))
  assert.throws(() => withQualification(results,'success',app,'push'))
  assert.throws(() => withQualification(results,'success','admin','pull_request'))
  const docs = {mode:'pr',...impact(['docs/help.md'],{app})}
  const empty = {...results,ios:skipped,prepare:{...success,outputs:{ctx:JSON.stringify(docs),release:'false'}}}
  check(empty,'skipped')
  assert.throws(() => check(empty,'success'))
})
test('Admin PRs require the combined web job and its qualification', () => {
  const context = {mode:'pr', backend:'rust', ...impact(['.github/workflows/_pr_web.yml'],{app:'admin'})}
  const admin = {check:true,verify:false,integration:false,hashes:{web:'input'},build:{web:true}}
  const plan = {context,reserve:false,common:false,api:false,rust:false,previous:{},apps:{admin}}
  const skipped = {result:'skipped'}
  const success = {result:'success'}
  const results = {prepare:{...success,outputs:{ctx:JSON.stringify(context),release:'false',plan:JSON.stringify(plan)}},
    rust:skipped, integration:skipped, quality:skipped, unit:skipped, web:success, qualification:success}
  const check = jobs => validate(jobs,'admin','pull_request','refs/pull/15/merge')
  check(results)
  assert.throws(() => check({...results,browser:success}), /Unexpected job/)
  for (const job of ['web','qualification'])
    for (const result of ['skipped','failure','cancelled','abandoned'])
      assert.throws(() => check({...results,[job]:{result}}))
})
test('an Admin release checks every prerequisite and only its own jobs', () => {
  const context = {mode:'release', backend:'rust', ...impact(['apps/admin/lib/main.dart'],{app:'admin',mode:'release'})}
  const admin = {check:true,verify:true,integration:true,hashes:{web:'input'},build:{web:true}}
  const plan = {context,reserve:false,common:true,api:true,rust:true,previous:{},apps:{admin}}
  const results = {}
  for (const job of ['prepare','quality','unit','release_checks','integration','web','browser','qualification','publish_web'])
    results[job] = {result:'success'}
  results.prepare.outputs = {ctx:JSON.stringify(context),rust:context.backend,release:'true',plan:JSON.stringify(plan)}
  const check = jobs => validate(jobs,'admin','workflow_dispatch','refs/heads/main')
  check(results)
  assert.throws(() => validate(results,'admin','push','refs/heads/staging'), /identity/)
  assert.throws(() => validate(results,'admin','push','refs/heads/main'), /identity/)
  assert.throws(() => validate(results,'admin','push','refs/heads/topic'))
  assert.throws(() => validate(results,'admin','workflow_dispatch','refs/heads/topic'), /identity/)
  assert.throws(() => validate(results,'teacher','push','refs/heads/main'))
  for (const job of Object.keys(results))
    for (const result of ['skipped','failure','cancelled',undefined])
      assert.throws(() => check({...results,[job]:{result}}))
  results.prepare.outputs.rust = 'other'
  assert.throws(() => check(results))
})
test('a Teacher iOS PR needs no Android, web, store or other application work', () => {
  const context = {mode:'pr',backend:'rust',...impact(['apps/teacher/ios/Runner/App.swift'],{app:'teacher'})}
  const teacher = {check:true,verify:false,integration:false,build:{ios:true,android:false,web:false},hashes:{ios:'a',android:'b',web:'w'}}
  const plan = {context,common:false,api:false,rust:false,reserve:false,apps:{teacher}}
  const results = {prepare:{result:'success',outputs:{ctx:JSON.stringify(context),plan:JSON.stringify(plan),release:'false'}},
    qualification:{result:'success'},ios:{result:'success'}}
  const skip = {result:'skipped'}
  for (const job of ['reserve','quality','unit','release_checks','integration','android','web','browser','publish_web','publish_ios','publish_android'])
    results[job] = skip
  validate(results,'teacher', 'workflow_dispatch')
  for (const ref of ['refs/heads/staging', 'refs/heads/main']) {
    validate(results, 'teacher', 'push', ref)
    for (const name of ['reserve', 'publish_web', 'publish_ios', 'publish_android'])
      assert.throws(() => validate({...results,[name]:{result:'success'}}, 'teacher', 'push', ref))
  }
  assert.throws(() => validate(results,'teacher','pull_request'), /Unexpected job/)
  for (const job of ['reserve','browser','publish_web','publish_ios','publish_android','release_checks']) delete results[job]
  results.rust = skip
  validate(results,'teacher','pull_request')
  assert.throws(() => validate({...results,rust:{result:'success'}},'teacher','pull_request'))
  assert.throws(() => validate({...results,ios:{result:'abandoned'},qualification:skip},
    'teacher','pull_request'), /ios was abandoned.*re-run all jobs/)
  assert.throws(() => validate(results,'teacher','push'))
  assert.throws(() => validate({...results,ios:skip},'teacher','pull_request'))
  assert.throws(() => validate({...results,android:{result:'success'}},'teacher','pull_request'))
  plan.apps.teacher.build.ios = false
  results.prepare.outputs.plan = JSON.stringify(plan)
  assert.throws(() => validate(results,'teacher','pull_request'),/Invalid build scope/)
})
test('PR integrations require the verified revision from the parallel fixture job', () => {
  const app = 'teacher'
  const context = {mode:'pr',backend:'rust',...impact(['apps/teacher/integration_test/a.dart'],{app})}
  const teacher = {check:true, verify:false, integration:true, build:{ios:false,android:false,web:false}, hashes:{ios:'a',android:'b',web:'w'}}
  const plan = {context,common:false,api:false,rust:true,reserve:false,apps:{teacher}}
  const skip = {result:'skipped'}
  const results = {prepare:{result:'success',outputs:{ctx:JSON.stringify(context),plan:JSON.stringify(plan),release:'false'}},
    quality:skip,unit:skip,android:skip,ios:skip,web:skip,qualification:{result:'success'},integration:{result:'success'}}
  const check = rust => validate({...results,rust},app,'pull_request')
  check({result:'success',outputs:{revision:context.backend}})
  for (const result of ['abandoned','skipped','cancelled','failure'])
    assert.throws(() => check({result,outputs:{revision:context.backend}}))
  assert.throws(() => check({result:'success',outputs:{revision:'stale'}}))
  assert.throws(() => validate(results,app,'pull_request'),/Missing job rust/)
})
for (const app of webApps) test(app + ' web-only deployment validates the exact graph with no native receipts', () => {
  const context = {mode:'release',backend:'rust',
    ...impact(['apps/' + app + '/web/index.html'],{app,mode:'release'})}
  const shared = app !== 'entry'
  const native = ['guardian','teacher'].includes(app)
  const integrated = native || app === 'admin'
  const hashes = native ? {web:'w',android:'a',ios:'i'} : {web:'w'}
  const build = native ? {web:true,android:false,ios:false} : {web:true}
  const row = {check:true,verify:shared,integration:integrated,hashes,build}
  const plan = {context,common:shared,api:shared,rust:shared,reserve:false,previous:{},apps:{[app]:row}}
  const success = {result:'success'}
  const skip = {result:'skipped'}
  const results = {
    prepare:{...success,outputs:{ctx:JSON.stringify(context),plan:JSON.stringify(plan),release:'true',
      rust:shared ? 'rust' : ''}},
    web:success,browser:success,qualification:success,publish_web:success,
  }
  if (shared) Object.assign(results, {quality:success,unit:success,release_checks:success})
  if (integrated) results.integration = success
  if (native) Object.assign(results, {android:skip,ios:skip,reserve:skip,publish_android:skip,publish_ios:skip})
  const check = jobs => validate(jobs,app,'workflow_dispatch','refs/heads/staging')
  check(results)
  for (const job of ['web','browser','qualification','publish_web'])
    assert.throws(() => check({...results,[job]:skip}), /Unexpected result/)
  assert.throws(() => check({...results,reserve:success}))
  assert.throws(() => check({...results,publish_android:success}))
})

test('only this repository’s dev branch can promote through a staging PR', () => {
  const yaml = readFileSync(new URL('../workflows/_prepare_pr.yml', import.meta.url), 'utf8')
  const command = yaml.match(/if \[ "\$GITHUB_BASE_REF" = staging \]; then[\s\S]*?\n +fi/)?.[0]
  assert.ok(command)
  const repository = 'Maya-Invest/edaya_frontend'
  for (const base of ['staging', 'main']) for (const head of ['dev', 'topic']) for (const source of [repository, 'fork/edaya_frontend']) {
    const check = () => execFileSync('bash', ['-ec', command], {env: {
      GITHUB_BASE_REF: base, GITHUB_HEAD_REF: head, GITHUB_REPOSITORY: repository, HEAD_REPOSITORY: source,
    }})
    if (base === 'main' || (head === 'dev' && source === repository)) check()
    else assert.throws(check)
  }
})

test('even docs-only staging PRs must come from dev in the same repository', () => {
  const gate = readFileSync(new URL('../workflows/staging-source.yml', import.meta.url), 'utf8')
  assert.match(gate, /on:\n  pull_request:\n    branches: \[staging\]\npermissions: \{\}/)
  assert.doesNotMatch(gate, /paths|uses:|secrets|if:/)
  assert.match(gate, /HEAD_REPOSITORY: \$\{\{ github.event.pull_request.head.repo.full_name \}\}/)
  const command = gate.split('run: |\n')[1]
  const repository = 'Maya-Invest/edaya_frontend'
  for (const head of ['dev', 'hotfix']) for (const source of [repository, 'fork/edaya_frontend']) {
    const check = () => execFileSync('bash', ['-ec', command], {env: {
      GITHUB_HEAD_REF: head, GITHUB_REPOSITORY: repository, HEAD_REPOSITORY: source,
    }})
    if (head === 'dev' && source === repository) check()
    else assert.throws(check)
  }
})

import { execFileSync } from 'node:child_process'
import { appendFileSync } from 'node:fs'
import { pathToFileURL } from 'node:url'
import { entryAssets, packageConsumers } from '../ci/triggers/paths.mjs'
import { pin } from './release.mjs'

const nativeApps = ['guardian', 'teacher']
const integratedApps = ['admin', ...nativeApps]
const apps = [...integratedApps, 'staff', 'entry']
const git = (...args) => execFileSync('git', args, { encoding: 'utf8' }).trim()

// Keep the gate output bounded even for large PRs. Combine changes by union,
// including both sides of a rename. Only recognized paths can narrow coverage.
export function impact(paths, { mode = 'pr', target = 'staging', app = '' } = {}) {
  const tasks = Object.fromEntries(apps.map(name => [name, new Set()]))
  let common = false, api = false
  const add = (name, ...jobs) => jobs.forEach(job => tasks[name].add(job))
  function runtime(name, native = true) {
    add(name, 'web')
    if (name === 'entry') return
    add(name, 'verify')
    if (name === 'staff') return
    add(name, 'integration')
    if (nativeApps.includes(name)) {
      add(name, 'android')
      if (native || target === 'production') add(name, 'ios')
    }
  }
  function full() {
    common = api = true
    for (const name of apps) runtime(name)
  }
  if (app && ![...apps, 'common'].includes(app)) throw Error('Invalid workflow scope')
  if (app === 'common' && mode === 'release') throw Error('Checks cannot publish')
  if (!paths?.length) full()
  else for (const path of paths) {
    if (path.endsWith('.md') || path.includes('/docs/')) continue
    if (/^(docs\/|spec\/levit\/|store-screenshots\/)/.test(path)) continue
    // Generated paths below identify the affected platforms. The source
    // alone also schedules Common so it can catch a missed regeneration.
    if (path.startsWith('.github/ci/') || path === '.github/workflows/cache-warm.yml' ||
        path === '.github/scripts/timings.mjs') {
      common = true
      continue
    }
    const workflow = /^\.github\/workflows\/([a-z_]+)(?:-(?:push|pr|deploy))?\.yml$/.exec(path)?.[1]
    if (['.github/workflows/staging-web.yml', '.github/scripts/staging-web.mjs'].includes(path)) {
      common = true
      add('admin', 'web')
      add('staff', 'web')
      continue
    }
    if (path.startsWith('apps/entry/')) {
      runtime('entry')
      continue
    }
    // Common checks the package graph when an app adds or drops a dependency.
    if (/^apps\/[^/]+\/pubspec\.yaml$/.test(path)) common = true
    if (path.startsWith('apps/staff/test/') || path === 'apps/staff/analysis_options.yaml') {
      add('staff', 'verify')
      continue
    }
    if (path.startsWith('apps/staff/') || ['staff', '_staff'].includes(workflow) ||
        path.startsWith('.github/actions/checks/staff/')) {
      runtime('staff')
      continue
    }
    const match = /^apps\/(admin|guardian|teacher)\/(.+)$/s.exec(path)
    if (match) {
      const [, name, file] = match
      if (/^(test\/integration\/|integration_test\/|test_driver\/)/.test(file)) add(name, 'integration')
      else if (/^(test\/|analysis_options\.yaml$)/.test(file)) add(name, 'verify')
      else if (file.startsWith('web/') || file === 'tool/main_web.dart') add(name, 'web')
      else if (name !== 'admin' && /^(android|ios)\//.test(file)) add(name, file.split('/')[0])
      else {
        const portable = /^(lib|assets)\//.test(file)
        const bridge = /firebase|push|platform|native|plugin|channel|notification|permission|storage|camera|file_picker/i.test(file)
        runtime(name, !portable || bridge)
      }
    } else if (/^tooling\/(apple|repo)\/test\/|^packages\/[^/]+\/test\/|^\.github\/scripts\/[^/]+\.test\.mjs$/.test(path)) {
      common = true
    } else if (path.startsWith('packages/')) {
      common = true
      const consumers = packageConsumers.get(path.split('/')[1])
      if (!consumers) {
        full()
        break
      }
      for (const name of consumers) {
        if (name === 'api') api = true
        else runtime(name)
      }
      if (entryAssets.includes(path)) runtime('entry')
    } else if (path.startsWith('tooling/apple/') || path.startsWith('.github/actions/upload-ios/') ||
        ['_build_ios', '_pr_ios', '_upload_testflight', '_submit_app_review'].includes(workflow)) {
      common = true
      for (const name of nativeApps) add(name, 'ios')
    } else if (path.startsWith('android-signing/') || /^tooling\/repo\/lib\/src\/(android|play)\.dart$/.test(path) ||
        ['_build_android', '_pr_android', '_publish_play'].includes(workflow)) {
      common = true
      for (const name of nativeApps) add(name, 'android')
    } else if (['_build_web', '_pr_web', '_test_web_release', '_deploy_cloudflare'].includes(workflow) ||
        path.startsWith('tooling/web/')) {
      common = true
      for (const name of apps) add(name, 'web')
    } else if (/^tooling\/integration_tests\//.test(path)) {
      common = api = true
      if (/\/(features|scenarios)\.json$/.test(path)) {
        for (const name of integratedApps) add(name, 'verify', 'integration')
      } else if (!path.startsWith('tooling/integration_tests/test/')) {
        for (const name of integratedApps) add(name, 'integration')
      }
    } else if (path === 'tooling/flutter_integration/route_inventory.dart') {
      for (const name of integratedApps) add(name, 'verify')
    } else if (path === 'tooling/flutter_integration/levit_fixtures.dart') {
      for (const name of nativeApps) add(name, 'verify', 'integration')
    } else if (apps.includes(workflow)) {
      common = true
      runtime(workflow)
    } else if (['_integration', '_prepare_rust'].includes(workflow) ||
        /^\.github\/actions\/(build-fixture|checks\/(bun|rust))\//.test(path) ||
        path === '.github/scripts/fixture.mjs' || path === 'tooling/repo/lib/src/rust_worker.dart') {
      common = api = true
      for (const name of integratedApps) add(name, 'integration')
    } else if (path.startsWith('.github/actions/checks/chromium/')) {
      common = true
      runtime('staff')
      add('guardian', 'integration')
      for (const name of apps) add(name, 'web')
    } else if (workflow === '_check') {
      common = true
      for (const name of [...integratedApps, 'staff']) add(name, 'verify')
    } else {
      full()
      break
    }
  }
  // Intersect the complete diff with this entry before resolving Rust or
  // reading receipts. Another app can never enter this run, even on a retry.
  const selected = apps.filter(name => (!app || app === name) && tasks[name].size)
  if (app && app !== 'common') common = api = false
  if (app === 'common') common = true
  if (mode === 'branch') {
    api = false
    for (const name of selected) tasks[name] = new Set([name === 'entry' ? 'web' : 'verify'])
  }
  return {
    app, selected, common, api, docs: !common && !selected.length,
    tasks: Object.fromEntries(selected.map(name => [name, [...tasks[name]].sort()])),
  }
}

export function changedPaths(base, source, cwd = process.cwd()) {
  if (!/^[a-f0-9]{40}$/.test(base) || /^0+$/.test(base)) return
  try {
    return execFileSync('git', ['diff', '--no-renames', '--name-only', '-z', base, source, '--'],
      { cwd, encoding: 'utf8', maxBuffer: 16 * 1024 * 1024 }).split('\0').filter(Boolean)
  } catch { /* Missing history must expand coverage. */ }
}

export function validateTarget(mode, target, ref, sha, source, event) {
  if (!['branch', 'pr', 'release'].includes(mode) || !['production', 'staging'].includes(target))
    throw Error('Unknown execution mode or target')
  if (mode === 'release' && (event !== 'workflow_dispatch' ||
      ref !== 'refs/heads/' + (target === 'production' ? 'main' : 'staging') || source !== sha))
    throw Error('Release source or destination mismatch')
}

const rustRepo = pin.repository

export async function rustRevision(ref, allowFallback, token, request = fetch) {
  if (!token) throw Error('BACKEND_CHECKOUT_TOKEN is required to read ' + rustRepo)
  const response = await request('https://api.github.com/repos/' + rustRepo + '/commits/' + encodeURIComponent(ref), {
    headers: { Authorization: 'Bearer ' + token, Accept: 'application/vnd.github+json' }
  })
  if (allowFallback && ref !== 'dev' && [404, 422].includes(response.status))
    return rustRevision('dev', false, token, request)
  if (!response.ok) {
    const hint = [401, 403, 404].includes(response.status)
      ? '. Verify the ref exists and BACKEND_CHECKOUT_TOKEN can read repository contents.'
      : ''
    throw Error(`Cannot resolve ref ${JSON.stringify(ref)} in ${rustRepo} (HTTP ${response.status})${hint}`)
  }
  const { sha } = await response.json()
  if (!/^[a-f0-9]{40}$/.test(sha)) throw Error('Invalid Rust revision')
  return sha
}

async function gate(env) {
  const { MODE: mode, TARGET: target } = env
  const source = git('rev-parse', 'HEAD')
  validateTarget(mode, target, env.GITHUB_REF, env.GITHUB_SHA, source, env.GITHUB_EVENT_NAME)
  if (mode === 'release' && (env.BACKEND_REF || env.SOURCE_REF !== env.GITHUB_SHA))
    throw Error('Release runs cannot override revisions')
  const selection = impact(changedPaths(env.BASE_SHA, source), { mode, target, app: env.APP })
  const { selected, docs } = selection
  // Reused staging PR bundles must exercise the pinned API, even if Rust dev moves.
  const stagingWeb = env.GITHUB_EVENT_NAME === 'pull_request' && env.GITHUB_BASE_REF === 'staging' &&
    ['admin', 'staff'].includes(env.APP)
  const match = !stagingWeb && mode !== 'release' && env.GITHUB_EVENT_NAME !== 'workflow_dispatch' &&
    !(env.GITHUB_EVENT_NAME === 'push' && ['main', 'staging'].includes(env.GITHUB_REF_NAME))
  const pinned = mode === 'release' || (!match && !env.BACKEND_REF)
  const ref = pinned ? pin.commit : match ? (env.GITHUB_HEAD_REF || env.GITHUB_REF_NAME) :
    env.BACKEND_REF
  const backend = docs ? '' : await rustRevision(ref, match, env.BACKEND_CHECKOUT_TOKEN)
  if (!docs && pinned && backend !== pin.commit) throw Error('Rust release revision mismatch')
  const ctx = { mode, target, source, backend, ...selection, run: env.GITHUB_RUN_ID, attempt: env.GITHUB_RUN_ATTEMPT }
  appendFileSync(env.GITHUB_OUTPUT, 'ctx=' + JSON.stringify(ctx) + '\n')
  appendFileSync(env.GITHUB_STEP_SUMMARY, 'Mode `' + mode + '` • target `' + target + '` • affected ' +
    (selected.join(', ') || (docs ? 'no matching work' : 'shared checks only')) + '\n\nMobile `' + source + '`, Rust `' + backend + '`\n')
}
if (import.meta.url === pathToFileURL(process.argv[1]).href) await gate(process.env)

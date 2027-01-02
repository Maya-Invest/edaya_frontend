// Render the two directory layouts expected by GitHub from the grouped CI sources.
import { existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs'
import { basename, dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { paths } from './triggers/paths.mjs'

const read = name => readFileSync(new URL(name + '.yml', import.meta.url), 'utf8').trimEnd()
const indent = text => text.replace(/^/gm, '  ')
const triggers = {push: 'Push', pr: 'PR', deploy: 'Deploy'}
const apps = ['common', 'staff', 'guardian', 'teacher', 'admin', 'entry']
const canPublish = app => app !== 'common'

// These are separate call graphs. Branch checks have no fixture job and
// Staff and Entry have no dedicated Rust integration suite.
function preparation(name, {plan = false, rust = false} = {}) {
  const header = read('prepare/header').replace('__name__', name)
  return [
    header,
    ...(plan ? ['      plan:', '        value: ${{ jobs.fingerprint.outputs.plan }}'] : []),
    ...(rust ? ['      rust:', '        value: ${{ jobs.rust.outputs.revision }}'] : []),
    read('prepare/inputs'),
    ...(plan ? [indent(read('prepare/plan.job'))] : []),
    ...(rust ? [indent(read('prepare/fixture.job'))] : []),
    '',
  ].join('\n')
}

// Collect only the local workflow dependencies reachable from this entry.
// Paths are generated from the same calls as jobs, including nested calls.
function workflowPaths(jobs) {
  const seen = new Set()
  function visit(content) {
    for (const [, name] of content.matchAll(/^ +uses: \.\/\.github\/workflows\/([\w-]+\.yml)$/gm)) {
      if (seen.has(name)) continue
      seen.add(name)
      const child = outputs.get(join('workflows', name))
      if (!child) throw Error('Missing reusable workflow: ' + name)
      visit(child)
    }
  }
  visit(indent(jobs))
  return [...seen].sort().map(name => '.github/workflows/' + name)
}

function trigger(app, event, jobs) {
  const automatic = read('triggers/' + (event === 'deploy' ? 'release-push' : event))
  const filters = paths(app, workflowPaths(jobs)).map(path => "    - '" + path + "'")
  // Staging reuses the web bundle from the merged PR instead of rebuilding it.
  const reuse = event === 'deploy' && ['admin', 'staff'].includes(app)
  const lines = [reuse ? automatic.replace('[main, staging]', '[main]') : automatic, ...filters]
  if (event === 'deploy') {
    lines.push(read('triggers/deploy'))
    if (canPublish(app))
      lines.push('    release: {type: boolean, default: false, description: Release the current staging or main branch tip}')
  }
  return lines.join('\n')
}

// An unassigned hosted job can report "abandoned" in needs. Only a job
// omitted by the plan may be skipped, and every planned job must succeed.
function prerequisites(app, needs) {
  const row = 'apps.' + app + '.'
  const verify = app === 'common' ? 'common' : row + 'verify'
  const flags = {
    quality: verify, unit: verify, integration: row + 'integration', rust: 'rust', api: 'api',
    android: row + 'build.android', ios: row + 'build.ios',
    web: row + 'build.web', browser: row + 'build.web',
    release_checks: 'common', reserve: 'reserve',
  }
  return needs.filter(name => name !== 'prepare').map(name => {
    if (!Object.hasOwn(flags, name)) throw Error('Missing qualification rule for ' + name)
    const selected = 'fromJSON(needs.prepare.outputs.plan).' + flags[name]
    return 'needs.' + name + ".result == (" + selected + " && 'success' || 'skipped')"
  })
}

function jobs(app, event) {
  const parts = []
  const branch = event === 'push'
  const pr = event === 'pr'
  const deploy = event === 'deploy'
  const publish = canPublish(app) && deploy
  const native = app === 'guardian' || app === 'teacher'
  const prepare = deploy ? '_shared' : '_prepare_' + event
  const add = (name, platform = '') => {
    const needs = parts.flatMap(part => [...part.matchAll(/^([a-zA-Z_][a-zA-Z0-9_-]*):$/gm)].map(m => m[1]))
    parts.push(read(name + '.job')
      .replaceAll('__app__', app)
      .replaceAll('__prepare__', prepare)
      .replaceAll('__web_workflow__', deploy ? '_build_web' : '_pr_web')
      .replaceAll('__release__', publish ? '${{ inputs.release || false }}' : 'false')
      .replaceAll('__integration_needs__', pr ? 'prepare, rust' : 'prepare')
      .replaceAll('__fixture_check__', pr ? ' && needs.rust.outputs.revision == fromJSON(needs.prepare.outputs.ctx).backend' : '')
      .replaceAll('__verify__', branch || app === 'common' ? "needs.prepare.outputs.plan != ''" :
        "needs.prepare.outputs.plan != '' && fromJSON(needs.prepare.outputs.plan).apps." + app + ".verify")
      .replaceAll('__store_build__', native && publish ? '${{ needs.reserve.outputs.store_build }}' : "''")
      .replaceAll('__platform__', platform)
      .replaceAll('__PLATFORM__', platform.toUpperCase())
      .replace(/^( +)(.*)__prerequisites__/gm, (_, spacing, prefix) =>
        spacing + prefix + prerequisites(app, needs).join(' &&\n' + spacing))
      .replaceAll('__needs__', needs.join(', ')))
  }

  add(deploy ? 'prepare/deploy' : 'prepare/automatic')
  if (pr && app !== 'staff' && app !== 'entry') add('prepare/pr-fixture')
  if (app === 'staff' && !deploy) {
    add('web/staff-push')
    if (pr) add('web/staff-browser')
  } else if (app === 'common') {
    add(deploy ? 'checks/common' : 'checks/verify')
    if (pr) add('checks/api')
    add(pr ? 'evidence/common-pr' : 'evidence/common')
  } else {
    if (app !== 'entry') add('checks/verify')
    if (!branch || app === 'entry') {
      if (native || app === 'admin') add('checks/integration')
      if (publish && app !== 'entry') add('checks/release')
      if (native) {
        if (publish) add('native/reserve')
        for (const platform of ['android', 'ios'])
          add(publish ? 'native/build' : 'native/unsigned', platform)
      }
      add('web/build')
      if (deploy) add('web/browser')
    }
    if (pr && native) {
      add('evidence/native-pr')
    } else {
      add('evidence/qualify')
      if (publish && native) add('publish/stores')
      if (publish) add('publish/web')
      add('evidence/report')
    }
  }
  return parts.join('\n')
}

const check = process.argv[2] === '--check'
if (process.argv.length !== (check ? 3 : 2)) throw Error('Usage: node .github/ci/entries.mjs [--check]')
const github = fileURLToPath(new URL('../', import.meta.url))
const sources = join(github, 'ci')
const outputs = new Map()
function emit(path, content) {
  if (outputs.has(path)) throw Error('Duplicate CI output: ' + path)
  outputs.set(path, content)
}

// Automatic checks keep gate, client and plan in one checkout. Deploy
// keeps its separate jobs and applies conditions at the job boundary.
function preparationSteps(content, automatic) {
  return content.replace(/^      # include (client|plan) steps$/gm, (_, section) => {
    const ctx = automatic ? 'steps.gate.outputs.ctx' : 'inputs.ctx'
    let steps = read('prepare/' + section + '.steps').replaceAll('__ctx__', ctx)
    if (automatic) {
      const selected = '!fromJSON(' + ctx + ').docs'
      const guard = selected + (section === 'plan' ? " && inputs.app != 'staff'" : '')
      if (/^(?:- |  )if:/m.test(steps)) throw Error('Unexpected conditional in ' + section + ' steps')
      steps = steps.replace(/^- /gm, () => '- if: ${{ ' + guard + ' }}\n  ')
    }
    return steps.replace(/^/gm, '      ')
  })
}

function automaticPreparation(pr) {
  const guard = pr ? [
    'test "$GITHUB_EVENT_NAME" = pull_request',
    'case "$GITHUB_BASE_REF" in main|staging) ;; *) exit 1 ;; esac',
    'if [ "$GITHUB_BASE_REF" = staging ]; then',
    '  test "$GITHUB_HEAD_REF" = dev',
    '  test "$HEAD_REPOSITORY" = "$GITHUB_REPOSITORY"',
    'fi',
  ] : [
    'test "$GITHUB_EVENT_NAME" = push',
    'test "$GITHUB_REF_TYPE" = branch',
    'case "$GITHUB_REF" in refs/heads/main|refs/heads/staging) exit 1 ;; esac',
  ]
  const template = read('prepare/automatic')
    .replace('__name__', pr ? 'Pull request' : 'Branch')
    .replace('__mode__', pr ? 'pr' : 'branch')
    .replace('__target__', pr ? "${{ github.base_ref == 'main' && 'production' || 'staging' }}" : 'staging')
    .replace('__base__', pr ? '${{ github.event.pull_request.base.sha }}' : '${{ github.event.before }}')
    .replace('__guard__', guard.join('\n          '))
  const checker = pr ? read('prepare/native-checker.steps') + '\n' : ''
  return preparationSteps(template, true) + '\n' + checker
}

// Share the unsigned compiler commands without adding signing inputs or
// environments to PRs. Keep the hashed Deploy workflows byte-identical.
function nativeSteps(content, pr) {
  const seed = pr ? "env.SEED_NATIVE_CACHE == 'true'" : 'inputs.release_mode'
  const readOnly = pr ? "env.SEED_NATIVE_CACHE != 'true'" : '!inputs.release_mode'
  return content
    .replace('      # include ios environment', () => read('native/ios.env'))
    .replace(/^      # include (android|ios) validation steps$/gm, (_, platform) => {
      const steps = read('native/' + platform + '.steps')
      return pr ? steps.replace("        if: ${{ !inputs.release_mode }}\n", '') : steps
    })
    .replace('      # include ios cache saves', () => read('native/ios-cache.steps'))
    .replaceAll('__seed_native__', seed)
    .replaceAll('__cache_read_only__', readOnly)
}

// PRs check the staged bundle in place. Deploy verifies the transferred copy.
function webSteps(content) {
  return content.replace(/^      # include web (build|browser) steps$/gm,
    (_, phase) => read('web/' + phase + '.steps'))
}

function nativePR(platform) {
  const ios = platform === 'ios'
  // Keep concurrent Teacher and Guardian PR builds on separate hosted pools.
  const runner = ios
    ? "${{ inputs.app == 'teacher' && 'macos-15-intel' || 'macos-15' }}"
    : 'ubuntu-24.04'
  const template = read('native/pr')
    .replaceAll('__platform__', platform)
    .replaceAll('__label__', ios ? 'iOS' : 'Android')
    .replace('__runner__', runner)
    .replace(/^      # include ios (environment|cache saves)\n/gm, line => ios ? line : '')
  return nativeSteps(template, true) + '\n'
}

for (const path of readdirSync(sources, {recursive:true})) {
  const match = /^(.+)\.(workflow|action)\.yml$/.exec(basename(path))
  if (!match) continue
  const [, name, kind] = match
  const output = kind === 'workflow'
    ? join('workflows', '_' + name + '.yml')
    : join('actions', ...name.split('.'), 'action.yml')
  const content = readFileSync(join(sources, path), 'utf8')
  emit(output, webSteps(nativeSteps(preparationSteps(content, false), false)))
}

emit(join('workflows', '_prepare_push.yml'), automaticPreparation(false))
emit(join('workflows', '_prepare_pr.yml'), automaticPreparation(true))
for (const platform of ['ios', 'android'])
  emit(join('workflows', '_pr_' + platform + '.yml'), nativePR(platform))
emit(join('workflows', '_shared.yml'), preparation('Shared preparation', {plan:true, rust:true}))
for (const name of ['cache-warm','staging-source','staging-web'])
  emit(join('workflows', name + '.yml'), read('triggers/' + name) + '\n')

for (const app of apps) {
  for (const [event, label] of Object.entries(triggers)) {
    const graph = jobs(app, event)
    emit(join('workflows', app + '-' + event + '.yml'), [
      '# Generated from .github/ci. Run node .github/ci/entries.mjs to update.',
      'name: ' + app[0].toUpperCase() + app.slice(1) + ' / ' + label,
      'on:', indent(trigger(app, event, graph)), read('triggers/defaults'), 'jobs:', indent(graph), '',
    ].join('\n'))
  }
}

for (const [path, content] of outputs) {
  const file = join(github, path)
  if (existsSync(file) && readFileSync(file, 'utf8') === content) continue
  if (check) {
    console.error('Stale ' + path + '. Run node .github/ci/entries.mjs')
    process.exitCode = 1
  } else {
    mkdirSync(dirname(file), {recursive:true})
    writeFileSync(file, content)
  }
}

// Detect renamed or retired files, especially duplicate dispatch entries.
// Never remove files on the developer's behalf.
for (const folder of ['workflows', 'actions']) {
  const dir = join(github, folder)
  if (!existsSync(dir)) continue
  for (const name of readdirSync(dir, {recursive:true})) {
    const path = join(folder, name)
    if (!/\.ya?ml$/.test(name) || outputs.has(path)) continue
    console.error('No CI source for ' + path + '. Review the obsolete output.')
    process.exitCode = 1
  }
}

// Render the two directory layouts expected by GitHub from the grouped CI sources.
import { existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs'
import { basename, dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { paths } from './triggers/paths.mjs'

const read = name => readFileSync(new URL(name + '.yml', import.meta.url), 'utf8').trimEnd()
const indent = text => text.replace(/^/gm, '  ')
const triggers = {push: 'Push', pr: 'PR', deploy: 'Deploy'}
const apps = ['common', 'staff', 'guardian', 'teacher', 'admin']
const canPublish = app => ['guardian', 'teacher', 'admin'].includes(app)

function trigger(app, event) {
  const header = read('triggers/' + event)
  if (event !== 'deploy')
    return [header, ...paths(app).map(path => "    - '" + path + "'")].join('\n')
  if (!canPublish(app)) return header
  return header + '\n    release: {type: boolean, default: false, description: Release the current staging or main branch tip}'
}

function jobs(app, event) {
  const parts = []
  const releaseCapable = canPublish(app) && event !== 'pr'
  const native = app === 'guardian' || app === 'teacher'
  const add = (name, platform = '') => {
    // Fragments declare job IDs at column zero. Qualification and the final
    // report depend on every preceding job, including jobs skipped by the plan.
    const needs = parts.flatMap(part => [...part.matchAll(/^([a-zA-Z_][a-zA-Z0-9_-]*):$/gm)].map(m => m[1]))
    parts.push(read(name + '.job')
      .replaceAll('__app__', app)
      .replaceAll('__release__', releaseCapable ? '${{ inputs.release }}' : 'false')
      .replaceAll('__store_build__', native && releaseCapable ? '${{ needs.reserve.outputs.store_build }}' : "''")
      .replaceAll('__platform__', platform)
      .replaceAll('__PLATFORM__', platform.toUpperCase())
      .replaceAll('__needs__', needs.join(', ')))
  }
  add(event === 'deploy' ? 'prepare/deploy' : 'prepare/automatic')
  if (!canPublish(app)) {
    add(app === 'staff' ? 'web/staff' : 'checks/common')
  } else {
    add('checks/app')
    if (releaseCapable) add('checks/release')
    if (native) {
      if (releaseCapable) add('native/reserve')
      for (const platform of ['android', 'ios'])
        add(releaseCapable ? 'native/build' : 'native/unsigned', platform)
    } else {
      add('web/admin-build')
    }
    add('evidence/qualify')
    if (releaseCapable) add(native ? 'publish/stores' : 'publish/admin')
    add('evidence/report')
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

// Keep reusable workflows and composite actions byte-identical. In particular,
// the release planner hashes the SDK action and the platform build workflows.
for (const path of readdirSync(sources, {recursive:true})) {
  const match = /^(.+)\.(workflow|action)\.yml$/.exec(basename(path))
  if (!match) continue
  const [, name, kind] = match
  const output = kind === 'workflow'
    ? join('workflows', '_' + name + '.yml')
    : join('actions', ...name.split('.'), 'action.yml')
  emit(output, readFileSync(join(sources, path), 'utf8'))
}

for (const app of apps) {
  for (const [event, label] of Object.entries(triggers)) {
    emit(join('workflows', app + '-' + event + '.yml'), [
      '# Generated from .github/ci. Run node .github/ci/entries.mjs to update.',
      'name: ' + app[0].toUpperCase() + app.slice(1) + ' / ' + label,
      'on:', indent(trigger(app, event)), read('triggers/defaults'), 'jobs:', indent(jobs(app, event)), '',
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

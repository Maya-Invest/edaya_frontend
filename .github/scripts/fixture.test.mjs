import test from 'node:test'
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { fetchFixture, verifyFixture } from './fixture.mjs'

const sha = 'a'.repeat(40)
const repository = {full_name:'Maya-Invest/edaya_backend_rust'}
const run = {id:42, run_attempt:2, path:'.github/workflows/branch_check.yml', head_sha:sha,
  conclusion:'success', event:'push', repository, head_repository:repository}
const artifact = {id:10, expired:false, name:'mobile-fixture-v1-linux-x64-' + sha + '-2'}

function archive(t, {revision = sha, symlink = false, executable = true, missingEntry = false} = {}) {
  const cwd = mkdtempSync(join(tmpdir(), 'fixture-test-'))
  t.after(() => rmSync(cwd, {recursive:true, force:true}))
  const dir = name => join(cwd, name)
  for (const folder of ['target/debug','.local/worker/worker','out']) mkdirSync(dir(folder), {recursive:true})
  writeFileSync(dir('fixture-revision'), revision + '\n')
  writeFileSync(dir('target/debug/xtask'), 'fixture tool', {mode:executable ? 0o755 : 0o644})
  if (!missingEntry) writeFileSync(dir('.local/worker/index.js'), 'entry')
  writeFileSync(dir('.local/worker/index_bg.wasm'), 'wasm')
  writeFileSync(dir('.local/worker/worker/shim.mjs'), 'shim')
  if (symlink) symlinkSync('../../fixture-revision', dir('.local/worker/link'))
  execFileSync('tar', ['-czf','fixture.tar.gz','fixture-revision','target/debug/xtask','.local/worker'],
    {cwd,env:{...process.env,COPYFILE_DISABLE:'1'}})
  execFileSync('zip', ['-q','artifact.zip','fixture.tar.gz'], {cwd})
  return {out:dir('out'), zip:readFileSync(dir('artifact.zip'))}
}

function github({zip = Buffer.alloc(0), workflow = run, item = artifact} = {}) {
  const digest = 'sha256:' + createHash('sha256').update(zip).digest('hex')
  return path => {
    if (path === 'runs?event=push&status=success&head_sha=' + sha)
      return JSON.stringify({workflow_runs:[workflow]})
    if (path === 'runs/42/artifacts?per_page=100') return JSON.stringify({artifacts:[{digest,...item}]})
    assert.equal(path, 'artifacts/10/zip')
    return zip
  }
}

test('a verified push artifact is reusable by independent consumers of the exact revision', t => {
  const {out,zip} = archive(t)
  for (const path of ['.github/workflows/branch_check.yml','.github/workflows/deploy.yml']) {
    assert.equal(fetchFixture(sha,out,github({zip,workflow:{...run,path}})),true)
    verifyFixture(join(out,'fixture.tar.gz'),sha)
  }
})

test('other sources, attempts and expired artifacts fall back without downloading', () => {
  for (const change of [{event:'pull_request'},{event:'workflow_dispatch'},{head_sha:'b'.repeat(40)},
    {run_attempt:3},{path:'.github/workflows/other.yml'},{conclusion:'failure'},
    {head_repository:{full_name:'other/repo'}},{repository:{full_name:'other/repo'}}])
    assert.equal(fetchFixture(sha,'',github({workflow:{...run,...change}})),false)
  for (const change of [{name:'build-42-2'},{expired:true}])
    assert.equal(fetchFixture(sha,'',github({item:{...artifact,...change}})),false)
  assert.throws(() => fetchFixture('not-a-sha','',github()), /Invalid fixture revision/)
})

test('corrupt, incomplete or unsafe fixtures cannot become a cache hit', t => {
  for (const options of [{},{revision:'b'.repeat(40)},{symlink:true},{executable:false},{missingEntry:true}]) {
    const {out,zip} = archive(t,options)
    const item = Object.keys(options).length ? artifact : {...artifact,digest:'sha256:bad'}
    assert.throws(() => fetchFixture(sha,out,github({zip,item})), /digest mismatch|Invalid fixture/)
    assert.equal(existsSync(join(out,'fixture.tar.gz')),false)
  }
})

test('a corrupt cache requests a rebuild and a corrupt fresh build fails the job', t => {
  const {out} = archive(t)
  const output = join(out, 'outputs')
  const summary = join(out, 'summary')
  const cli = fileURLToPath(new URL('./fixture.mjs', import.meta.url))
  const invoke = mode => execFileSync(process.execPath, [cli,mode], {
    stdio:'pipe', env:{...process.env, RUNNER_TEMP:out, CI_BACKEND_SHA:sha,
      GITHUB_OUTPUT:output, GITHUB_STEP_SUMMARY:summary},
  })
  writeFileSync(join(out,'fixture.tar.gz'), 'truncated')
  invoke('cached')
  assert.match(readFileSync(summary,'utf8'), /compiled cache miss/)
  assert.throws(() => invoke('verify'))
  assert.equal(existsSync(output),false)
})

// The mobile checkout token may have Contents:read only. An unavailable or
// unverified artifact must fall back to building the pinned backend checkout.
import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { appendFileSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { pathToFileURL } from 'node:url'

const repo = 'Maya-Invest/edaya_backend_rust'
const limits = {timeout: 60000, maxBuffer: 96 * 1024 * 1024, stdio: ['ignore','pipe','pipe']}
const api = path => execFileSync('gh', ['api', 'repos/' + repo + '/actions/' + path], limits)

export function verifyFixture(file, sha) {
  if (!/^[a-f0-9]{40}$/.test(sha)) throw Error('Invalid fixture revision')
  const tar = (...args) => execFileSync('tar', args, {...limits, encoding:'utf8'})
  const paths = tar('-tzf', file).trimEnd().split('\n')
  const allowed = path => path === 'fixture-revision' || path === 'target/debug/xtask' ||
    (/^\.local\/worker\/[\w./-]*$/.test(path) && !path.split('/').includes('..'))
  const required = ['fixture-revision', 'target/debug/xtask', '.local/worker/index.js',
    '.local/worker/index_bg.wasm', '.local/worker/worker/shim.mjs']
  const entries = tar('-tvzf', file).trimEnd().split('\n')
  if (!paths.every(allowed) || new Set(paths).size !== paths.length ||
      !required.every(path => paths.includes(path)) ||
      entries.some(line => !/^[-d]/.test(line)) ||
      !/^-..x/.test(entries[paths.indexOf('target/debug/xtask')]) ||
      tar('-xOzf', file, 'fixture-revision').trim() !== sha)
    throw Error('Invalid fixture contents or revision')
}

export function fetchFixture(sha, directory, request = api) {
  if (!/^[a-f0-9]{40}$/.test(sha)) throw Error('Invalid fixture revision')
  const {workflow_runs} = JSON.parse(request('runs?event=push&status=success&head_sha=' + sha))
  const run = workflow_runs.find(row =>
    row.event === 'push' && row.conclusion === 'success' && row.head_sha === sha &&
    row.repository?.full_name === repo && row.head_repository?.full_name === repo &&
    Number.isSafeInteger(row.id) && Number.isSafeInteger(row.run_attempt) &&
    ['.github/workflows/branch_check.yml', '.github/workflows/deploy.yml'].includes(row.path))
  if (!run) return false
  const name = 'mobile-fixture-v1-linux-x64-' + sha + '-' + run.run_attempt
  const {artifacts} = JSON.parse(request('runs/' + run.id + '/artifacts?per_page=100'))
  const artifact = artifacts.find(item => item.name === name && !item.expired && Number.isSafeInteger(item.id))
  if (!artifact) return false
  const archive = request('artifacts/' + artifact.id + '/zip')
  if (artifact.digest !== 'sha256:' + createHash('sha256').update(archive).digest('hex'))
    throw Error('Backend artifact digest mismatch')
  const temp = mkdtempSync(join(directory, 'download-'))
  try {
    const zip = join(temp, 'artifact.zip')
    writeFileSync(zip, archive)
    const bytes = execFileSync('unzip', ['-p', zip, 'fixture.tar.gz'], limits)
    const file = join(temp, 'fixture.tar.gz')
    writeFileSync(file, bytes)
    verifyFixture(file, sha)
    writeFileSync(join(directory, 'fixture.tar.gz'), bytes)
    return true
  } finally {
    rmSync(temp, {recursive:true, force:true})
  }
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const {CI_BACKEND_SHA: sha, RUNNER_TEMP: dir, GITHUB_OUTPUT: output, GITHUB_STEP_SUMMARY: summary} = process.env
  const mode = process.argv[2]
  const labels = {fetch:'backend artifact', cached:'compiled cache', verify:'local build'}
  if (!Object.hasOwn(labels, mode)) throw Error('Expected fetch, cached or verify')
  let hit = false
  try {
    if (mode === 'fetch') hit = fetchFixture(sha, dir)
    else {
      verifyFixture(join(dir, 'fixture.tar.gz'), sha)
      hit = true
    }
  } catch (error) {
    if (mode === 'verify') throw error
    console.warn('::warning::Could not verify ' + labels[mode] + '. Trying the fallback.')
  }
  if (hit) appendFileSync(output, 'revision=' + sha + '\n')
  appendFileSync(summary, 'Rust fixture ' + sha + ' — ' + labels[mode] + (hit ? ' verified' : ' miss') + '\n')
}

import { execFileSync } from 'node:child_process'
import { appendFileSync } from 'node:fs'
import { pathToFileURL } from 'node:url'

const apps = ['admin', 'guardian', 'teacher']
const git = (...args) => execFileSync('git', args, { encoding: 'utf8' }).trim()

export function affected(paths) {
  if (!paths?.length) return apps
  const selected = new Set()
  for (const file of paths) {
    if (/^(docs\/|[^/]+\.md$|apps\/[^/]+\/[^/]+\.md$)/.test(file)) continue
    const app = /^apps\/(admin|guardian|teacher)\//.exec(file)?.[1]
    if (!app) return apps
    selected.add(app)
  }
  return [...selected].sort()
}

export function validateTarget(mode, target, ref, sha, source, event) {
  if (!['branch', 'pr', 'release'].includes(mode) || !['production', 'staging'].includes(target))
    throw Error('Unknown execution mode or target')
  if (mode === 'release' && (!['push', 'workflow_dispatch'].includes(event) ||
      ref !== 'refs/heads/' + (target === 'production' ? 'main' : 'staging') || source !== sha))
    throw Error('Release source or destination mismatch')
}

const rustRepo = 'Maya-Invest/edaya_backend_rust'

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
  let paths
  if (mode !== 'pr' && /^[a-f0-9]{40}$/.test(env.BASE_SHA)) {
    try {
      paths = git('diff', '--name-only', '--no-renames', '-z', env.BASE_SHA, source, '--').split('\0').filter(Boolean)
    } catch { /* Missing history must expand coverage. */ }
  }
  const selected = affected(paths)
  const docs = mode === 'branch' && !selected.length
  const match = mode !== 'release' && env.GITHUB_EVENT_NAME !== 'workflow_dispatch'
  const ref = match ? (env.GITHUB_HEAD_REF || env.GITHUB_REF_NAME) :
    (env.BACKEND_REF || (target === 'production' ? 'main' : 'staging'))
  const backend = docs ? '' : await rustRevision(ref, match, env.BACKEND_CHECKOUT_TOKEN)
  const ctx = { mode, target, source, backend, selected, docs, run: env.GITHUB_RUN_ID, attempt: env.GITHUB_RUN_ATTEMPT }
  appendFileSync(env.GITHUB_OUTPUT, 'ctx=' + JSON.stringify(ctx) + '\n')
  appendFileSync(env.GITHUB_STEP_SUMMARY, 'Mode `' + mode + '` • target `' + target + '` • affected ' +
    (selected.join(', ') || 'documentation only') + '\n\nMobile `' + source + '`, Rust `' + backend + '`\n')
}
if (import.meta.url === pathToFileURL(process.argv[1]).href) await gate(process.env)

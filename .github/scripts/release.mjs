import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { pathToFileURL } from 'node:url'

export const pin = JSON.parse(readFileSync(new URL('release-backend.json', import.meta.url)))
if (pin.repository !== 'Maya-Invest/edaya_backend' || !/^[a-f0-9]{40}$/.test(pin.commit) ||
    !/^[a-f0-9]{64}$/.test(pin.schemaFingerprint)) throw Error('Invalid Rust release pin')

export function assertRust(rust, expected, release) {
  if (rust.repository.replace(/\.git$/, '') !== 'https://github.com/' + pin.repository ||
      rust.commit !== expected ||
      (release && (expected !== pin.commit || rust.schemaFingerprint !== pin.schemaFingerprint)))
    throw Error('Rust checkout differs from the reviewed source')
}

export function assertApproval(context, env) {
  const {app, source, target, backend} = context
  if (env.GITHUB_REPOSITORY !== 'Maya-Invest/edaya_frontend' ||
      (env.GITHUB_EVENT_NAME !== 'workflow_dispatch' &&
        !(env.GITHUB_EVENT_NAME === 'push' && target === 'staging')) || env.GITHUB_RUN_ATTEMPT !== '1' ||
      context.run !== env.GITHUB_RUN_ID || context.attempt !== env.GITHUB_RUN_ATTEMPT ||
      context.mode !== 'release' || !['staging', 'production'].includes(target) ||
      env.GITHUB_REF !== 'refs/heads/' + (target === 'production' ? 'main' : 'staging') ||
      !['guardian', 'teacher', 'staff', 'admin', 'entry'].includes(app) ||
      !/^[a-f0-9]{40}$/.test(source) || source !== env.GITHUB_SHA || backend !== pin.commit ||
      // The reviewed pull request is the approval for staging.
      (target === 'production' && env.EDAYA_FLUTTER_APPROVAL !== [target, app, source, backend].join(':')))
    throw Error('Missing approval for this app, target, revision pair or attempt')
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const env = process.env
  if (process.argv[2] === 'checkout') {
    const root = process.argv[3] || '.ci/rust'
    const git = (...args) => execFileSync('git', args, {cwd:root, encoding:'utf8'}).trim()
    assertRust({
      repository: git('remote', 'get-url', 'origin'),
      commit: git('rev-parse', 'HEAD'),
      schemaFingerprint: createHash('sha256').update(readFileSync(join(root, 'contracts/openapi.json'))).digest('hex'),
    }, env.CI_BACKEND_SHA, env.RELEASE_MODE === 'true')
  } else if (process.argv[2] === 'approve') {
    assertApproval(JSON.parse(env.CI_PLAN).context, env)
  } else throw Error('Expected checkout or approve')
}

import { test } from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { assertApproval, assertRust } from './release.mjs'

const pin = JSON.parse(readFileSync(new URL('release-backend.json', import.meta.url)))
const rust = { ...pin, repository: 'https://github.com/Maya-Invest/edaya_backend.git' }

test('release generation rejects an obsolete repository, moving SHA or changed schema', () => {
  assertRust(rust, pin.commit, true)
  for (const [key, value] of Object.entries({repository:'https://example.invalid/legacy', commit:'0'.repeat(40), schemaFingerprint:'0'.repeat(64)}))
    assert.throws(() => assertRust({...rust, [key]:value}, pin.commit, true))
  const commit = 'b'.repeat(40)
  assert.throws(() => assertRust({...rust, commit}, commit, true))
  assertRust({...rust, commit}, commit, false)
})

test('only a staging merge or a fresh approved dispatch can reserve a build, upload or submit', () => {
  const source = 'a'.repeat(40)
  for (const target of ['staging', 'production']) {
    for (const app of ['guardian', 'teacher', 'staff', 'admin', 'entry']) {
      const context = {mode:'release', source, backend:pin.commit, app, target, run:'123', attempt:'1'}
      const env = {
        GITHUB_EVENT_NAME:'workflow_dispatch', GITHUB_RUN_ATTEMPT:'1', GITHUB_RUN_ID:'123',
        GITHUB_SHA:source, GITHUB_REPOSITORY:'Maya-Invest/edaya_frontend',
        GITHUB_REF:'refs/heads/' + (target === 'production' ? 'main' : 'staging'),
        EDAYA_FLUTTER_APPROVAL:[target, app, source, pin.commit].join(':'),
      }
      assertApproval(context, env)
      // The reviewed pull request approves staging. Production needs its own.
      const staging = target === 'staging'
      const accept = staging ? assert.doesNotThrow : assert.throws
      accept(() => assertApproval(context, {...env, GITHUB_EVENT_NAME:'push'}))
      accept(() => assertApproval(context, {...env, EDAYA_FLUTTER_APPROVAL:''}))
      for (const [key, value] of Object.entries({
        GITHUB_EVENT_NAME:'pull_request', GITHUB_REF:'refs/heads/dev', GITHUB_REPOSITORY:'fork',
        GITHUB_RUN_ID:'234', GITHUB_SHA:'b'.repeat(40),
      })) assert.throws(() => assertApproval(context, {...env,[key]:value}))
      assert.throws(() => assertApproval({...context,attempt:'2'}, {...env,GITHUB_RUN_ATTEMPT:'2'}))
      for (const [key, value] of Object.entries({mode:'pr', app:'common', target:'other', backend:'b'.repeat(40)}))
        assert.throws(() => assertApproval({...context,[key]:value},env))
    }
  }
})

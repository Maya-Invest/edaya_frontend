import type { PrimaryStatus } from './account-client'
import type { TestOtpAccess } from './test-otp'
import { expect, test } from 'bun:test'
import { createTestOtpState, TestOtpController } from './test-otp'

const primary = (challenge = 'first'): PrimaryStatus => ({ state: 'primary_required', challenge, lifecycle: 'pending', channel: 'email', delivery: 'sent', expiresAt: 1000, nextResendAt: 100, serverNow: 0, actions: { resend: true, sms: false } })
const captured = { data: { challenge: 'first', otp: '123456', expiresAt: 1000 } }
function fixture(read: TestOtpAccess['read'] = async () => captured) {
  const input = { primary: primary() as PrimaryStatus | null, busy: false, now: 0, code: '', reads: 0 }
  const state = new TestOtpController(createTestOtpState(), {
    available: async () => true,
    read: (challenge) => {
      input.reads++
      return read(challenge)
    },
  }, () => input.primary, () => input.busy, () => input.now, code => input.code = code, (code) => {
    if (input.code === code)
      input.code = ''
  })
  state.synchronize()
  return { state, input }
}

test('test access fills only on explicit action and retains cleanup after verification becomes busy', async () => {
  const { state, input } = fixture()
  expect(input.reads).toBe(0)
  await state.enter()
  expect(input.code).toBe('123456')
  expect(state.entered).toBe(true)
  expect(input.reads).toBe(1)
  input.busy = true
  state.synchronize()
  expect(input.code).toBe('123456')
  input.busy = false
  input.primary = null
  state.synchronize()
  expect(input.code).toBe('')
  expect(state.otp).toBe('')
})

test.each(['replace', 'expire', 'hide', 'complete', 'leave'] as const)('late test code is discarded after %s', async (change) => {
  let finish!: (value: typeof captured) => void
  const { state, input } = fixture(() => new Promise((resolve) => {
    finish = resolve
  }))
  const pending = state.enter()
  if (change === 'replace')
    input.primary = primary('next')
  if (change === 'expire')
    input.now = 1001
  if (change === 'hide')
    state.visible = false
  if (change === 'complete')
    input.primary = null
  if (change === 'leave')
    state.clear(true)
  state.synchronize()
  finish(captured)
  await pending
  expect(input.code).toBe('')
  expect(state.otp).toBe('')
  expect(state.loading).toBe(false)
})

test('cleanup preserves a code the person edited manually', async () => {
  const { state, input } = fixture()
  await state.enter()
  input.code = '654321'
  state.visible = false
  state.synchronize()
  expect(input.code).toBe('654321')
  expect(state.otp).toBe('')
})

test.each([
  { data: null },
  { data: { ...captured.data, challenge: 'different' } },
  { data: { ...captured.data, otp: 'bad-code' } },
  { data: { ...captured.data, expiresAt: 0 } },
])('unavailable or invalid capture does not populate the code', async (response) => {
  const { state, input } = fixture(async () => response)
  await state.enter()
  expect(input.code).toBe('')
  expect(state.failed).toBe(true)
  expect(state.loading).toBe(false)
})

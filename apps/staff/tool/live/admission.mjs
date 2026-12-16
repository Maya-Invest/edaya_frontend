// Reuse the sign-in and provisioning journeys against the disposable routes worker.
import assert from 'node:assert/strict'
import { basename, join } from 'node:path'
const root = process.env.QA_ROSTER
assert.match(basename(root), /^staff-live-admission-[\w-]+$/)
process.env.EDAYA_TEST_OTP_FILE = join(root, 'otp.jsonl')
process.env.STAFF_ADMISSION_REPLAY = '1'
await import('../auth_browser.mjs')
await import('../onboarding_browser.mjs')

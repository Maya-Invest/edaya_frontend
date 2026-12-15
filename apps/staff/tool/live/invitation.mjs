// Run via python3 tool/live/replay.py invitation.
// Only generated accounts, loopback fixture delivery and offline test terms are supported.
import assert from 'node:assert/strict'
import { createHmac, randomUUID } from 'node:crypto'
import { openStaff } from './staff.mjs'
import { schoolBearerFromPage } from '../../../../../edaya_frontend/apps/webapp/tests/integration/support/playwright-identity.ts'

let step = 'fixture'
const stage = (name) => {
  step = name
  console.log('Checking', name)
}
async function run() {
  const { page, browser, api, origin, errors, goto, close } = await openStaff(14984, { email: null })
  try {
    page.setDefaultTimeout(45000)
    const account = 'qa-admission-' + randomUUID() + '@edaya.test'
    const call = async (p, path, data, extra = {}) => {
      const headers = { origin, ...extra }
      const res = await p.request.fetch(api + path, {
        method: data === undefined ? 'GET' : 'POST',
        headers,
        data,
        maxRedirects: 0,
      })
      if (!res.ok()) throw new Error('HTTP ' + res.status())
      return res.json()
    }
    stage('Rust terms parser and fixture policy')
    const policy = await call(page, '/auth/edaya/terms?locale=en')
    const doc = policy.document
    assert.ok(policy.enforced && doc?.title === 'Local test terms' && doc.version.startsWith('live-'))
    const termsAcceptance = { accepted: true, version: doc.version, locale: doc.locale }
    stage('Platform-issued school invitation to a synthetic recipient')
    const operator = await browser.newPage()
    let link
    try {
      const auth = (endpoint, input) => call(operator, '/auth/edaya/' + endpoint, input)
      const email = 'fixture-admin@edaya.test'
      const { challenge } = await auth('otp/start', {
        kind: 'email',
        value: email,
        channel: 'email',
        termsAcceptance,
      })
      const { otp } = await auth('testing/otp', { challenge })
      let state = await auth('otp/verify', { challenge, code: otp })
      if (state.state === 'registration_required') {
        state = await auth('registration/complete', { challenge, proof: state.proof, termsAcceptance })
      }
      assert.equal(state.state, 'complete')
      const bearer = await schoolBearerFromPage(operator, origin, api, api)
      assert.ok(bearer)
      const profile = { 'X-Actor-Kind': 'platform', authorization: 'Bearer ' + bearer }
      await call(operator, '/core/platform/me', undefined, profile)
      const issued = await call(
        operator,
        '/core/platform/creation-invitations/issue',
        { email: account, requestId: randomUUID(), locale: 'en' },
        profile,
      )
      link = await call(operator, '/__fixture/invitation-mail', { email: account })
      assert.ok(issued.id && link?.token)
      const enabled = await call(operator, '/__fixture/require-mfa', {})
      assert.ok(enabled.enabled)
    } finally {
      await operator.close()
    }
    const button = (name) => page.getByRole('button', { name, exact: true }).first()
    const label = (text) => page.getByText(text).or(page.getByLabel(text)).first()
    const submit = button('Create account and accept invitation')
    const acceptPath = api + '/public/invitation-claims/complete'
    let submits = 0
    page.on('request', (r) => {
      if (r.url() === acceptPath && r.method() === 'POST') submits++
    })
    const accept = async () => {
      const [res] = await Promise.all([
        page.waitForResponse((r) => r.url() === acceptPath && r.request().method() === 'POST'),
        submit.click(),
      ])
      assert.ok(res.ok())
      const payload = res.request().postDataJSON()
      assert.deepEqual(payload.termsAcceptance, termsAcceptance)
      return { payload, outcome: await res.json() }
    }
    stage('Anonymous Flutter registration with mandatory terms')
    await goto('/invite/school-creation/link#token=' + encodeURIComponent(link.token))
    await button('Read the Terms of Use').click()
    await label('Local test terms').waitFor()
    await label('Offline test').waitFor()
    await button('Close').click()
    await button('Read the Terms of Use').waitFor()
    await page.waitForTimeout(450)
    const boxes = page.getByRole('checkbox')
    console.log('Visible confirmation controls', await boxes.count())
    assert.equal(await boxes.count(), 2)
    await boxes.nth(0).click()
    await page.waitForTimeout(300)
    assert.equal(submits, 0)
    assert.ok(await submit.isDisabled())
    await boxes.nth(1).click()
    stage('Mandatory authenticator enrollment')
    const first = await accept()
    assert.equal(first.outcome.state, 'enrollment_required')
    assert.ok(!first.payload.authenticatorCode)
    const pending = await page.request.post(api + '/auth/edaya/session', {
      headers: { origin },
      data: {},
      maxRedirects: 0,
    })
    assert.ok(!pending.ok())
    await page.getByRole('textbox').first().click()
    await page.waitForTimeout(350)
    // Generate exactly one code for the fresh, pending QA account. No external authenticator.
    const secret = first.outcome.secret
    assert.match(secret, /^[A-Z2-7]+$/)
    const bits = Array.from(secret, (c) =>
      'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567'.indexOf(c).toString(2).padStart(5, '0'),
    ).join('')
    const key = Buffer.from(bits.match(/.{8}/g).map((b) => parseInt(b, 2)))
    const counter = Buffer.alloc(8)
    counter.writeBigUInt64BE(BigInt(Math.floor(Date.now() / 30000)))
    const mac = createHmac('sha1', key).update(counter).digest()
    const code = String((mac.readUInt32BE(mac.at(-1) & 15) & 0x7fffffff) % 1000000).padStart(6, '0')
    await page.keyboard.insertText(code)
    await page.waitForTimeout(350)
    const second = await accept()
    assert.equal(second.outcome.state, 'accepted')
    assert.ok(second.payload.requestId === first.payload.requestId)
    assert.ok(second.outcome.recoveryCodes?.length > 0)
    stage('Recovery acknowledgment and admitted session')
    await button('Continue').waitFor()
    assert.equal(page.url(), origin + '/invite')
    const session = await call(page, '/auth/edaya/session', {})
    assert.ok(session.session.secondFactorAt)
    await button('Continue').click()
    await page.waitForURL((url) => url.pathname === '/onboarding')
    assert.equal(submits, 2)
    assert.equal(errors.length, 0)
    console.log('R127/J02 passed. Verified enforced terms, enrollment, recovery and onboarding.')
  } finally {
    await close()
  }
}
run().catch((error) => {
  const detail = /^HTTP [0-9]+$/.test(error.message) ? error.message : error.name
  console.error(
    'Admission check failed during',
    step,
    detail,
    error.stack?.match(/invitation\.mjs:\d+/)?.[0] ?? '',
  )
  process.exitCode = 1
})

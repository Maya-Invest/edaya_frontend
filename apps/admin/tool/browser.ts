import assert from 'node:assert/strict'
import { resolve } from 'node:path'
import { mkdirSync, writeFileSync } from 'node:fs'

const root = resolve(import.meta.dir, '../../..')
const staff = resolve(
  process.env.EDAYA_FRONTEND_ROOT ?? resolve(root, '../edaya_frontend'),
  'apps/webapp',
)
const { chromium } = await import(
  resolve(staff, 'node_modules/playwright/index.mjs')
)
const api = process.env.EDAYA_API_URL
const port = Number(process.env.EDAYA_ADMIN_TEST_PORT ?? 14176)
assert([14176, 14174].includes(port), 'Expected a local Admin fixture port')
const base = 'http://127.0.0.1:' + port,
  school = 'http://127.0.0.1:14177'
assert.equal(api, 'http://127.0.0.1:14987')
const expected = (
  await Bun.file(
    resolve(staff, 'tests/integration/webadmin/scenarios.json'),
  ).json()
).map((row) => row.id)
expected.push(
  'settings-conflict-preserves-draft',
  'theme-and-rejected-api-switch',
  'responsive-captures',
)
expected.push(
  'api-preset-storage-and-restore',
  'authenticator-verification',
  'invitation-resend-and-inspection',
  'activity-detail-and-return',
  'registration-without-platform-access',
  'phone-otp-status-and-verification',
)
const output = resolve(root, '.ci-evidence/admin')
mkdirSync(output, { recursive: true })
const captures: string[] = []
const build = resolve(root, 'apps/admin/build/web')
const web = Bun.serve({
  hostname: '127.0.0.1',
  port,
  async fetch(req) {
    const path = resolve(build, '.' + new URL(req.url).pathname)
    const asset = Bun.file(path)
    return new Response(
      path.startsWith(build + '/') && (await asset.exists())
        ? asset
        : Bun.file(resolve(build, 'index.html')),
      { headers: { 'Cache-Control': 'no-store' } },
    )
  },
})
const vite = Bun.spawn(
  [
    'bun',
    'x',
    'vite',
    'dev',
    '--host',
    '127.0.0.1',
    '--port',
    '14177',
    '--strictPort',
  ],
  {
    cwd: staff,
    env: {
      ...process.env,
      API_URL: api,
      PUBLIC_API_URL: api,
      PUBLIC_APP_ENV: 'development',
    },
    stdout: 'ignore',
    stderr: 'ignore',
  },
)
let browser
async function stop() {
  web.stop(true)
  vite.kill()
  await browser?.close()
  await vite.exited
}
for (const signal of ['SIGINT', 'SIGTERM'])
  process.once(signal, async () => {
    await stop()
    process.exit(1)
  })

const passed: string[] = []
function report(ok: boolean) {
  writeFileSync(
    resolve(output, 'results.json'),
    JSON.stringify(
      {
        ok,
        captures,
        timestamp: new Date().toISOString(),
        browser: browser?.version(),
        backend: process.env.EDAYA_RUST_COMMIT,
        schema: process.env.EDAYA_SCHEMA,
        scenarios: expected.map((id) => ({
          id,
          status: passed.includes(id) ? 'passed' : 'incomplete',
        })),
      },
      null,
      2,
    ) + '\n',
  )
}
report(false)
const record = (id: string) => {
  assert(expected.includes(id) && !passed.includes(id))
  passed.push(id)
  report(false)
  console.log('PASS', id)
}
const wait = (n: number) => new Promise((resolve) => setTimeout(resolve, n))
const violations: string[] = []
async function open(width = 1440) {
  const context = await browser.newContext({ viewport: { width, height: 960 } })
  await context.route('**/*', (route) => {
    const url = new URL(route.request().url())
    if (
      !['http:', 'https:'].includes(url.protocol) ||
      [base, api].includes(url.origin)
    )
      return route.continue()
    return route.abort()
  })
  const p = await context.newPage()
  p.setDefaultTimeout(20000)
  await p.addInitScript(() => {
    if (!localStorage.getItem('edaya-admin-locale'))
      localStorage.setItem('edaya-admin-locale', 'en')
  })
  context.on('request', (req) => {
    const path = new URL(req.url()).pathname
    if (req.method() === 'OPTIONS' || !path.startsWith('/core/')) return
    const h = req.headers()
    if (
      !h.authorization ||
      h['x-actor-kind'] !== 'platform' ||
      h['x-school-id'] ||
      h['x-actor-id'] ||
      h['x-academic-year-id'] ||
      path.endsWith('profiles')
    )
      violations.push(path)
  })
  p.on('pageerror', (e) => {
    console.error('Page error', e.name)
    violations.push('page error')
  })
  p.on('response', (r) => {
    if (r.status() >= 500) violations.push('unexpected server failure')
  })
  return p
}
const loc = (p, name) =>
  p
    .getByText(name, { exact: true })
    .or(p.getByLabel(name, { exact: true }))
    .first()
async function visible(p, name) {
  await loc(p, name).waitFor()
}
async function click(p, name) {
  await loc(p, name).click()
  await wait(190)
}
async function fill(p, name, text) {
  const field = p.getByRole('textbox', { name, exact: true }).last()
  await field.click()
  await wait(170)
  await p.keyboard.press('ControlOrMeta+a')
  await p.keyboard.insertText(text)
  await wait(160)
}
async function login(p, email, route = '/') {
  await p.goto(base + route)
  await visible(p, 'Platform sign in')
  await wait(450)

  await fill(p, 'Email address', email)
  const [{ challenge }] = await Promise.all([
    postJson(p, '/otp/start'),
    click(p, 'Continue'),
  ])
  const code = await (
    await p.request.post(api + '/auth/edaya/testing/otp', {
      data: { challenge },
    })
  ).json()
  assert(code.otp)
  await fill(p, 'Verification code', code.otp)
  await click(p, 'Continue')
  await wait(250)
  if (email === 'registration@edaya.test') await visible(p, 'Create account')
  if (await loc(p, 'Create account').isVisible()) {
    const response = p.waitForResponse(
      (r) =>
        r.request().method() === 'POST' &&
        r.url().endsWith('/registration/complete'),
    )
    await click(p, 'Create account')
    assert((await response).ok())
  }
}

const button = (p, name, i = 0) =>
  p.getByRole('button', { name, exact: true })
    .or(p.getByRole('link', { name, exact: true }))
    .nth(i)
async function press(p, name, i = 0) {
  await button(p, name, i).click()
  await wait(220)
}
// Read the body as soon as it arrives. Chromium can discard it while
// the test waits for a button animation or the next Flutter route.
async function postJson(p, path, timeout = 20000) {
  const response = await p.waitForResponse(
    (r) => r.request().method() === 'POST' && r.url().endsWith(path),
    { timeout },
  )
  assert.equal(response.status(), 200, path)
  return response.json()
}
async function submitJson(p, path, btn = 'Confirm') {
  const [result] = await Promise.all([postJson(p, path), press(p, btn)])
  await wait(200)
  return result
}
async function submit(
  p,
  path,
  btn = 'Confirm',
  status = 200,
) {
  const [response] = await Promise.all([
    p.waitForResponse(
      (r) => r.url().endsWith(path) && r.request().method() === 'POST',
    ),
    press(p, btn),
  ])
  assert.equal(response.status(), status, path)
  await wait(200)
}
async function seed(email) {
  const ctx = await browser.newContext()
  const post = async (path, data) => {
    const r = await ctx.request.post(api + '/auth/edaya/' + path, {
      headers: { origin: base },
      data,
    })
    assert(r.ok(), path)
    return r.json()
  }
  const { challenge } = await post('otp/start', { kind: 'email', value: email })
  const { otp } = await post('testing/otp', { challenge })
  const outcome = await post('otp/verify', { challenge, code: otp })
  if (outcome.state === 'registration_required')
    await post('registration/complete', {
      challenge: outcome.challenge,
      proof: outcome.proof,
    })
  await ctx.close()
}
async function operators(p) {
  await p.goto(base + '/users')
  await p.reload()
  await visible(p, 'Add operator')
  await press(p, 'View')
  await p.waitForURL(/operator=/)
  await p.reload()
  await press(p, 'Close')
  await p.waitForURL(/\/users$/)
  record('bootstrap-login-directory-deep-link-refresh')
  await press(p, 'Add operator')
  await fill(p, 'Verified account email', 'reader@edaya.test')
  await p.mouse.move(735, 530)
  await p.mouse.wheel(0, 1000)
  await wait(500)
  await p
    .getByRole('checkbox', { name: 'Inspect notification deliveries' })
    .click()
  await submit(p, '/platform-users', 'Save access')
  await visible(p, 'reader@edaya.test')
  record('operator-create-through-admin')
}
async function settings(p) {
  await press(p, 'Settings')
  await press(p, 'Edit')
  await fill(p, 'Reason for the change', 'Test revision')
  await submit(p, '/settings/update', 'Save changes')
  await visible(p, 'Settings saved.')
  await p.goto(
    base +
      '/settings?tab=schools&modal=edit-settings&modalTarget=notifications',
  )
  const whatsapp = p.getByRole('checkbox', { name: 'WhatsApp' })
  await whatsapp.waitFor()
  if (await whatsapp.isChecked()) await whatsapp.click()
  await fill(p, 'Reason for the change', 'Channel policy')
  const snapshot = await submitJson(p, '/settings/update', 'Save changes')
  assert.equal(snapshot.notifyWhatsapp, false)
  record('system-settings-revision-and-spark-block')
}
async function directory(p) {
  await press(p, 'Schools & Organizations')
  await press(p, 'Add organization')
  await fill(p, 'Name', 'Test organization')
  await fill(p, 'Email', 'contact@edaya.test')
  await submit(p, '/organizations/save', 'Save')
  await press(p, 'Manage access')
  await p.getByRole('checkbox', { name: 'School access active' }).click()
  await p.getByRole('button', { name: /Organization No organization/ }).click()
  await click(p, 'Test organization')
  await fill(p, 'Reason', 'Suspend for test')
  await submit(p, '/schools/update')
  await visible(p, 'Suspended')
  await press(p, 'Manage access')
  await p.getByRole('checkbox', { name: 'School access active' }).click()
  await fill(p, 'Reason', 'Restore for test')
  await submit(p, '/schools/update')
  await visible(p, 'Active')
  await click(p, 'Test organization')
  await p.waitForURL(/organization=/)
  await click(p, 'Unassigned')
  await visible(p, 'No matching records.')
  await p.goBack()
  await visible(p, 'Manage access')
  record('organization-membership-school-suspension-reactivation')
  await invite(p, 'customer@edaya.test')
  await press(p, 'View')
  await button(p, 'Close').waitFor()
  await p.keyboard.press('Escape')
  await button(p, 'Close').waitFor({ state: 'hidden' })
  await press(p, 'Resend')
  await submit(p, '/creation-invitations/act')
  await p.reload()
  await visible(p, 'customer@edaya.test')
  record('invitation-resend-and-inspection')
  await press(p, 'Revoke')
  await submit(p, '/creation-invitations/act')
  await visible(p, 'Revoked')
  record('email-only-creation-invitation-and-revocation')
}
async function invite(p, email) {
  await press(p, 'Invite by email')
  await fill(p, 'Recipient email', email)
  await submit(p, '/creation-invitations/issue', 'Send email')
  await visible(p, email)
}
let p
try {
  browser = await chromium.launch({ headless: true })
  // A cold SvelteKit build can take longer than the original 20 s window.
  const deadline = Date.now() + 120_000
  for (;;) {
    if (vite.exitCode !== null)
      throw new Error('Staff development server exited')
    if (
      await fetch(school, { redirect: 'manual' })
        .then((r) => r.status < 500)
        .catch(() => false)
    )
      break
    if (Date.now() > deadline) throw new Error('Staff startup timeout')
    await wait(200)
  }
  p = await open()
  await Promise.all(
    ['reader', 'customer'].map((name) => seed(name + '@edaya.test')),
  )
  await login(p, 'admin@edaya.test', '/users')
  await visible(p, 'Add operator')
  await operators(p)
  await settings(p)
  await conflict(p)
  await preferences(p)
  await directory(p)
  await integrations(p)
  await support(p)
  await operations(p)
  await onboarding(p)
  await access(p)
  await visuals(p)
  await mfa(p)
  assert.deepEqual(violations, [])
  assert.deepEqual([...passed].sort(), [...expected].sort())
  report(true)
} catch (e) {
  // A Playwright error may contain an invitation URL or entered credential.
  // Only report source locations, never raw call logs, inputs or page text.
  console.error(
    'Admin journey failed',
    e instanceof Error ? e.name : 'Error',
    String(e?.stack).match(/browser\.ts:\d+:\d+/g),
  )
  process.exitCode = 1
} finally {
  await stop()
}

async function pickSchool(p) {
  const lookup = p.waitForResponse(
    (r) =>
      r.request().method() === 'POST' && r.url().endsWith('/schools/lookup'),
  )
  await fill(p, 'School', 'browser-school')
  const choices = await (await lookup).json()
  assert(choices.items.some((row) => row.id === 'browser-school'))
  await wait(420)
  await p
    .getByRole('button', { name: /· browser-school/ })
    .first()
    .click()
  await wait(250)
}
async function integrations(p) {
  await press(p, 'Integrations')
  await press(p, 'Create integration')
  await pickSchool(p)
  await fill(p, 'Client name', 'browser-integration')
  await p.getByRole('checkbox').first().click()
  const created = await submitJson(p, '/integrations/create')
  assert(created.apiKey?.length > 20)
  await visible(p, 'Save this API key')
  await press(p, 'I saved the key')
  assert(!(await p.locator('body').ariaSnapshot()).includes(created.apiKey))
  await press(p, 'Edit')
  await p.getByRole('checkbox').nth(1).click()
  await fill(p, 'Reason', 'Edit access')
  await submit(p, '/integrations/update')
  await press(p, 'Rotate key')
  await fill(p, 'Reason', 'Rotate for test')
  const rotated = await submitJson(p, '/integrations/rotate')
  assert(rotated.apiKey && rotated.apiKey !== created.apiKey)
  await press(p, 'I saved the key')
  await press(p, 'Revoke')
  await fill(p, 'Reason', 'End integration')
  await submit(p, '/integrations/revoke')
  await visible(p, 'Revoked')
  await p.reload()
  await visible(p, 'Revoked')
  assert(!(await p.locator('body').ariaSnapshot()).includes(rotated.apiKey))
  assert(
    !(await p.evaluate(
      ([a, b]) =>
        [localStorage, sessionStorage].some(
          (s) => JSON.stringify(s).includes(a) || JSON.stringify(s).includes(b),
        ),
      [created.apiKey, rotated.apiKey],
    )),
  )
  record('integration-create-edit-rotate-revoke-secret-hygiene')
}
async function support(p) {
  await press(p, 'Support')
  await press(p, 'Open case')
  await pickSchool(p)
  await fill(p, 'Subject', 'Browser support case')
  await fill(p, 'Description', 'Qualification of school support')
  await submit(p, '/support/create')
  await press(p, 'Reply / note')
  await fill(p, 'Message', 'Internal qualification note')
  await p.getByRole('checkbox', { name: /Internal note/ }).click()
  await submit(p, '/support/reply')
  await press(p, 'Request access')
  await p.getByRole('checkbox', { name: 'School summary' }).click()
  await submit(p, '/support/request-access')
  await click(p, 'Temporary access')
  await visible(p, 'Requested')
  assert.equal(await button(p, 'School summary').count(), 0)
  record('support-internal-note-and-owner-consent-required')
  await press(p, 'Overview')
  await visible(p, 'Platform usage')
  await button(p, /Unresolved cases 1/).waitFor()
  await button(p, /Failed deliveries/).click()
  await p.waitForURL(/outcome=failed/)
  await press(p, 'Clear all')
}
async function operations(p) {
  await press(p, 'School Activities')
  await visible(p, /Browser notification/)
  await press(p, 'Inspect')
  await visible(p, 'Delivery details')
  await press(p, 'Close')
  await click(p, 'Background work')
  await click(p, 'Accounts · platform-wide')
  await press(p, 'Inspect account')
  await fill(p, 'Verified account email', 'customer@edaya.test')
  await submit(p, '/accounts/inspect', 'Inspect')
  await press(p, 'Revoke all sessions')
  await fill(p, 'Reason', 'Revoke customer sessions')
  await submit(p, '/accounts/revoke-sessions')
  await press(p, 'Admin Activity')
  await visible(p, 'platform.settings.update')
  assert.deepEqual(violations, [])
  record('account-diagnostics-session-revocation-audit')
  record('audited-notification-api-without-school-context')
  await press(p, 'View')
  await p.waitForURL(/detail=/)
  await press(p, 'Close')
  await p.goto(base + '/operations?tab=accounts')
  await press(p, 'Inspect account')
  await fill(p, 'Verified account email', 'customer@edaya.test')
  const account = await submitJson(p, '/accounts/inspect', 'Inspect')
  assert.equal(account.activeSessions, 0)
  record('activity-detail-and-return')
}

async function delivered(p, email, role) {
  const mail = await (
    await p.request.post(api + '/__fixture/invitation-mail', {
      data: { email },
    })
  ).json()
  const url = new URL(mail.inviteUrl)
  assert(
    url.origin === school &&
      url.pathname === '/invite/' + role + '/link' &&
      url.searchParams.get('b') === '1' &&
      url.hash.startsWith('#token='),
  )
  return url.href
}
async function staffPage() {
  const page = await browser.newPage()
  await page.route('**/*', (route) => {
    const url = new URL(route.request().url())
    if (
      !['http:', 'https:'].includes(url.protocol) ||
      [school, api].includes(url.origin)
    )
      return route.continue()
    return route.abort()
  })
  return page
}
async function onboarding(admin) {
  const {
    clickContinue,
    clickCreateSchoolAndWaitForProvision,
    fillSchoolIdentity,
    openDashboardButton,
    selectCollegeAndOneClass,
  } = await import(
    resolve(staff, 'tests/integration/onboarding/support/wizard.ts')
  )
  await press(admin, 'Schools & Organizations')
  const email = 'invited-school-owner@edaya.test'
  await invite(admin, email)
  const page = await staffPage()
  await page.goto(await delivered(admin, email, 'school-creation'))
  await page.getByRole('checkbox').first().waitFor({ timeout: 30000 })
  await page.getByRole('checkbox').first().check()
  await page
    .getByRole('button', {
      name: /create account and accept|créer.*compte.*accepter/i,
    })
    .click()
  await page.waitForURL(/\/onboarding/, { timeout: 30000 })
  await fillSchoolIdentity(page, 'Invited browser school', 'Abidjan')
  await clickContinue(page)
  await selectCollegeAndOneClass(page)
  await clickContinue(page)
  await clickContinue(page)
  await clickCreateSchoolAndWaitForProvision(page)
  await openDashboardButton(page).click()
  await page.waitForURL(/\/dashboard/, { timeout: 30000 })
  await admin.goto(base + '/integrations?q=edaya-spark')
  await visible(admin, /edaya-spark/)
  await press(admin, 'View')
  await visible(admin, /Credential changes and policy controls/)
  await press(admin, 'Close')
  await page.goto(`${school}/school/administration`)
  await page
    .getByRole('heading', {
      name: /School administration|Administration de l’école/i,
    })
    .waitFor()
  await page.setViewportSize({ width: 390, height: 844 })
  await page
    .getByRole('button', { name: /Edit channels|Modifier les canaux/ })
    .click()
  assert(
    await page
      .getByRole('dialog')
      .getByRole('checkbox', { name: /WhatsApp/ })
      .isDisabled(),
  )
  await page.getByRole('dialog').locator('select').selectOption('push')
  await page
    .getByRole('dialog')
    .getByRole('button', { name: /save|enregistrer/i })
    .click()
  await page.getByRole('dialog').waitFor({ state: 'hidden' })
  await page.setViewportSize({ width: 1280, height: 900 })
  await page
    .getByRole('button', { name: /Edit preferences|Modifier les préférences/i })
    .click()
  await page.getByRole('dialog').locator('select').first().selectOption('false')
  await page
    .getByRole('dialog')
    .getByRole('button', { name: /save|enregistrer/i })
    .click()
  await page.getByRole('dialog').waitFor({ state: 'hidden' })
  await page.getByRole('button', { name: /^(Ownership|Propriété)$/ }).click()
  await page
    .getByRole('button', {
      name: /Invite a new owner|Inviter un nouveau propriétaire/i,
    })
    .click()
  await page
    .getByLabel(/New owner email|Courriel du nouveau propriétaire/)
    .fill('next-owner@edaya.test')
  await page
    .getByRole('dialog')
    .getByRole('button', { name: /save|enregistrer/i })
    .click()
  await page.getByRole('dialog').waitFor({ state: 'hidden' })
  const accepted = await staffPage()
  await accepted.goto(
    await delivered(admin, 'next-owner@edaya.test', 'school-ownership'),
  )
  await accepted.getByRole('checkbox').first().check()
  await accepted
    .getByRole('button', {
      name: /create account and accept|créer.*compte.*accepter/i,
    })
    .click()
  await accepted.waitForURL(/\/dashboard/, { timeout: 30000 })
  await accepted.goto(`${school}/school/administration?tab=ownership`)
  await accepted
    .getByRole('button', {
      name: /Invite a new owner|Inviter un nouveau propriétaire/i,
    })
    .waitFor()
  record('invited-school-onboarding-preferences-accepted-transfer')
  await consent(accepted, admin)
}
async function consent(owner, admin) {
  const subject = 'Owner consent browser case'
  const saveOwner = async (path: string) => {
    const response = owner.waitForResponse(
      (r) => r.url().endsWith(path) && r.request().method() === 'POST',
    )
    await owner
      .getByRole('dialog')
      .getByRole('button', { name: /save|enregistrer/i })
      .click()
    const result = await response
    assert(result.ok(), `School support HTTP ${result.status()}`)
    await owner.getByRole('dialog').waitFor({ state: 'hidden' })
    return result.json()
  }
  await owner.goto(`${school}/school/administration?tab=support`)
  await owner
    .getByRole('button', {
      name: /Open support case|Ouvrir un dossier d’assistance/i,
    })
    .click()
  await owner.getByLabel(/^(Subject|Objet)$/).fill(subject)
  await owner
    .getByLabel('Description', { exact: true })
    .fill('Verify consent and minimal support during suspension')
  const supportCase = await saveOwner(
    '/core/school-administration/support/create',
  )
  await admin.goto(base + '/support?q=Owner%20consent')
  await visible(admin, subject)
  await press(admin, 'Request access')
  await admin.getByRole('checkbox', { name: 'School summary' }).click()
  await submit(admin, '/support/request-access')
  await owner.reload()
  await owner
    .getByRole('button', { name: /Review and approve|Vérifier et approuver/ })
    .click()
  await saveOwner('/core/school-administration/support/decide-access')
  await click(admin, 'Temporary access')
  await press(admin, 'School summary')
  const projection = await submitJson(admin, '/support/read')
  assert(JSON.stringify(projection.summary).includes('Invited browser school'))
  await visible(admin, 'School summary')
  await press(admin, 'Close')
  await owner.getByRole('button', { name: /^(Revoke|Révoquer)$/ }).click()
  await saveOwner('/core/school-administration/support/decide-access')
  await admin.reload()
  await visible(admin, 'Revoked')
  assert.equal(await button(admin, 'School summary').count(), 0)
  await admin.goto(base + '/tenants?q=Invited')
  const setActive = async () => {
    await press(admin, 'Manage access')
    await admin.getByRole('checkbox', { name: 'School access active' }).click()
    await fill(admin, 'Reason', 'Owner support check')
    await submit(admin, '/schools/update')
  }
  await setActive()
  await visible(admin, 'Suspended')
  await owner.goto(
    `${school}/support?schoolId=${encodeURIComponent(supportCase.schoolId)}`,
  )
  await owner
    .getByText(/School access is suspended|L’accès à l’école est suspendu/)
    .waitFor()
  await owner.getByRole('button', { name: /^(Reply|Répondre)$/ }).click()
  await owner
    .getByRole('dialog')
    .getByLabel(/^(Reply|Réponse)$/)
    .fill('Owner can request assistance while suspended')
  await saveOwner('/core/school-administration/support/reply')
  await setActive()
  await owner.goto(`${school}/school/administration?tab=preferences`)
  await owner
    .getByRole('button', { name: /Edit preferences|Modifier les préférences/ })
    .waitFor()
  record('owner-consent-read-revoke-and-suspended-support')
}

async function access(p) {
  const reader = await open(390)
  await login(reader, 'reader@edaya.test', '/users')
  await visible(reader, 'Access denied')
  await reader.goto(base + '/operations')
  await visible(reader, /Browser notification/)
  await press(reader, 'Inspect')
  await visible(reader, 'Delivery details')
  await press(reader, 'Close')
  assert.equal(await button(reader, 'Background work').count(), 0)
  record('app-granted-operator-mobile-permission-gate')
  await p.goto(base + '/users?q=reader')
  await press(p, 'Edit access')
  await p.getByRole('checkbox', { name: 'Active operator' }).click()
  await fill(p, 'Reason', 'Revoke temporary access')
  await submit(p, '/operators/update', 'Save access')
  await reader.reload()
  await visible(reader, 'Platform access required')
  record('deactivated-operator-denied')
  const guest = await open()
  await login(guest, 'customer@edaya.test')
  await visible(guest, 'Platform access required')
  record('non-operator-denied')
  await guest.close()
  await reader.close()
  const signup = await open()
  await login(signup, 'registration@edaya.test')
  await visible(signup, 'Platform access required')
  await signup.close()
  record('registration-without-platform-access')
  const phone = await open()
  await phone.goto(base + '/login')
  await phone.getByRole('button', { name: /Method Email/ }).click()
  await click(phone, 'Phone')
  await fill(phone, 'Phone number', '+2250700009213')
  const { challenge } = await submitJson(phone, '/otp/start', 'Continue')
  await press(phone, 'Check status')
  const otp = await (
    await phone.request.post(api + '/auth/edaya/testing/otp', {
      data: { challenge },
    })
  ).json()
  assert(otp.otp)
  await fill(phone, 'Verification code', otp.otp)
  const response = await submitJson(phone, '/otp/verify', 'Continue')
  assert.equal(response.state, 'complete')
  await visible(phone, 'Platform access required')
  record('phone-otp-status-and-verification')
  await phone.close()
}
async function mfa(p) {
  const { authenticatorCode } = await import(
    resolve(staff, 'scripts/webadmin-operations.ts')
  )
  await press(p, 'Sign out')
  await visible(p, 'Platform sign in')
  assert((await fetch(api + '/__fixture/require-mfa', { method: 'POST' })).ok)
  let recovery = '',
    replacement = ''
  for (const recovering of [false, true]) {
    const [{ secret }] = await Promise.all([
      postJson(p, '/totp/enroll', 30000),
      (async () => {
        await login(p, 'admin@edaya.test')
        if (recovering) {
          await press(p, 'Use a recovery code')
          await fill(p, 'Recovery code', recovery)
          await press(p, 'Continue')
        }
      })(),
    ])
    assert(secret)
    replacement = secret
    await visible(p, 'Add this secret to your authenticator')
    await fill(p, 'Verification code', authenticatorCode(secret))
    const confirmed = await submitJson(p, '/totp/confirm', 'Continue')
    await visible(p, 'Save your recovery codes')
    const next = confirmed.recoveryCodes[0]
    assert(next && next !== recovery)
    recovery = next
    await press(p, 'I saved my codes')
    await visible(p, 'Platform usage')
    await press(p, 'Sign out')
    await visible(p, 'Platform sign in')
  }
  record('required-mfa-enrollment-and-recovery')
  // Do not replay the time step used to confirm the new factor.
  await wait(30500 - (Date.now() % 30000))
  await login(p, 'admin@edaya.test')
  await visible(p, 'Use a recovery code')
  await fill(p, 'Verification code', authenticatorCode(replacement))
  await press(p, 'Continue')
  await visible(p, 'Platform usage')
  await press(p, 'Sign out')
  await visible(p, 'Platform sign in')
  record('authenticator-verification')
}

async function conflict(p) {
  const second = await p.context().newPage()
  await p.goto(
    base + '/settings?modal=edit-settings&modalTarget=invitation-delivery',
  )
  const input = p.getByRole('checkbox', { name: 'Allow invitation sending' })
  await input.click()
  await fill(p, 'Reason for the change', 'Preserve my draft')
  await second.goto(
    base + '/settings?modal=edit-settings&modalTarget=school-creation',
  )
  await fill(second, 'School creation invitation validity (days)', '8')
  await fill(second, 'Reason for the change', 'Concurrent revision')
  await submit(second, '/settings/update', 'Save changes')
  await visible(second, 'Settings saved.')
  await submit(p, '/settings/update', 'Save changes', 409)
  await visible(p, /Settings changed since/)
  assert.equal(await input.isChecked(), false)
  p.once('dialog', (d) => d.accept())
  await press(p, 'Close')
  await second.close()
  await p.reload()
  await visible(p, 'School creation')
  for (const enabled of [false, true]) {
    await press(p, 'Edit')
    await input.waitFor()
    assert.equal(await input.isChecked(), !enabled)
    await input.click()
    await fill(p, 'Reason for the change', 'Retry on current revision')
    await submit(p, '/settings/update', 'Save changes')
    await p.reload()
    await visible(p, 'School creation')
  }
  record('settings-conflict-preserves-draft')
}
async function preferences(p) {
  await press(p, 'My account')
  await visible(p, /Authenticator enabled/)
  await press(p, 'Color mode')
  await click(p, 'Dark')
  await p.reload()
  await visible(p, /Authenticator enabled/)
  assert.equal(
    await p.evaluate(() => localStorage.getItem('edaya-admin-theme')),
    'dark',
  )
  await press(p, 'API settings')
  await p.getByRole('button', { name: /Server http/ }).click()
  await click(p, 'https://staging.api-rs.edayaplus.com')
  await p.evaluate(() => {
    const set = Storage.prototype.setItem
    Storage.prototype.setItem = function (key, value) {
      if (key === 'edaya:api-target') throw new Error('Storage unavailable')
      return set.call(this, key, value)
    }
  })
  await press(p, 'Switch API')
  await visible(p, 'Could not save your choice')
  await p.reload()
  await visible(p, /Authenticator enabled/)
  record('theme-and-rejected-api-switch')
  // The context blocks all external requests, including this legacy preset.
  await press(p, 'API settings')
  await p.getByRole('button', { name: /Server http/ }).click()
  await click(p, 'https://staging.api.edayaplus.com')
  const changed = p.waitForRequest(
    (r) => new URL(r.url()).origin === 'https://staging.api.edayaplus.com',
  )
  await press(p, 'Switch API')
  await changed
  assert.equal(
    await p.evaluate(() => localStorage.getItem('edaya:api-target')),
    'staging',
  )
  await press(p, 'API settings')
  await p.getByRole('button', { name: /Server http/ }).click()
  await click(p, api)
  await press(p, 'Switch API')
  await visible(p, /Authenticator enabled/)
  assert.equal(
    await p.evaluate(() => localStorage.getItem('edaya:api-target')),
    null,
  )
  record('api-preset-storage-and-restore')
}
async function visuals(p) {
  const routes = [
    '/',
    '/tenants',
    '/tenants?tab=invitations',
    '/users',
    '/settings',
    '/integrations',
    '/support',
    '/operations',
    '/activity',
    '/account',
    '/settings?tab=schools',
    '/support?tab=access',
    '/operations?tab=jobs',
    '/operations?tab=accounts',
  ]
  const names = [
    'overview',
    'directory',
    'invitations',
    'operators',
    'settings',
    'integrations',
    'support',
    'operations',
    'activity',
    'account',
    'school-settings',
    'grants',
    'jobs',
    'diagnostics',
  ]
  const widths = [1440, 1179, 768, 390]
  async function capture(page, name, lang, mode) {
    for (const width of widths) {
      await page.setViewportSize({ width, height: width === 390 ? 844 : 960 })
      await wait(240)
      const file = name + '-' + lang + '-' + mode + '-' + width + '.png'
      await page.screenshot({ path: resolve(output, file) })
      captures.push(file)
    }
  }
  const loginPage = await open()
  await loginPage.goto(base + '/login')
  for (const lang of ['en', 'fr'])
    for (const mode of ['light', 'dark']) {
      await p.evaluate(
        ([lang, mode]) => {
          localStorage.setItem('edaya-admin-locale', lang)
          localStorage.setItem('edaya-admin-theme', mode)
        },
        [lang, mode],
      )
      await loginPage.evaluate(
        ([lang, mode]) => {
          localStorage.setItem('edaya-admin-locale', lang)
          localStorage.setItem('edaya-admin-theme', mode)
        },
        [lang, mode],
      )
      await loginPage.reload()
      await visible(
        loginPage,
        lang === 'en' ? 'Email address' : 'Adresse courriel',
      )
      await capture(loginPage, 'login', lang, mode)
      const tabs = await Promise.all([0, 1].map(() => p.context().newPage()))
      try {
        await Promise.all(
          tabs.map(async (page, index) => {
            for (let i = index; i < routes.length; i += tabs.length) {
              await page.goto(base + routes[i])
              await button(
                page,
                lang === 'en' ? 'Refresh' : 'Actualiser',
              ).waitFor()
              await page
                .getByRole('progressbar', { name: '', exact: true })
                .first()
                .waitFor({ state: 'hidden' })
              await wait(400)
              assert(
                !/Request failed|Échec de la demande/.test(
                  await page.locator('body').ariaSnapshot(),
                ),
              )
              await capture(page, names[i], lang, mode)
            }
          }),
        )
      } finally {
        await Promise.all(tabs.map((page) => page.close()))
      }
      console.log('Captured 60 browser screenshots', lang, mode)
    }
  await p.evaluate(() => {
    localStorage.setItem('edaya-admin-locale', 'en')
    localStorage.setItem('edaya-admin-theme', 'system')
  })
  await loginPage.close()
  assert.equal(new Set(captures).size, 240)
  record('responsive-captures')
}

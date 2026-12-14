import assert from 'node:assert/strict'
import { resolve } from 'node:path'
import { mkdirSync, writeFileSync } from 'node:fs'

import { chromium } from 'playwright'

const root = resolve(import.meta.dir, '../../..')
const api = 'http://127.0.0.1:14987'
const base = 'http://127.0.0.1:14176'
const port = 14176
const expected = [
  'settings-conflict-preserves-draft',
  'theme-and-rejected-api-switch',
  'api-preset-storage-and-restore',
  'integration-create-edit-rotate-revoke-secret-hygiene',
  'responsive-captures',
]
const output = resolve(root, '.ci-evidence/admin')
mkdirSync(output, { recursive: true })
const captures: string[] = []
const build = resolve(root, 'apps/admin/build/browser')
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
let browser
async function stop() {
  web.stop(true)
  await browser?.close()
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

try {
  browser = await chromium.launch({headless: true})
  const p = await open()
  await login(p, 'admin@edaya.test', '/users')
  await visible(p, 'Add operator')
  await press(p, 'View')
  await p.waitForURL(/operator=/)
  await p.reload()
  await press(p, 'Close')
  await p.waitForURL(/\/users$/)
  await conflict(p)
  await preferences(p)
  await integrations(p)
  await visuals(p)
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

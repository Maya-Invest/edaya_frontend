// Use only separate disposable xtask --demo workers. Never route to either manual preview.
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'
import { chromium } from 'playwright'
import { passwordlessApiLogin } from '../../../../../edaya_frontend_legacy/apps/webapp/tests/integration/support/passwordless.ts'

const bundle = process.env.STAFF_LIVE_BUILD || 'staff-live'
assert.match(bundle, /^[a-z0-9-]+$/)
const build = resolve(import.meta.dir, '../../build', bundle)
const origin = 'http://127.0.0.1:14176'
const preview = 'http://127.0.0.1:14981'

// Keep editor indices stable across sidebar, rail and drawer layouts.
export const featureFields = (page) =>
  page.getByRole('textbox', { name: /^(?!(Search menu|Filtrer le menu)$)/ })

export async function openStaff(
  port,
  { email = 'a.kone@ecole-ci.edaya.dev', language = 'en' } = {},
) {
  assert.ok([14980, 14982, 14983, 14984].includes(port), 'Use a dedicated local QA worker')
  if (email !== null) assert.match(email, /@(?:ecole-ci\.edaya\.dev|[a-z.-]+\.test)$/)
  const api = 'http://127.0.0.1:' + port
  const capabilities = await fetch(api + '/auth/edaya/testing/capabilities', { redirect: 'error' })
  assert.equal((await capabilities.json()).otpAccess, true, 'Expected local test worker')
  // Keep parallel test runs on the same Flutter build. Change only the compiled
  // loopback origin, in memory. Every auth and business response comes from Rust.
  const main = readFileSync(resolve(build, 'main.dart.js'), 'utf8')
  assert.ok(main.includes(preview), 'Rebuild the Flutter web bundle with the local test defines')
  const body = main.replaceAll(preview, api)
  const browser = await chromium.launch()
  const close = () => browser.close()
  try {
    const page = await browser.newPage({
      serviceWorkers: 'block',
      viewport: { width: 1440, height: 960 },
    })
    page.setDefaultTimeout(60000)
    const errors = []
    page.on('pageerror', (error) => errors.push(error.name))
    page.on('console', (message) => {
      if (/EXCEPTION CAUGHT|overflowed by|Failed assertion/.test(message.text()))
        errors.push('Flutter exception')
    })
    await page.route('**/*', (route) => {
      const request = route.request()
      const url = new URL(request.url())
      if (url.origin === api) return route.continue()
      if (url.origin !== origin) return route.abort()
      if (url.pathname === '/main.dart.js')
        return route.fulfill({ body, contentType: 'application/javascript' })
      const path = resolve(build, request.isNavigationRequest() ? 'index.html' : '.' + url.pathname)
      return path.startsWith(build + '/') ? route.fulfill({ path }) : route.abort()
    })
    await page.addInitScript((lang) => localStorage.setItem('edaya-staff-language', lang), language)
    process.env.API_URL = api
    delete process.env.EDAYA_TEST_OTP_FILE
    if (email !== null) await passwordlessApiLogin(page, origin, email)
    const goto = (path) => page.goto(origin + path)
    return { browser, page, origin, api, errors, goto, close }
  } catch (error) {
    await close()
    throw error
  }
}

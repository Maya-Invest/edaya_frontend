// Serve the release bundle from disk and stub signed-out requests locally.
import assert from 'node:assert/strict'
import { resolve } from 'node:path'
import { chromium } from 'playwright'

const origin = 'http://127.0.0.1:14176'
const staging = !!process.env.WEB_BUILD && process.env.TARGET === 'staging'
const api = process.env.WEB_BUILD
  ? (staging ? 'https://staging.api.edayaplus.com' : 'https://api.edayaplus.com')
  : 'https://api-rs.edayaplus.com'
const build = process.env.WEB_BUILD || resolve(import.meta.dir, '../build/release')
const browser = await chromium.launch({
  args: process.env.CI === 'true' ? ['--use-gl=angle', '--use-angle=swiftshader'] : [],
})
try {
  // Flutter parses navigator.languages before Staff reads its language preference.
  // The C locale on headless runners is invalid for Intl.Locale.
  const page = await browser.newPage({ serviceWorkers: 'block', locale: 'en-US' })
  let expectedApi = api
  const errors = []
  const requests = new Set()
  page.on('pageerror', error => {
    console.error('Staff browser error', error.message)
    errors.push(error.name)
  })
  await page.route('**/*', async route => {
    const request = route.request()
    const url = new URL(request.url())
    if (url.origin === origin) {
      const path = resolve(build, request.isNavigationRequest() ? 'index.html' : '.' + url.pathname)
      return path.startsWith(build + '/') ? route.fulfill({ path }) : route.abort()
    }
    if (url.origin !== expectedApi) return route.abort()
    const headers = {
      'access-control-allow-origin': origin,
      'access-control-allow-credentials': 'true',
      'access-control-allow-methods': 'GET, POST, OPTIONS',
      'access-control-allow-headers': request.headers()['access-control-request-headers'] || 'content-type',
    }
    if (request.method() === 'OPTIONS') return route.fulfill({ status: 204, headers })
    requests.add(url.pathname)
    switch (url.pathname) {
      case '/public/invitation-claims/verify':
        return route.fulfill({ status: 404, headers, json: {} })
      case '/auth/edaya/session': return route.fulfill({ status: 401, headers, json: {} })
      case '/auth/edaya/terms': return route.fulfill({ headers, json: { enforced: false } })
      case '/auth/edaya/methods':
        return route.fulfill({ headers, json: { methods: [], publicAccountRegistration: true } })
      default: return route.abort()
    }
  })
  await page.addInitScript(staging => {
    localStorage.setItem('edaya-staff-language', 'en')
    if (!staging) localStorage.setItem('edaya-staff-api-target', 'rust')
  }, staging)
  await page.goto(origin + '/login/demo')
  assert.equal(await page.evaluate(() => navigator.languages[0]), 'en-US')
  await page.waitForURL(origin + '/login')
  await page.getByRole('textbox', { name: 'Email' }).waitFor()
  await page.getByRole('button', { name: 'Send code' }).waitFor()
  await page.getByRole('button', { name: 'Create an account' }).waitFor()
  assert.equal(await page.getByRole('button', { name: /demo account|test code/i }).count(), 0)
  assert.deepEqual(requests, new Set(['/auth/edaya/session', '/auth/edaya/terms', '/auth/edaya/methods']))
  const settings = page.getByRole('button', { name: 'API settings' })
  assert.equal(await settings.count(), staging ? 1 : 0)
  if (staging) {
    for (const target of ['https://staging.api-rs.edayaplus.com', api]) {
      await settings.click()
      await page.getByRole('button', { name: /Server http/ }).click()
      await page.getByText(target, { exact: true }).or(page.getByLabel(target, { exact: true })).first().click()
      await page.getByRole('button', { name: 'Server ' + target }).waitFor()
      expectedApi = target
      requests.clear()
      await Promise.all([
        page.waitForEvent('domcontentloaded', { timeout: 60000 }),
        page.getByRole('button', { name: 'Switch API' }).click(),
      ])
      await page.getByRole('button', { name: 'Send code' }).waitFor()
      assert.deepEqual(requests, new Set(['/auth/edaya/session', '/auth/edaya/terms', '/auth/edaya/methods']))
      assert.equal(await page.evaluate(() => localStorage.getItem('edaya-staff-api-target')),
        target === api ? null : 'rust')
    }
  }
  if (process.env.WEB_BUILD) {
    for (const kind of ['school-creation', 'school-ownership']) {
      const token = 'synthetic-invitation-' + kind
      const [request] = await Promise.all([
        page.waitForRequest(req => req.url() === api + '/public/invitation-claims/verify' &&
          req.method() === 'POST', { timeout: 60000 }),
        page.goto(origin + '/invite/' + kind + '/link?b=1#token=' + token),
      ])
      assert.equal(request.postDataJSON().token, token)
      assert(!request.url().includes(token))
    }
  }
  assert.deepEqual(errors, [])
  console.log('Release login passed with all network requests intercepted')
} finally {
  await browser.close()
}

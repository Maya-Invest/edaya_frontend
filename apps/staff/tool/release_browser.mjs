// Serve the release bundle from disk and stub signed-out requests locally.
import assert from 'node:assert/strict'
import { checkStartup } from '../../../tooling/web/check-startup.mjs'
import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'
import { chromium } from 'playwright'

const origin = 'http://127.0.0.1:14176'
const staging = !!process.env.WEB_BUILD && process.env.TARGET === 'staging'
const api = staging ? 'https://staging.api.edayaplus.com' : 'https://api.edayaplus.com'
const build = process.env.WEB_BUILD || resolve(import.meta.dir, '../build/release')
const browser = await chromium.launch({
  args: process.env.CI === 'true' ? ['--use-gl=angle', '--use-angle=swiftshader'] : [],
})
async function checkRelease(renderer) {
  // Flutter parses navigator.languages before Staff reads its language preference.
  // The C locale on headless runners is invalid for Intl.Locale.
  const page = await browser.newPage({ serviceWorkers: 'block', locale: 'en-US' })
  let session = 'anonymous'
  const errors = []
  const requests = new Set()
  const assets = new Set()
  page.on('pageerror', error => {
    console.error('Staff browser error', error.message)
    errors.push(error.name)
  })
  await page.route('**/*', async route => {
    const request = route.request()
    const url = new URL(request.url())
    if (url.origin === origin) {
      assets.add(url.pathname)
      if (renderer === 'canvaskit' && url.pathname === '/flutter_bootstrap.js') {
        // Exercise the JS fallback on a browser that supports both renderers.
        const source = readFileSync(resolve(build, 'flutter_bootstrap.js'), 'utf8')
        return route.fulfill({
          contentType: 'application/javascript',
          body: source.replace(
            '_flutter.loader.load();',
            '_flutter.loader.load({config:{renderer:"canvaskit"}});',
          ),
        })
      }
      const path = resolve(build, request.isNavigationRequest() ? 'index.html' : '.' + url.pathname)
      return path.startsWith(build + '/') ? route.fulfill({ path }) : route.abort()
    }
    // The sign-in plugin loads Google's script. Anything else is a leak.
    if (url.origin !== api) {
      if (url.origin !== 'https://accounts.google.com') errors.push('Unexpected request to ' + url.origin)
      return route.abort()
    }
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
      case '/auth/edaya/session':
        if (session === 'unavailable') return route.fulfill({ status: 503, headers, json: {} })
        if (session === 'anonymous') return route.fulfill({ status: 401, headers, json: {} })
        return route.fulfill({ headers, json: {
          session: { id: 'fixture', userId: session === 'mismatch' ? 'different' : 'u' },
          user: { id: 'u' },
        } })
      case '/auth/edaya/access-token':
        assert.equal(request.postDataJSON().resource, api)
        return route.fulfill({ status: 401, headers, body: '' })
      case '/auth/edaya/terms': return route.fulfill({ headers, json: { enforced: false } })
      case '/auth/edaya/methods':
        return route.fulfill({ headers, json: { methods: [], publicAccountRegistration: true } })
      default: return route.abort()
    }
  })
  await page.addInitScript(() => {
    localStorage.setItem('edaya-staff-language', 'en')
    localStorage.setItem('edaya-staff-environment', 'local')
  })
  await page.goto(origin + '/login/demo', { timeout: 60000 })
  assert.equal(await page.evaluate(() => navigator.languages[0]), 'en-US')
  await page.waitForURL(origin + '/login', { timeout: 60000 })
  await page.getByRole('group', { name: 'Email address' }).getByRole('textbox').waitFor({ timeout: 60000 })
  await page.getByRole('button', { name: 'Send me a code' }).waitFor()
  await page.getByRole('button', { name: 'Create an account' }).waitFor()
  await checkStartup(page)
  const wasm = renderer === 'skwasm'
  assert.equal(assets.has('/main.dart.wasm'), wasm, 'Expected ' + renderer + ' runtime')
  assert.equal(assets.has('/main.dart.js'), !wasm)
  assert([...assets].some(path => wasm ? /\/skwasm[^/]*\.wasm$/.test(path) : path.endsWith('/canvaskit.wasm')))
  assert.equal(await page.getByRole('button', { name: /demo school|a\.kone|test code/i }).count(), 0)
  assert.deepEqual(requests, new Set(['/auth/edaya/session', '/auth/edaya/terms', '/auth/edaya/methods']))
  await page.getByRole('button', { name: 'Language and appearance' }).click()
  await page.getByText('Français', { exact: true }).or(page.getByLabel('Français')).first().waitFor()
  assert.equal(await page.getByText(/API/).or(page.getByLabel(/API/)).count(), 0)
  if (staging) {
    for (const scenario of ['mismatch', 'expired', 'unavailable', 'anonymous']) {
      session = scenario
      requests.clear()
      await page.reload({ timeout: 60000 })
      // The sign-in page reads its options while the session is checked.
      const expected = new Set(['/auth/edaya/session', '/auth/edaya/terms', '/auth/edaya/methods'])
      if (scenario === 'expired') expected.add('/auth/edaya/access-token')
      await (scenario === 'unavailable'
        ? page.getByRole('heading', { name: 'EDAYA cannot be reached' })
        : page.getByRole('button', { name: 'Send me a code' })).waitFor({ timeout: 60000 })
      assert.deepEqual(requests, expected)
    }
  }
  if (process.env.WEB_BUILD) {
    for (const kind of ['school-creation', 'school-ownership']) {
      const token = 'synthetic-invitation-' + kind
      const [request] = await Promise.all([
        page.waitForRequest(req => req.url() === api + '/public/invitation-claims/verify' &&
          req.method() === 'POST', { timeout: 60000 }),
        page.goto(origin + '/account_linking/' + kind + '/link?b=0&b=1#token=' + token),
      ])
      assert.equal(request.postDataJSON().token, token)
      assert(!request.url().includes(token))
    }
  }
  assert.deepEqual(errors, [])
  await page.close()
  console.log(renderer, 'release login passed with all network requests intercepted')
}

try {
  await checkRelease('skwasm')
  await checkRelease('canvaskit')
} finally {
  await browser.close()
}

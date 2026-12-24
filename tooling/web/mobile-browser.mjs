// Exercise the actual signed-out app. Only public FlutterFire SDK modules may
// leave the browser. An unexpected API origin cannot satisfy the readiness check.
import assert from 'node:assert/strict'
import { resolve } from 'node:path'
import { chromium } from 'playwright'

const { WEB_BUILD: build, TARGET: target, MOBILE_APP: app } = process.env
assert(['guardian', 'teacher'].includes(app) && ['staging', 'production'].includes(target))
const origin = 'http://127.0.0.1:14176'
const api = target === 'staging' ? 'https://staging.api.edayaplus.com' : 'https://api.edayaplus.com'
const providersPath = '/auth/edaya/social/providers'
const loginPaths = new Set(['/auth/edaya/session', '/auth/edaya/terms', '/auth/edaya/methods'])
if (app === 'guardian') loginPaths.add(providersPath)
const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader'] })
try {
  const page = await browser.newPage({ serviceWorkers: 'block', locale: 'en-US' })
  const errors = []
  const requests = new Set()
  page.on('pageerror', error => errors.push(error.message))
  await page.route('**/*', async route => {
    const request = route.request()
    const url = new URL(request.url())
    if (url.origin === origin) {
      const path = resolve(build, request.isNavigationRequest() ? 'index.html' : '.' + url.pathname)
      return path.startsWith(build + '/') ? route.fulfill({ path }) : route.abort()
    }
    if (url.origin === 'https://www.gstatic.com' && /^\/firebasejs\/[\d.]+\/firebase-[\w-]+\.js$/.test(url.pathname))
      return route.continue()
    if (url.origin !== api) {
      if (url.pathname.startsWith('/auth/')) errors.push('Wrong API ' + url.origin)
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
      case '/auth/edaya/session': return route.fulfill({ status: 401, headers, json: {} })
      case '/auth/edaya/terms': return route.fulfill({ headers, json: { enforced: false } })
      case '/auth/edaya/methods':
        return route.fulfill({ headers, json: { methods: [{ kind: 'email', available: true }] } })
      case providersPath:
        if (app !== 'guardian' || request.method() !== 'GET' || url.search !== '?application=guardian') {
          errors.push('Unexpected social provider request: ' + request.method() + ' ' + url.href)
          return route.abort()
        }
        return route.fulfill({ headers, json: { providers: [] } })
      default: return route.abort()
    }
  })
  await page.addInitScript(() => {
    localStorage.setItem('flutter.edaya_api_base_url', JSON.stringify('https://staging.api-rs.edayaplus.com'))
    localStorage.setItem('flutter.edaya_production_invitation_backend', JSON.stringify('1'))
  })
  for (const refresh of [false, true]) {
    requests.clear()
    const ready = Promise.all([...loginPaths].map(path => page.waitForResponse(
      response => response.url().split('?')[0] === api + path && response.request().method() !== 'OPTIONS',
      { timeout: 60000 },
    )))
    if (refresh) await page.reload()
    else await page.goto(origin + '/login')
    await page.locator('flt-semantics-placeholder').evaluate(element => element.click())
    await ready
    await page.getByRole('textbox', { name: 'Email' }).waitFor({ timeout: 60000 })
    await page.getByRole('button', { name: 'Send code' }).waitFor()
    const picker = page.getByText(/Developer settings/).or(page.getByLabel(/Developer settings/))
    if (target === 'staging') await picker.first().waitFor()
    else assert.equal(await picker.count(), 0)
    assert.deepEqual(requests, loginPaths)
    assert.deepEqual(errors, [])
  }
  // Exercise the browser fallback for both prefixes. A hash-only Flutter
  // router would silently render the login screen and drop the invitation.
  const token = 'synthetic-invitation'
  for (const suffix of [token, 'link#token=' + token]) {
    const invitation = origin + '/invite/' + app + '/' + suffix
    const linking = origin + '/account_linking/' + app + '/' + suffix.replace('link#', 'link?b=0&b=1#')
    for (const refresh of [false, true]) {
      const [request] = await Promise.all([
        page.waitForRequest(req => req.url() === api + '/public/invitation-claims/verify' &&
          req.method() === 'POST', { timeout: 60000 }),
        refresh ? page.reload() : page.goto(suffix === token ? linking + '?b=1' : linking),
      ])
      assert.equal(request.postDataJSON().token, token)
      await page.waitForURL(invitation)
      assert.deepEqual(errors, [])
    }
  }
  console.log(app, 'login, invitations and refresh passed with intercepted requests to', api)
} finally {
  await browser.close()
}

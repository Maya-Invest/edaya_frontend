// Smoke-test a release bundle offline. Playwright serves every response,
// including HTML and the signed-out account fixture. No API traffic leaves Chromium.
import assert from 'node:assert/strict'
import { checkStartup } from './check-startup.mjs'
import { resolve } from 'node:path'

import { chromium, type Locator } from 'playwright'
const staging = process.env.TARGET === 'staging'
const build = process.env.ADMIN_BUILD || resolve(import.meta.dir, '../../apps/admin/build/web')
for (const file of ['main.dart.js', 'main.dart.mjs', 'main.dart.wasm']) {
  const bundle = Buffer.from(await Bun.file(resolve(build, file)).arrayBuffer())
  // The demo's schools and the inspector have their own entry points.
  for (const marker of ['demo.localhost', 'EDAYA_LEVIT_TOKEN', 'ws://127.0.0.1:19210/ws']) {
    assert(!bundle.includes(marker), 'Demo or inspection code in ' + file)
  }
}
const origin = 'http://127.0.0.1:14176'
const api = staging ? 'https://staging.api.edayaplus.com' : 'https://api.edayaplus.com'
const expectedFonts = [
  'Inter-Regular.ttf', 'Inter-Medium.ttf', 'Inter-SemiBold.ttf',
  'Inter-Bold.ttf', 'Poppins-SemiBold.ttf',
]
const fontDir = resolve(build, 'assets/assets/fonts')
for (const name of ['Inter-OFL.txt', 'Poppins-OFL.txt']) {
  assert(await Bun.file(resolve(fontDir, name)).exists(), 'Missing ' + name)
}
const browser = await chromium.launch({
  headless: true,
  // Use Chromium's software WebGL implementation on GPU-less CI hosts.
  args: process.env.CI === 'true' ? ['--use-gl=angle', '--use-angle=swiftshader'] : [],
})
async function checkRelease(renderer: 'skwasm' | 'canvaskit') {
  console.log('Checking', renderer)
  // Flutter parses navigator.languages before reading the Admin preference.
  // A headless runner can supply "C", which Intl.Locale rejects.
  const page = await browser.newPage({ serviceWorkers: 'block', locale: 'en-US' })
  const languages = await page.evaluate(() => navigator.languages)
  assert.equal(languages[0], 'en-US', `Unexpected Chromium languages: ${languages.join(', ')}`)
  page.setDefaultTimeout(12000)
  let signedIn = false
  const job = {
    id: 'example-job',
    schoolId: 'example-school',
    updatedAt: '2026-12-10T08:00:00.000Z',
    kind: 'École ● Œuvre – Noël',
    status: 'failed',
    retryable: true,
    attempts: 1,
  }
  const retries: { requestId: string }[] = []
  let lookups = 0
  const fonts = new Set<string>()
  const runtimeAssets = new Set<string>()
  const seen = new Set<string>()
  const unexpected = new Set<string>()
  page.on('pageerror', error => {
    console.error(renderer, error.message)
    unexpected.add('uncaught browser exception')
  })
  page.on('requestfailed', request => {
    console.error(renderer, new URL(request.url()).pathname, request.failure()?.errorText)
  })
  page.on('console', message => {
    if (/invalid font|font data|failed to parse font|Could not find a set of Noto/i.test(message.text())) {
      unexpected.add(message.text())
    }
  })
  await page.route('**/*', async (route) => {
    const url = new URL(route.request().url())
    if (url.origin === origin) {
      runtimeAssets.add(url.pathname)
      if (
        url.pathname.startsWith('/assets/assets/fonts/')
      ) {
        fonts.add(url.pathname.split('/').at(-1))
      }
      const file = resolve(build, '.' + url.pathname)
      if (!file.startsWith(build + '/')) return route.abort()
      if (renderer === 'canvaskit' && url.pathname === '/flutter_bootstrap.js') {
        // Force Flutter's JS fallback even when Chromium supports WasmGC.
        const source = await Bun.file(file).text()
        return route.fulfill({
          contentType: 'application/javascript',
          body: source.replace(
            '_flutter.loader.load();',
            '_flutter.loader.load({config:{renderer:"canvaskit"}});',
          ),
        })
      }
      return route.fulfill({
        path: route.request().isNavigationRequest()
          ? resolve(build, 'index.html')
          : file,
      })
    }
    const headers = {
      'Access-Control-Allow-Origin': origin,
      'Access-Control-Allow-Credentials': 'true',
      'Access-Control-Allow-Headers':
        'content-type, accept, authorization, x-actor-kind',
      'Access-Control-Allow-Methods': 'POST, GET, OPTIONS',
    }
    if (url.origin !== api) {
      unexpected.add(url.origin)
      return route.abort()
    }
    if (route.request().method() === 'OPTIONS')
      return route.fulfill({ status: 204, headers })
    if (route.request().headers()['x-edaya-client'] === 'native')
      unexpected.add('native authentication from a browser')
    seen.add(url.pathname)
    switch (url.pathname) {
      case '/auth/edaya/access-token':
        return route.fulfill({
          headers,
          json: {
            accessToken: 'offline.test.only',
            tokenType: 'Bearer',
            expiresAt: new Date(Date.now() + 300000).toISOString(),
          },
        })
      case '/core/platform/me':
        return route.fulfill({
          headers,
          json: {
            kind: 'platform',
            actorId: 'operator',
            subjectId: 'user',
            email: 'operator@edaya.test',
            permissions: [
              'PLATFORM_OPERATIONS_READ',
              'PLATFORM_OPERATIONS_RETRY',
            ],
          },
        })
      case '/core/platform/metrics/attention':
        return route.fulfill({ headers, json: {} })
      case '/core/platform/schools/lookup':
        // Names are optional, and a failed one must not be asked for at once.
        lookups++
        return route.fulfill({ headers, status: 503, json: {} })
      case '/core/platform/operations/list':
        return route.fulfill({
          headers,
          json: { items: retries.length < 2 ? [job] : [] },
        })
      case '/core/platform/operations/retry':
        retries.push(route.request().postDataJSON())
        if (retries.length === 1)
          return route.fulfill({ headers, status: 503, json: {} })
        return route.fulfill({ headers, json: { accepted: true } })
      case '/auth/edaya/session':
        if (signedIn)
          return route.fulfill({
            headers,
            json: {
              session: { id: 'session', userId: 'user' },
              user: { id: 'user', email: 'operator@edaya.test' },
            },
          })
        return route.fulfill({ headers, status: 401, json: {} })
      case '/auth/edaya/terms':
        return route.fulfill({
          headers,
          json: { enforced: false, document: null },
        })
      case '/auth/edaya/methods':
        return route.fulfill({
          headers,
          json: { methods: [{ kind: 'email', available: true }] },
        })
      default:
        unexpected.add(url.pathname)
        return route.abort()
    }
  })
  await page.addInitScript((production) => {
    localStorage.setItem('edaya:environment', production ? 'staging' : 'local')
    localStorage.setItem('edaya-admin-locale', 'en')
  }, !staging)
  // Each full navigation starts Flutter, loads the renderer and constructs
  // the semantics tree. Keep the shorter timeout for subsequent interactions.
  async function boot(path: string, ready: Locator) {
    const started = Date.now()
    try {
      await page.goto(origin + path, { timeout: 60000 })
      await ready.waitFor({ state: 'visible', timeout: 60000 })
      console.log(renderer, path, 'ready in', Date.now() - started, 'ms')
    } catch (error) {
      console.error(renderer, 'startup failed', {
        path: new URL(page.url()).pathname,
        assets: [...runtimeAssets].filter(asset => /\.(wasm|m?js)$/.test(asset)),
        api: [...seen],
        unexpected: [...unexpected],
      })
      throw error
    }
  }
  await boot('/operators', page.getByRole('group', { name: 'Email address' }).getByRole('textbox'))
  assert.equal(new URL(page.url()).pathname, '/login')
  assert.equal(new URL(page.url()).searchParams.get('returnTo'), '/operators')
  assert.equal(await page.getByText(/API/).or(page.getByLabel(/API/)).count(), 0)
  assert.equal(await page.getByRole('button', { name: 'Fill in the test code' }).count(), 0)
  assert.deepEqual(fonts, new Set(expectedFonts))
  await checkStartup(page)
  if (renderer === 'skwasm') {
    assert(runtimeAssets.has('/main.dart.wasm'))
    assert([...runtimeAssets].some(path => /\/skwasm[^/]*\.wasm$/.test(path)))
    assert(!runtimeAssets.has('/main.dart.js'), 'Unexpected CanvasKit fallback')
  } else {
    assert(runtimeAssets.has('/main.dart.js'))
    assert([...runtimeAssets].some(path => path.endsWith('/canvaskit.wasm')))
    assert(!runtimeAssets.has('/main.dart.wasm'), 'Expected JavaScript fallback')
  }
  assert.deepEqual([...unexpected], [])
  assert.deepEqual([...seen].sort(), [
    '/auth/edaya/methods',
    '/auth/edaya/session',
    '/auth/edaya/terms',
  ])
  console.log(
    'PASS offline release sign-in, API origin and test-code restrictions',
  )
  // The real Admin fixture starts without retryable jobs. Exercise the
  // compiled editor against a transient transport failure in isolation.
  signedIn = true
  const row = page.getByRole('button', { name: job.kind }).first()
  await boot('/jobs', row)
  await row.click()
  const panel = page.getByRole('group', { name: job.kind })
  await panel.getByRole('button', { name: 'Retry', exact: true }).click()
  const form = page.getByRole('group', { name: 'Retry job' })
  const reason = form.getByRole('group', { name: 'Reason' }).getByRole('textbox')
  await reason.click()
  // DOM focus arrives before Flutter connects its input listener. Flutter
  // switches autocorrect from off to on when it activates this text field.
  await reason.and(page.locator(':focus[autocorrect="on"]')).fill('Recover local job')
  const submit = form.getByRole('button', { name: 'Retry', exact: true })
  await submit.click()
  const visible = (name: RegExp) =>
    page.getByText(name).or(page.getByLabel(name)).first().waitFor()
  await visible(/server did not answer|could not|unavailable|try again/i)
  await submit.click()
  await visible(/Nothing is stuck/)
  assert(lookups < 5, 'School names were asked for ' + lookups + ' times')
  assert.equal(retries.length, 2)
  assert.deepEqual(retries[0], retries[1])
  assert(retries[0].requestId)
  assert.deepEqual(retries[0], {
    id: job.id,
    schoolId: job.schoolId,
    updatedAt: job.updatedAt,
    reason: 'Recover local job',
    requestId: retries[0].requestId,
  })
  assert.deepEqual([...unexpected], [])
  console.log('PASS offline job retry with a stable request ID after HTTP 503')
  await page.close()
}
try {
  await checkRelease('skwasm')
  await checkRelease('canvaskit')
} finally {
  await browser.close()
}

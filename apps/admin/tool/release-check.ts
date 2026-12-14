// Smoke-test a release bundle offline. Playwright serves every response,
// including HTML and the signed-out account fixture. No API traffic leaves Chromium.
import assert from 'node:assert/strict'
import { resolve } from 'node:path'

import { chromium } from 'playwright'
const staging = process.env.TARGET === 'staging'
const build = process.env.ADMIN_BUILD || resolve(import.meta.dir, '../build/web')
const bundle = await Bun.file(resolve(build, 'main.dart.js')).text()
for (const marker of ['edaya-admin-web', 'edaya-inspect-unmount', 'EDAYA_LEVIT_TOKEN', 'ws://127.0.0.1:19210/ws']) {
  assert(!bundle.includes(marker), 'Inspection code in release bundle')
}
const origin = 'http://127.0.0.1:14176'
const api = staging ? 'https://staging.api-rs.edayaplus.com' : 'https://api-rs.edayaplus.com'
const browser = await chromium.launch({ headless: true })
try {
  const page = await browser.newPage({ serviceWorkers: 'block' })
  page.setDefaultTimeout(12000)
  let signedIn = false
  const job = {
    id: 'example-job',
    schoolId: 'example-school',
    updatedAt: '2026-12-10T08:00:00.000Z',
    kind: 'Example job',
    status: 'failed',
    retryable: true,
    attempts: 1,
  }
  const retries: { requestId: string }[] = []
  const fonts = new Set<string>()
  const seen = new Set<string>()
  const unexpected = new Set<string>()
  await page.route('**/*', async (route) => {
    const url = new URL(route.request().url())
    if (url.origin === origin) {
      if (
        url.pathname.startsWith('/assets/packages/edaya_shared/assets/fonts/')
      ) {
        fonts.add(url.pathname.split('/').at(-1))
      }
      const file = resolve(build, '.' + url.pathname)
      if (!file.startsWith(build + '/')) return route.abort()
      return route.fulfill({
        path: ['/users', '/operations'].includes(url.pathname)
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
    // CanvasKit may try its default Roboto fallback even when the app
    // supplies its own fonts. Keep it offline and check our font assets.
    if (
      url.origin === 'https://fonts.gstatic.com' &&
      url.pathname.endsWith('.woff2')
    ) {
      return route.abort()
    }
    if (url.origin !== api) {
      unexpected.add(url.origin)
      return route.abort()
    }
    if (route.request().method() === 'OPTIONS')
      return route.fulfill({ status: 204, headers })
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
            email: 'operator@edaya.test',
            permissions: [
              'PLATFORM_OPERATIONS_READ',
              'PLATFORM_OPERATIONS_RETRY',
            ],
          },
        })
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
    if (production) localStorage.setItem('edaya:api-target', 'staging')
    localStorage.setItem('edaya-admin-locale', 'en')
  }, !staging)
  await page.goto(origin + '/users')
  await page.getByRole('textbox', { name: 'Email address' }).waitFor()
  assert.equal(new URL(page.url()).pathname, '/login')
  assert.equal(new URL(page.url()).searchParams.get('returnTo'), '/users')
  assert.equal(await page.getByRole('button', { name: 'API settings' }).count(), staging ? 1 : 0)
  assert.equal(await page.getByRole('button', { name: 'Enter test code' }).count(), 0)
  assert(fonts.has('Inter-Regular.ttf') && fonts.has('Poppins-SemiBold.ttf'))
  assert.deepEqual([...unexpected], [])
  assert.deepEqual([...seen].sort(), [
    '/auth/edaya/methods',
    '/auth/edaya/session',
    '/auth/edaya/terms',
  ])
  console.log(
    'PASS offline release sign-in, API origin and disabled developer controls',
  )
  // The real Admin fixture starts without retryable jobs. Exercise the
  // compiled editor against a transient transport failure in isolation.
  signedIn = true
  await page.goto(origin + '/operations?tab=jobs')
  const button = (name: string) =>
    page.getByRole('button', { name, exact: true })
  await button('Retry').click()
  await page.getByRole('textbox', { name: 'Reason' }).click()
  await page.waitForTimeout(180)
  await page.keyboard.insertText('Recover local job')
  await page.waitForTimeout(160)
  await button('Confirm').click()
  const visible = (name: string) =>
    page
      .getByText(name, { exact: true })
      .or(page.getByLabel(name, { exact: true }))
      .first()
      .waitFor()
  await visible('Request failed. Please retry.')
  await button('Confirm').click()
  await visible('No matching records.')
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
} finally {
  await browser.close()
}

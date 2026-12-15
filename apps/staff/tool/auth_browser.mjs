// Run against a disposable Rust demo Worker with TEST_OTP_ACCESS enabled locally.
import assert from 'node:assert/strict'
import { mkdirSync } from 'node:fs'
import { resolve } from 'node:path'
import { chromium } from 'playwright'
import { staffButton } from './browser_controls.mjs'

const origin = 'http://127.0.0.1:14177'
const api = 'http://127.0.0.1:14985'
const build = resolve(import.meta.dir, '../build/auth')
const output = resolve(import.meta.dir, '../../../.ci-evidence/staff/auth')
mkdirSync(output, { recursive: true })
const browser = await chromium.launch()

try {
  const page = await browser.newPage({
    viewport: { width: 1440, height: 960 },
    serviceWorkers: 'block',
  })
  page.setDefaultTimeout(25000)
  const errors = []
  page.on('pageerror', error => errors.push(error.name))
  page.on('console', message => {
    if (/EXCEPTION|overflowed/.test(message.text())) errors.push('Flutter rendering error')
  })
  let unavailable = false
  const requests = []
  await page.route('**/*', async route => {
    const request = route.request()
    const url = new URL(request.url())
    if (url.origin === api) {
      requests.push([request.method(), url.pathname])
      if (unavailable && /\/(terms|methods)$/.test(url.pathname)) return route.abort()
      return route.continue()
    }
    if (url.origin !== origin) return route.abort()
    const file = resolve(build, request.isNavigationRequest() ? 'index.html' : '.' + url.pathname)
    if (!file.startsWith(build + '/')) return route.abort()
    return route.fulfill({ path: file })
  })

  await page.addInitScript(() => localStorage.setItem('edaya-staff-language', location.search.includes('lang=fr')?'fr':'en'))
  const capture = async name => {
    // Let CanvasKit paint the semantics update and finish Material feedback.
    await page.waitForTimeout(450)
    await page.screenshot({ path: resolve(output, name + '.png') })
  }
  const button = name => staffButton(page, name)
  const input = page.getByRole('textbox').first()
  const enter = async text => {
    await input.click()
    await page.waitForTimeout(300)
    await page.keyboard.insertText(text)
  }
  const noDisabledFields = async () => {
    assert.equal(await page.getByRole('textbox', { disabled: true }).count(), 0)
  }

  const text = pattern => page.getByText(pattern).or(page.getByLabel(pattern)).first()
  const visit = async (path, width = 1440) => {
    await page.setViewportSize({ width, height: 840 })
    await page.goto(origin + path)
  }
  await visit('/login?email=discard&otp=discard&stage=code')
  await button('Create an account').waitFor()
  assert.equal(new URL(page.url()).search, '')
  assert.equal(requests.filter(([, path]) => path.endsWith('/terms')).length, 1)
  await noDisabledFields()
  await capture('flutter-login')
  await button('Support').click()
  await page.waitForURL(/\/support$/)
  await text(/Sign in to see your cases/).waitFor()
  await button('Sign in').click()
  await page.waitForURL(/\/login$/)
  await visit('/')
  await page.waitForURL(/\/login$/)
  await button('Create an account').waitFor()
  await enter('a.kone@ecole-ci.edaya.dev')
  await button('Create an account').click()
  await page.waitForURL(/panel=signup/)
  await text(/Register to set up/).waitFor()
  await capture('flutter-signup')
  await button('Sign in').click()
  await page.waitForURL(/panel=signin/)
  await button('Try a demo account').click()
  await text(/Aminata/).waitFor()
  const writes = () => requests.filter(([verb, path]) => verb === 'POST' && !path.endsWith('/session')).length
  assert.equal(writes(), 0)
  await capture('flutter-demo')
  await page.setViewportSize({ width: 320, height: 840 })
  await capture('flutter-demo-narrow')
  await text(/Aminata/).click()
  await button('Choose another account').waitFor()
  await input.waitFor()
  await capture('flutter-demo-selected')
  await button('Choose another account').click()
  await text(/Baptiste/).waitFor()
  assert.equal(writes(), 0)
  await button('Back to sign in').click()
  await button('Create an account').waitFor()
  await visit('/login?portal=teacher', 320)
  await text(/Teacher app/).waitFor()
  await capture('flutter-narrow')
  await visit('/login?portal=guardian')
  await text(/Guardian app/).waitFor()
  await visit('/login?portal=student')
  await text(/student portal/).waitFor()
  await visit('/login?error=INVALID_TOKEN')
  await text(/Invalid verification link/).waitFor()
  unavailable = true
  await visit('/login')
  await text(/Unable to reach/).waitFor()
  await capture('flutter-outage')
  unavailable = false
  await button('Retry loading terms').click()
  await button('Create an account').waitFor()
  await page.emulateMedia({ reducedMotion: 'reduce', colorScheme: 'dark' })
  await visit('/login?portal=teacher&lang=fr', 320)
  await button('Créer un compte').waitFor()
  await capture('flutter-fr-dark')
  await visit('/login/demo?lang=fr', 320)
  await text(/Baptiste/).waitFor()
  await capture('flutter-demo-fr-dark')
  await page.emulateMedia({ reducedMotion: 'no-preference', colorScheme: 'light' })
  await visit('/login')
  await button('Create an account').waitFor()
  await enter('a.kone@ecole-ci.edaya.dev')
  const issued = page.waitForResponse(r => r.url().endsWith('/otp/start') && r.ok())
  await page.keyboard.press('Enter')
  await button('Enter test code').waitFor()
  const { challenge } = await (await issued).json()
  const test = await page.request.post(api + '/auth/edaya/testing/otp', {
    headers: { origin }, data: { challenge },
  })
  const { otp } = await test.json()
  assert.ok(typeof otp === 'string' && otp.length === 6)
  await enter(otp === '000000' ? '000001' : '000000')
  await button('Verify and continue').click()
  await text(/Invalid or expired code/).waitFor()
  await capture('flutter-rejected')
  const code = page.waitForResponse(r => r.url().endsWith('/testing/otp') && r.ok())
  await button('Enter test code').click()
  await code
  await page.waitForTimeout(450)
  await button('Verify and continue').click()
  await button('Students').waitFor()
  await page.reload()
  await button('Students').waitFor()
  await visit('/')
  await page.waitForURL(/\/dashboard$/)
  await button('Students').waitFor()
  await page.context().clearCookies()
  await visit('/login/demo')
  await text(/Aminata/).click()
  await button('Send code').click()
  await button('Enter test code').click()
  await page.waitForTimeout(700)
  await button('Verify and continue').click()
  await button('Students').waitFor()
  assert.deepEqual(errors, [])
  console.log('Staff sign-in and demo journeys passed')
} finally {
  await browser.close()
}

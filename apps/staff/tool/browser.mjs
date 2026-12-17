// Run against a disposable Rust demo Worker with TEST_OTP_ACCESS enabled locally.
import assert from 'node:assert/strict'
import { mkdirSync } from 'node:fs'
import { resolve } from 'node:path'
import { chromium } from 'playwright'
import { staffButton } from './browser_controls.mjs'

const origin = 'http://127.0.0.1:14177'
// Keep the manual preview and its in-memory school data intact during tests.
const isolated = process.argv.includes('--isolated')
const api = isolated ? 'http://127.0.0.1:14985' : 'http://127.0.0.1:14986'
const build = resolve(import.meta.dir, isolated ? '../build/journey' : '../build/web')
const output = resolve(import.meta.dir, '../../../.ci-evidence/staff')
mkdirSync(output, { recursive: true })
const browser = await chromium.launch()

try {
  const page = await browser.newPage({
    viewport: { width: 1440, height: 960 },
    serviceWorkers: 'block',
  })
  page.setDefaultTimeout(isolated ? 60000 : 15000)
  const errors = []
  page.on('pageerror', error => errors.push(error.name))
  page.on('console', message => {
    if (/EXCEPTION|overflowed/.test(message.text())) errors.push('Flutter rendering error')
  })
  await page.route('**/*', async route => {
    const request = route.request()
    const url = new URL(request.url())
    if (url.origin === api) return route.continue()
    if (url.origin !== origin) return route.abort()
    const file = resolve(build, request.isNavigationRequest() ? 'index.html' : '.' + url.pathname)
    if (!file.startsWith(build + '/')) return route.abort()
    return route.fulfill({ path: file })
  })

  await page.addInitScript(() => localStorage.setItem('edaya-staff-language', 'en'))
  const capture = async name => {
    // Let CanvasKit paint the semantics update and finish Material feedback.
    await page.waitForTimeout(450)
    await page.screenshot({ path: resolve(output, name + '.png') })
  }
  const button = name => staffButton(page, name)
  const textOrLabel = pattern => page.getByText(pattern).or(page.getByLabel(pattern)).first()
  const student = textOrLabel(/^Fanta Aka/)
  const guardian = textOrLabel(/^Salimata Aka/)
  const input = page.getByRole('textbox').first()
  const enter = async text => {
    await input.click()
    await page.waitForTimeout(300)
    await page.keyboard.insertText(text)
  }
  const noDisabledFields = async () => {
    assert.equal(await page.getByRole('textbox', { disabled: true }).count(), 0)
  }

  await page.goto(origin + '/login')
  await input.waitFor()
  await capture('login')
  for (const width of [320, 951]) {
    await page.setViewportSize({ width, height: 800 })
    await capture('login-' + width)
  }
  await page.setViewportSize({ width: 1440, height: 960 })
  await input.waitFor()
  await enter('a.kone@ecole-ci.edaya.dev')
  await button('Send code').click()
  const code = page.waitForResponse(res => res.url().endsWith('/testing/otp') && res.status() === 200)
  await button('Enter test code').click()
  await code
  await page.waitForTimeout(500)
  await button('Verify and continue').click()
  await button('Students').waitFor()
  // The actionable metric combines the value and label in its accessible name.
  await textOrLabel(/Attendance today/).waitFor()
  await capture('dashboard')

  await page.setViewportSize({ width: 390, height: 844 })
  await capture('dashboard-compact')
  await page.setViewportSize({ width: 1440, height: 960 })
  await page.goto(origin + '/configuration/school')
  await textOrLabel(/Official contact details/).waitFor()
  await capture('settings')
  await page.setViewportSize({ width: 390, height: 844 })
  await capture('settings-compact')
  await page.setViewportSize({ width: 1440, height: 960 })
  await page.goBack()
  await textOrLabel(/Attendance today/).waitFor()

  const school = page.getByText(/Cocody/).or(page.getByLabel(/Cocody/)).first()
  await school.click()
  const cancel = button('Cancel')
  await cancel.waitFor()
  await noDisabledFields()
  await capture('school')
  await cancel.click()
  await cancel.waitFor({ state: 'hidden' })

  const switchSchool = async (from, to) => {
    const identity = pattern => page.getByText(pattern).or(page.getByLabel(pattern))
    await identity(from).first().click()
    await cancel.waitFor()
    await identity(from).last().click()
    await identity(to).last().click()
    const apply = button('Apply')
    await apply.click()
    await cancel.waitFor({ state: 'hidden' })
    await identity(to).first().waitFor()
    await button('Students').click()
  }
  await switchSchool(/Cocody/, /Central/)
  await page.getByText('No records', { exact: true }).first().waitFor()
  await capture('second-school')
  assert.equal(await student.count(), 0)
  await switchSchool(/Central/, /Cocody/)
  await student.waitFor()
  await textOrLabel(/4ème 1/).waitFor()
  await capture('directory')
  const search = page.getByRole('textbox', { name: 'Search students' })
  await search.click()
  await page.keyboard.insertText('Aka')
  await page.waitForURL(/q=Aka/)
  await student.waitFor()
  await capture('search')
  await button('Filter').click()
  const filters = textOrLabel(/Pending portraits/)
  await filters.waitFor()
  await capture('filters')
  await page.keyboard.press('Escape')
  await filters.waitFor({ state: 'hidden' })
  await page.waitForTimeout(350)

  await student.click()
  await guardian.waitFor()
  await textOrLabel(/2012-03-21/).waitFor()
  await capture('profile')
  assert.match(page.url(), /school\/students\/[^/]+\/profile/)
  await noDisabledFields()
  await guardian.click()
  await page.waitForURL(/school\/guardians\//)
  await page.waitForTimeout(800)
  await capture('guardian')
  await noDisabledFields()
  assert.equal(await filters.isVisible(), false)
  await page.goBack()
  await guardian.waitFor()
  await button('Close').click()
  await page.waitForURL(origin + '/school/students?q=Aka')
  await search.click()
  await page.keyboard.press('ControlOrMeta+a')
  await page.keyboard.press('Backspace')
  await page.waitForURL(origin + '/school/students')
  await student.click()
  await guardian.waitFor()
  await page.keyboard.press('Escape')
  await page.waitForURL(origin + '/school/students')
  await page.setViewportSize({ width: 951, height: 850 })
  await capture('intermediate')

  await page.setViewportSize({ width: 1440, height: 960 })
  for (const label of ['Guardians', 'Staff', 'Teachers']) {
    const loaded = page.waitForResponse(res =>
      res.url().startsWith(api + '/core/directory/' + label.toLowerCase()) && res.status() === 200)
    await button(label).click()
    await loaded
    const inspect = page.getByRole('button', { name: /^View / }).first()
    await inspect.waitFor()
    await capture(label.toLowerCase())
    await noDisabledFields()
    if (label === 'Staff') {
      await page.getByText('Deputy director', { exact: true }).first().waitFor()
    }
    await inspect.click()
    await page.getByText('Email', { exact: true }).first().waitFor()
    await capture(label.toLowerCase() + '-profile')
    await noDisabledFields()
    await button('Close').click()
    await page.waitForURL(origin + '/school/' + label.toLowerCase())
  }
  await page.setViewportSize({ width: 390, height: 844 })
  await capture('compact')
  await page.setViewportSize({ width: 1440, height: 960 })
  await button('Students').click()
  await student.waitFor()
  await button('Language EN').click()
  await page.getByRole('menuitemcheckbox', { name: 'Français' }).click()
  await student.waitFor()
  await capture('students-fr')
  await button('Apparence').click()
  await page.getByLabel(/Sombre/).first().click()
  await capture('dark-fr')
  await page.setViewportSize({ width: 951, height: 844 })
  await capture('intermediate-fr')
  await page.emulateMedia({ reducedMotion: 'reduce' })
  await page.setViewportSize({ width: 320, height: 750 })
  await capture('narrow-fr')
  const compactStudent = page.getByText(/Fanta Aka/).or(page.getByLabel(/Fanta Aka/)).first()
  await compactStudent.click()
  await page.waitForURL(/school\/students\/[^/]+\/profile/)
  await page.getByText(/Salimata Aka/).or(page.getByLabel(/Salimata Aka/)).first().waitFor()
  await capture('narrow-profile-fr')
  await noDisabledFields()
  // The underlying toolbar is visually present but inert to assistive technology
  // until the inspection region closes.
  await button('Fermer').click()
  await page.waitForURL(origin + '/school/students')
  await button('Apparence').waitFor()
  assert.deepEqual(errors, [])
  console.log('Staff browser journey passed')
} finally {
  await browser.close()
}

import assert from 'node:assert/strict'
import { workspace } from './workspace.mjs'

const { page, goto, button, click, label, errors, close } = await workspace()
const search = page.getByRole('textbox', { name: 'Search menu' })
const students = button('Students 30')
const capture = async (name, width = 240) => {
  if (process.env.STAFF_MENU_CAPTURES)
    await page.screenshot({
      path: process.env.STAFF_MENU_CAPTURES + '/' + name + '.png',
      clip: { x: 0, y: 0, width, height: page.viewportSize().height },
    })
}
const loaded = new Set()
const loadDirectory = async (trigger) => {
  const [response] = await Promise.all([
    page.waitForResponse(
      (r) =>
        new URL(r.url()).pathname.endsWith('/core/directory/students') &&
        r.request().method() === 'GET',
      { timeout: 12000 },
    ),
    trigger(),
  ])
  const query = new URL(response.url()).search
  // The Rust API revalidates already loaded pages when a filter is cleared.
  if (response.status() === 304) {
    assert.ok(loaded.has(query))
    assert.ok(await response.request().headerValue('if-none-match'))
  } else {
    assert.equal(response.status(), 200)
    loaded.add(query)
  }
}
const type = async (text) => {
  await page.locator('input:focus').waitFor({ timeout: 5000 })
  await page.waitForTimeout(180)
  await page.keyboard.type(text, { delay: 65 })
  await page.waitForTimeout(150)
  assert.equal(await page.locator('input:focus').inputValue(), text)
}
try {
  await goto('/dashboard')
  await button('Finish grading').waitFor()
  await students.waitFor()
  await capture('expanded')
  await click('School')
  await students.waitFor({ state: 'hidden' })
  await page.reload()
  await button('School').waitFor()
  await button('Finish grading').waitFor()
  assert.equal(await students.count(), 0)
  await capture('folded')

  await page.keyboard.press('ControlOrMeta+k')
  await type('STUDENT')
  await students.waitFor()
  await capture('filter')
  await page.keyboard.press('Escape')
  await button('School').waitFor()
  assert.equal(await students.count(), 0)
  await search.click()
  await type('zzzz')
  await label('No matching links').waitFor()
  await click('Clear menu search')
  await button('School').waitFor()
  await type('students')
  await students.waitFor()
  await button('Dashboard').waitFor({ state: 'hidden', timeout: 4500 })
  await loadDirectory(() => page.keyboard.press('Enter'))
  await page.waitForURL((url) => url.pathname === '/school/students')
  await button('Table actions').waitFor()
  await label('30 records').waitFor()
  await capture('active')
  if (process.env.STAFF_MENU_CAPTURES)
    await page.screenshot({
      path: process.env.STAFF_MENU_CAPTURES + '/directory.png',
      clip: { x: 241, y: 0, width: 1199, height: 350 },
    })
  assert.equal(await button('Search students').count(), 0)
  await click('Filter')
  await label('Pending portraits').waitFor()
  await loadDirectory(() => label('Pending portraits').click())
  await page.waitForURL((url) => url.searchParams.get('photoReview') === 'pending')
  await page.keyboard.press('Escape')
  await loadDirectory(() => click('Reset filters'))
  await page.waitForURL((url) => !url.searchParams.has('photoReview'))
  await label('30 records').waitFor()
  await page.keyboard.press('Escape')
  await click('Table actions')
  await label('Export matching CSV').waitFor()
  // A display-only change must not replace the list with a loading state.
  const displayReads = []
  const track = (request) => {
    if (request.method() === 'GET' && new URL(request.url()).pathname.endsWith('/core/directory/students'))
      displayReads.push(request)
  }
  page.on('request', track)
  await label('List').click()
  await page.waitForURL((url) => url.searchParams.get('view') === 'list')
  await label('30 records').waitFor({ timeout: 8000 })
  await capture('list', 1440)
  await click('Table actions')
  await label('Cards per row · 2').click()
  await page.waitForURL((url) => url.searchParams.get('cardColumns') === '2')
  await label('30 records').waitFor({ timeout: 8000 })
  await click('Table actions')
  await label('Table').click()
  await page.waitForURL((url) => !url.searchParams.has('view'))
  await label('30 records').waitFor({ timeout: 8000 })
  page.off('request', track)
  assert.equal(displayReads.length, 0)
  console.log('Verified List, cards per row and Table preserve the count with no directory reads')
  console.log('Verified one filter, icon reset, count and collection menu')
  console.log('Verified saved fold, keyboard search, reset and Students navigation')

  await page.setViewportSize({ width: 768, height: 900 })
  await click('Search menu')
  await type('dashboard')
  await button('Personal inbox').waitFor({ state: 'hidden', timeout: 4000 })
  await capture('rail', 350)
  await click('Dashboard')
  await page.waitForURL((url) => url.pathname === '/dashboard')
  await search.waitFor({ state: 'hidden' })
  await page.setViewportSize({ width: 390, height: 844 })
  await click('Open navigation menu')
  await search.click()
  await type('students')
  await students.waitFor()
  await capture('drawer', 390)
  await click('Students 30')
  await page.waitForURL((url) => url.pathname === '/school/students')
  await search.waitFor({ state: 'hidden' })
  await label('30 records').waitFor()
  if (process.env.STAFF_MENU_CAPTURES)
    await page.screenshot({
      path: process.env.STAFF_MENU_CAPTURES + '/directory-phone.png',
      clip: { x: 0, y: 0, width: 390, height: 425 },
    })
  console.log('Verified rail and mobile drawer navigation')

  await page.evaluate(() => localStorage.setItem('edaya-staff-appearance', 'dark'))
  await page.addInitScript(() => localStorage.setItem('edaya-staff-language', 'fr'))
  await goto('/dashboard')
  await click('Ouvrir le menu de navigation')
  await page.getByRole('textbox', { name: 'Filtrer le menu' }).click()
  await type('eleves')
  await button('Élèves 30').waitFor()
  await capture('fr-dark', 390)
  await click('Élèves 30')
  await page.waitForURL((url) => url.pathname === '/school/students')
  assert.deepEqual(errors, [])
  console.log('Verified accent-insensitive French menu search on a fresh mobile page')
} catch (error) {
  await capture('failure', 355)
  console.log(errors)
  throw error
} finally {
  await close()
}

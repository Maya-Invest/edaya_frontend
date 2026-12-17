// A route change or window resize can mask a missing watch inside LayoutBuilder.
import assert from 'node:assert/strict'
import { workspace } from './workspace.mjs'

const { page, api, goto, click, button, label, errors, close } = await workspace(14983)
try {
  let catalogs = 0
  page.on('response', (response) => {
    if (
      response.url() === api + '/core/entities/catalog-services/list' &&
      response.request().method() === 'POST' &&
      response.ok()
    ) catalogs++
  })
  await goto('/configuration/structure/classes?gradeLevel=ci-gl-6')
  const withCount = button(/^6ème 1 \d+ Per session$/)
  await withCount.waitFor()
  const classes = page.url()
  for (const row of [button('6ème 1 Per session'), withCount]) {
    await click('Table actions')
    await label('Students').click({ timeout: 10000 })
    await row.waitFor({ timeout: 10000 })
    assert.equal(page.url(), classes)
  }
  console.log('Verified class count column hide and restore')

  await goto('/finance/fees?q=QA%20Lunch')
  await button('Actions for QA Lunch 01').waitFor()
  page.setDefaultTimeout(12000)
  const fees = page.url()
  await page.mouse.move(900, 640)
  await page.mouse.wheel(0, 10000)
  await button('Show more').waitFor()
  assert.equal(await button('Actions for QA Lunch 51').count(), 0)
  await click('Show more')
  await button('Show more').waitFor({ state: 'hidden' })
  await button('Actions for QA Lunch 51').waitFor()
  await button('Actions for QA Lunch 52').waitFor()
  assert.equal(page.url(), fees)
  assert.equal(catalogs, 1)
  assert.deepEqual(errors, [])
  console.log('Verified rows 51 and 52 from a single Rust catalog query')
} catch (error) {
  console.error((await page.locator('body').ariaSnapshot()).slice(-1500))
  throw error
} finally {
  await close()
}

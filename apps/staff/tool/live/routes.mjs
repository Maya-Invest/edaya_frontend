// Read the route and its destination in a fresh Flutter document each time.
// The independent workflow suites create and mutate their own records.
import assert from 'node:assert/strict'
import { workspace } from './workspace.mjs'
import cases from './routes.json'

const { page, api, origin, goto, errors, close } = await workspace()
try {
  const failed = [],
    calls = []
  page.on('response', (r) => {
    if (!r.url().startsWith(api + '/') || r.request().method() === 'OPTIONS') return
    if (r.status() >= 400) failed.push(r.status())
    if (r.ok()) calls.push(new URL(r.url()).pathname)
  })
  for (const [id, [input, expected, marker]] of Object.entries(cases)) {
    if (process.argv.length > 2 && !process.argv.slice(2).includes(id)) continue
    calls.length = 0
    console.log('Checking', id)
    await goto(input)
    await page.waitForURL(origin + expected)
    const until = Date.now() + 35000
    for (;;) {
      const view = await page.locator('body').ariaSnapshot()
      if (view.includes(marker)) break
      assert.ok(Date.now() < until, id + ' missing ' + marker)
      await page.waitForTimeout(250)
    }
    assert.equal(page.url(), origin + expected, id)
    assert.deepEqual(errors, [], id)
    assert.deepEqual(failed, [], id)
    assert.ok(calls.length > 0 || id === 'R123', id + ' did not reach Rust')
    if (process.env.STAFF_ROUTE_CAPTURES)
      await page.screenshot({ path: process.env.STAFF_ROUTE_CAPTURES + '/' + id + '.png' })
    console.log('Passed', id)
  }
} finally {
  await close()
}

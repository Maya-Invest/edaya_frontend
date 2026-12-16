import assert from 'node:assert/strict'
import { randomUUID } from 'node:crypto'
import { featureFields, openStaff } from './staff.mjs'
import { schoolBearerFromPage } from '../../../../../edaya_frontend/apps/webapp/tests/integration/support/playwright-identity.ts'

export async function workspace(port = 14980) {
  const ctx = await openStaff(port)
  const { page, api, origin } = ctx
  const button = (name) =>
    page.getByRole('button', { name, exact: typeof name === 'string' }).first()
  const label = (name) =>
    page
      .getByText(name, { exact: typeof name === 'string' })
      .or(page.getByLabel(name, { exact: typeof name === 'string' }))
      .first()
  const click = async (name) => {
    await button(name).click()
    await page.waitForTimeout(275)
  }
  const field = async (name, text) => {
    const box =
      typeof name === 'number'
        ? featureFields(page).nth(name)
        : page.getByRole('textbox', { name }).first()
    await box.click()
    await page.waitForTimeout(200)
    await page.keyboard.press('ControlOrMeta+a')
    await page.keyboard.insertText(text)
    await page.waitForTimeout(150)
  }
  const received = async (suffix, fn) => {
    const [response] = await Promise.all([
      page.waitForResponse(
        (r) => r.request().method() !== 'OPTIONS' && r.url() === api + '/core/' + suffix,
      ),
      fn(),
    ])
    if (!response.ok())
      throw Error(
        suffix +
          ' HTTP ' +
          response.status() +
          ' ' +
          (await response.json().catch(() => ({}))).code,
      )
    return response
  }
  const schoolId = 'sch-edaya-ci-cocody',
    academicYearId = '2025-ci'
  const request = async (path, data, method = data === undefined ? 'GET' : 'POST') => {
    const token = await schoolBearerFromPage(page, origin, api, api)
    assert.ok(token)
    const headers = {
      origin,
      authorization: 'Bearer ' + token,
      'X-School-Id': schoolId,
      'X-Academic-Year-Id': academicYearId,
      'X-Actor-Kind': 'staff',
      'X-Actor-Id': 'ci-st8',
    }
    const res = await page.request.fetch(api + '/core/' + path, {
      method,
      headers,
      data,
      maxRedirects: 0,
    })
    if (!res.ok())
      throw Error(path + ' HTTP ' + res.status() + ' ' + (await res.json().catch(() => ({}))).code)
    return res.status() === 204 ? null : res.json()
  }
  const list = async (type, filter) =>
    (await request('entities/' + type + '/list', filter)).map((row) => ({ ...row.data, ...row }))
  return { ...ctx, schoolId, academicYearId, button, label, click, field, received, request, list }
}

async function years({ page, received, click, label, goto }) {
  const key = 'queries/get-staff-shell-supplement'
  const load = async (year, action) => {
    const r = await received(key, action)
    assert.equal(r.request().headers()['x-academic-year-id'], year)
  }
  const change = async (name, year) => {
    await label(/Cocody/).click()
    await page.getByRole('radio', { name }).click()
    await load(year, () => click('Apply'))
    await load(year, () => page.reload())
    await label(/Cocody/).waitFor()
    await label(name).waitFor()
  }
  await load('2025-ci', () => goto('/dashboard'))
  await change(/QA Previous/, 'qa-previous')
  await change(/2026 — 2027/, '2025-ci')
}

async function dashboard({ page, label, button, goto, origin }) {
  await goto('/dashboard')
  const paths = [
    [/Attendance today$/, '/classes/ci-6b/attendance'],
    ['Review overdue fees', '/finance/billing'],
    ['Prepare reports', '/configuration/structure/details'],
    ['Finish grading', '/classes/ci-6a/evaluations'],
    [/^6ème 2 Attendance/, '/classes/ci-6b/students'],
    [/Open incidents$/, '/school/events'],
    [/^30 Students$/, '/school/students'],
    ['Coming up', '/school/calendar'],
  ]
  for (const [name, path] of paths) {
    await button('Finish grading').waitFor()
    const target = name === 'Coming up' ? label(name) : button(name)
    await target.click()
    await page.waitForURL((url) => url.pathname === path)
    await page.waitForTimeout(550)
    assert.equal(new URL(page.url()).pathname, path)
    console.log('Opened', path)
    await page.goBack()
    await page.waitForURL(origin + '/dashboard')
  }
}

// Use real menu actions and Flutter's own browser entries. A direct goto
// between steps would conceal duplicate editor and inspection entries.
async function inspection({ page, goto, button, click, field, origin }) {
  await goto('/dashboard')
  await click(/^30 Students$/)
  const list = origin + '/school/students'
  await page.waitForURL(list)
  const action = button(/^Actions for /)
  await action.click()
  await page.getByRole('menuitem', { name: 'View profile', exact: true }).click()
  await button('Profile actions').waitFor()
  const record = page.url()
  assert.match(record, /\/students\/[^/]+\/profile/)
  await click('Profile actions')
  await page.getByRole('menuitem', { name: 'Edit profile', exact: true }).click()
  await button('Cancel').waitFor()
  assert.equal(new URL(page.url()).searchParams.get('modal'), 'edit-profile')
  await click('Cancel')
  await page.waitForURL(record)
  await click('Close')
  await page.waitForURL(list)
  await action.waitFor()
  await page.goBack()
  await page.waitForURL(origin + '/dashboard')
  await button(/^30 Students$/).waitFor()
  await page.goForward()
  await page.waitForURL(list)
  await action.waitFor()

  await action.click()
  await page.getByRole('menuitem', { name: 'View profile', exact: true }).click()
  await page.waitForURL(record)
  await click('Profile actions')
  await page.getByRole('menuitem', { name: 'Edit profile', exact: true }).click()
  await field('First name', 'Unsaved')
  const editor = page.url()
  await page.keyboard.press('Escape')
  await click('Keep editing')
  assert.equal(page.url(), editor)
  await click('Cancel')
  await click('Discard')
  await page.waitForURL(record)
  const guardian = button(/Mère · /)
  await guardian.click()
  await page.waitForURL((url) => url.pathname.startsWith('/school/guardians/'))
  await click(/^Back\b/)
  await page.waitForURL(record)
  await guardian.click()
  await page.waitForURL((url) => url.pathname.startsWith('/school/guardians/'))
  await click(/^Close\b/)
  await page.waitForURL(list)
  await action.waitFor()
  await page.goBack()
  await page.waitForURL(origin + '/dashboard')
  await button(/^30 Students$/).waitFor()
}

async function ownership({ page, request, received, button, goto, field, label, click }) {
  const route = '/school/administration?tab=ownership'
  const prefix = 'school-administration/ownership/'
  const records = async () => (await request(prefix + 'list', {})).items
  assert.ok(!(await records()).some((row) => row.status === 'pending'), 'Requires a clean fixture')
  const email = 'owner-' + randomUUID().slice(0, 8) + '@handoff.test'
  await goto(route)
  await click('Invite a new owner')
  await field(0, email)
  await received(prefix + 'start', () => click('Send invitation'))
  const check = async (state) => {
    const row = (await records()).find((r) => r.email === email)
    assert.equal(row.status, state)
    return row
  }
  const original = await check('pending')
  for (const action of ['Resend', 'Revoke']) {
    await click(action)
    await label(action + ' invitation?').waitFor()
    await received(prefix + 'act', () =>
      page.getByRole('button', { name: action, exact: true }).last().click(),
    )
    const row = await check(action === 'Resend' ? 'pending' : 'revoked')
    assert.equal(row.id, original.id)
    assert.notEqual(row.revision, original.revision)
    await page.reload()
  }
  await button('Invite a new owner').waitFor()
  await label(/Revoked/).waitFor()
  assert.equal(await button('Resend').count(), 0)
}

export async function run(tests) {
  const ctx = await workspace()
  let key
  try {
    for (key of process.argv.slice(2).length ? process.argv.slice(2) : Object.keys(tests)) {
      console.log('Checking', key)
      await tests[key](ctx)
      assert.deepEqual(ctx.errors, [])
      console.log('Passed', key)
    }
  } catch (error) {
    console.error(
      'Failed',
      key,
      error.name,
      error.message.split('\n')[0],
      new URL(ctx.page.url()).pathname,
    )
    process.exitCode = 1
  } finally {
    await ctx.close()
  }
}
if (import.meta.main) await run({ years, dashboard, inspection, ownership })

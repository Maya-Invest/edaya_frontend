// Requires the isolated recovery seed, which contains a failed automatic fee
// run and a separate QA guardian and pupil.
import assert from 'node:assert/strict'
import { randomUUID } from 'node:crypto'
import { resolve } from 'node:path'
import { openStaff } from './staff.mjs'
import { run } from './workspace.mjs'
import { legacySupport } from './legacy_support.mjs'
const { schoolBearerFromPage } = await legacySupport('playwright-identity')

async function billing({ page, request, click, label, received, goto }) {
  const fee = 'qa-fee'
  const runs = async () =>
    (await request('commands/get-fee-auto-billing', { catalogServiceId: fee })).runs
  const original = (await runs()).find((row) => row.status === 'failed')
  assert.ok(original, 'Missing failed billing fixture')
  await goto('/finance/fees/' + fee)
  await click('Retry')
  await label(/Retry billing for students/).waitFor()
  const response = await received('commands/retry-auto-billing', () => click('Retry'))
  const payload = response.request().postDataJSON()
  assert.equal(payload.runId, original.id)
  for (let i = 0; i < 35; i++) {
    const row = (await runs()).find((r) => r.id === original.id)
    if (row.status === 'completed') {
      assert.ok(row.createdCount > 0)
      assert.equal((await request('commands/retry-auto-billing', payload)).id, row.id)
      const matching = (await runs()).filter((r) => r.id === original.id)
      assert.equal(matching.length, 1)
      assert.equal(matching[0].createdCount, row.createdCount)
      console.log('Created', row.createdCount, 'skipped', row.skippedCount)
      return
    }
    assert.notEqual(row.status, 'failed')
    await page.waitForTimeout(750)
  }
  throw Error('Billing run did not finish')
}

async function portrait({
  api,
  origin,
  schoolId,
  academicYearId,
  list,
  goto,
  click,
  field,
  label,
  received,
}) {
  const studentId = 'qa-photo-pupil'
  const guardian = await openStaff(14980, { email: 'qa-photo@family.test' })
  try {
    const token = await schoolBearerFromPage(guardian.page, origin, api, api)
    const headers = {
      origin,
      authorization: 'Bearer ' + token,
      'X-School-Id': schoolId,
      'X-Actor-Kind': 'guardian',
      'X-Actor-Id': 'qa-photo-guardian',
      'X-Academic-Year-Id': academicYearId,
    }
    const send = async (path, data) => {
      const res = await guardian.page.request.fetch(api + '/core/' + path, {
        headers,
        data,
        method: data ? 'POST' : 'GET',
        maxRedirects: 0,
      })
      if (!res.ok())
        throw Error(
          path + ' HTTP ' + res.status() + ' ' + (await res.json().catch(() => ({}))).code,
        )
      return res.json()
    }
    const seed = await Bun.file(
      resolve(
        process.env.EDAYA_RUST_ROOT || resolve(import.meta.dir, '../../../../../edaya_backend'),
        'testing/backend/fixtures/demo.json',
      ),
    ).json()
    const buffer = Buffer.from(seed.portrait, 'base64')
    const image = {
      ownerKind: 'student',
      ownerId: studentId,
      fileName: 'profile.jpg',
      mimeType: 'image/jpeg',
      sizeBytes: buffer.length,
    }
    const ticket = await send('commands/create-profile-photo-upload', image)
    const url = new URL(ticket.uploadUrl, api)
    assert.equal(url.origin, api)
    const put = await guardian.page.request.put(url.href, {
      headers: { 'content-type': image.mimeType },
      data: buffer,
      maxRedirects: 0,
    })
    assert.ok(put.ok())
    await send('commands/complete-profile-photo-upload', {
      ...image,
      id: ticket.attachmentId,
      schoolId,
      storageKey: ticket.storageKey,
      status: 'ready',
    })
    await send('commands/submit-student-photo', {
      studentId,
      attachmentId: ticket.attachmentId,
      requestId: randomUUID(),
    })
    const row = (await list('student-photo-submissions', { studentId, status: 'pending' })).find(
      (r) => r.attachmentId === ticket.attachmentId,
    )
    assert.ok(row)
    await goto(
      '/school/students/' + studentId + '/profile?modal=review-photo&modalTarget=' + row.id,
    )
    await click(/Decision Approve/)
    await label('Reject').click()
    const reason = 'QA portrait needs a larger image'
    await field('Rejection reason', reason)
    await received('commands/review-student-photo', () => click('Save'))
    const decision = await send(
      'guardian/child/photo?' + new URLSearchParams({ studentId, academicYearId }),
    )
    assert.ok(JSON.stringify(decision).includes(reason))
    assert.equal(
      (await list('student-photo-submissions', { studentId, status: 'pending' })).length,
      0,
    )
  } finally {
    await guardian.close()
  }
}
await run({ billing, portrait })

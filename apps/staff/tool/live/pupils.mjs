import assert from 'node:assert/strict'
import { randomUUID } from 'node:crypto'
import { resolve } from 'node:path'
import { run, workspace } from './workspace.mjs'

async function enroll({ request, schoolId }, lastName = 'Synthetic') {
  const id = randomUUID(),
    suffix = id.slice(0, 8),
    firstName = 'Trial' + suffix
  await request('commands/register-student', {
    id,
    schoolId,
    requestId: id,
    firstName,
    lastName,
    sendAccountInvitation: false,
  })
  await request('commands/enroll-student', {
    id: 'enr-' + id,
    studentId: id,
    classGroupId: 'ci-6a',
    enrolledAt: '2026-09-15',
    createdAt: new Date().toISOString(),
  })
  const profile = '/school/students/' + id + '/profile'
  return { id, suffix, firstName, profile }
}

async function intake(ctx) {
  const { request, page, academicYearId, label, click, goto, received } = ctx
  const { id, profile, firstName } = await enroll(ctx)
  const read = () =>
    request('queries/get-student-subject-enrollments', { studentId: id, academicYearId })
  const member = async (classGroupId) =>
    (
      await request(
        'directory/class-roster/member-ids?' + new URLSearchParams({ classGroupId, q: firstName }),
      )
    ).studentIds.includes(id)
  const previous = await read()
  assert.ok(previous.offerings.some((o) => o.id === 'ci-cs-6a-eps' && o.isOptional && o.isOffered))
  assert.ok(await member('ci-6a'))
  await goto('/school/students/' + id + '/enrollments?modal=subject-selection&modalTarget=ci-6a')
  await page.getByRole('checkbox', { name: 'Full year' }).first().click()
  await received('commands/manage-student-subject-enrollments', () => click('Save'))
  const chosen = await read()
  assert.ok(
    chosen.enrollments.some((e) => e.classSubjectId === 'ci-cs-6a-eps' && e.scope === 'annual'),
  )
  console.log('Confirmed optional subject')
  await goto('/classes/ci-6a/students/' + id + '/profile?modal=change-class')
  await click(/New class/)
  await label('6ème 2').click()
  await received('commands/transfer-student', () => click('Save'))
  const after = await read()
  assert.ok(after.placements.some((e) => e.classGroupId === 'ci-6b' && e.status === 'active'))
  assert.ok(after.placements.some((e) => e.classGroupId === 'ci-6a' && e.status !== 'active'))
  assert.ok(
    after.enrollments.some((e) => e.classSubjectId === 'ci-cs-6b-eps' && e.scope === 'annual'),
  )
  assert.ok(!(await member('ci-6a')) && (await member('ci-6b')))
  await goto('/classes/ci-6b/students/' + id + '/enrollments')
  await label(new RegExp(firstName)).waitFor()
  await label(/6ème 2/).waitFor()
  await goto('/classes/ci-6b/teaching/ci-cs-6b-eps/students')
  await label(new RegExp(firstName)).waitFor()
}

async function publishPhoto({ page, request, goto, received, click }, { id, profile }) {
  await goto(profile)
  const [chooser] = await Promise.all([page.waitForEvent('filechooser'), click('Photo')])
  await chooser.setFiles(resolve(import.meta.dir, '../../web/favicon.png'))
  await received('commands/publish-student-photo', () => click('Save photo'))
  const current = await request('queries/get-student-profile', { studentId: id })
  assert.ok(current.profile.student.photoAttachmentId || current.profile.student.photoUrl)
  console.log('Published a synthetic portrait')
}

async function cards(ctx) {
  const { page, goto, label, click, received } = ctx
  const name = 'Roster' + randomUUID().slice(0, 7)
  const first = await enroll(ctx, name)
  const second = await enroll(ctx, name)
  await publishPhoto(ctx, first)
  await goto('/classes/ci-6a/students?q=' + name)
  await label(new RegExp(second.firstName)).waitFor()
  let rosters = 0
  page.on('request', (request) => {
    if (
      request.method() === 'POST' &&
      request.url().endsWith('/commands/request-document-issuance')
    )
      rosters++
  })
  const issue = async () => {
    await click('Table actions')
    return received('commands/request-document-issuance-batch', () => label('Roster and ID cards').click())
  }
  const initial = await issue()
  const { items } = await initial.json()
  assert.equal(items.length, 2)
  const issued = items.find((r) => r.sourceId === first.id)
  assert.ok(issued?.issuanceId)
  assert.ok(!items.find((r) => r.sourceId === second.id)?.issuanceId)
  await label(/1 cards failed/).waitFor()
  // Fix the missing portrait from another session, keeping the original batch open.
  const editor = await workspace()
  try {
    await publishPhoto(editor, second)
    assert.deepEqual(editor.errors, [])
  } finally {
    await editor.close()
  }
  const retry = await issue()
  assert.deepEqual(
    retry
      .request()
      .postDataJSON()
      .items.map((r) => r.sourceId),
    [second.id],
  )
  const [recovered] = (await retry.json()).items
  assert.ok(recovered.issuanceId)
  assert.equal(rosters, 1)
  await checkCard(ctx, first.id, issued)
  await checkCard(ctx, second.id, recovered)
}

async function checkCard({ page, request, academicYearId }, id, issued) {
  for (let i = 0; i < 30; i++) {
    const data = await request('queries/list-document-issuances', { studentId: id, academicYearId })
    const row = (data.items ?? data).find((r) => r.id === issued.issuanceId)
    assert.equal(row?.templateKey, 'student-id-card.v1')
    if (row.status === 'ready') return
    assert.notEqual(row.status, 'failed')
    await page.waitForTimeout(1000)
  }
  throw Error('Missing rendered card')
}
async function profile(ctx) {
  const { page, goto, click, field, request, list, received, label } = ctx
  const { id, suffix, profile } = await enroll(ctx)
  const get = async () =>
    (await request('queries/get-student-profile', { studentId: id })).profile.student
  const edit = async (key) => goto(profile + '?modal=' + key)
  const save = async (action) => received('commands/' + action, () => click('Save'))
  await edit('correct-identifier')
  await field('New identifier', 'QA-' + suffix)
  await save('correct-human-identifier')
  assert.equal((await get()).identifier, 'QA-' + suffix.toUpperCase())
  await goto('/classes/ci-6a/students/' + id + '/profile?modal=edit-health')
  await field('Allergies', 'QA synthetic text')
  await save('upsert-student-health-profile')
  const rows = await list('student-health-profiles', { studentId: id })
  assert.equal(rows[0]?.allergies, 'QA synthetic text')
  console.log('Identifier and health confirmed')
  await edit('link-guardian')
  await click(/^Guardian$/)
  await label(/Salimata Aka/)
    .first()
    .click()
  await save('link-guardian-to-student')
  const links = () => list('guardian-links', { studentId: id })
  const [rel] = await links()
  assert.ok(rel?.guardianId)
  await goto(profile + '?modal=guardian-relationship&modalTarget=' + rel.guardianId)
  await page.getByRole('checkbox', { name: 'Authorized pickup' }).click()
  await save('update-guardian-student-link')
  const updated = await links()
  assert.equal(updated.length, 1)
  assert.equal(updated[0].canPickup, !rel.canPickup)
  console.log('Relationship confirmed')
  await edit('change-status')
  await click(/Status Active/)
  await label('Inactive').click()
  await save('update-student-status')
  assert.equal((await get()).status, 'inactive')
}
await run({ intake, cards, profile })

import assert from 'node:assert/strict'
import { randomUUID } from 'node:crypto'
import { run } from './workspace.mjs'

async function calendar({
  page,
  list,
  goto,
  field,
  schoolId,
  academicYearId,
  click,
  label,
  button,
}) {
  const title = 'QA Calendar ' + randomUUID().slice(0, 8)
  const route = '/school/calendar?modal='
  const read = async () =>
    (await list('calendar-events', { schoolId, academicYearId })).filter((r) =>
      r.title.startsWith(title),
    )
  const check = async (action, target) => {
    await click(action)
    await button('New event').waitFor()
    const rows = await read()
    assert.equal(rows.length, target ? 2 : 0)
    if (target) {
      assert.deepEqual(rows.map((r) => r.scopeId).sort(), ['ci-6a', 'ci-6b'])
      assert.ok(rows.every((r) => r.title === target && r.scopeKind === 'class_group'))
    }
    return rows
  }
  await goto(route + 'create')
  await field('Title', title)
  const select = (name) => page.getByRole('checkbox', { name, exact: true }).click()
  await select('Ceremony')
  await select('Limit to selected classes')
  await select('6ème 1')
  await select('6ème 2')
  const rows = await check('Save', title)
  const suffix = '&modalTarget=' + rows[0].id
  await goto(route + 'edit' + suffix)
  await field('Title', title + ' updated')
  const saved = await check('Save', title + ' updated')
  assert.deepEqual(saved.map((r) => r.id).sort(), rows.map((r) => r.id).sort())
  await goto(route + 'delete' + suffix)
  await check('Delete', null)
}

async function access({
  page,
  request,
  list,
  received,
  schoolId,
  academicYearId,
  goto,
  field,
  click,
  label,
}) {
  const id = randomUUID(),
    lastName = 'Member' + id.slice(0, 7)
  const classGroupId = 'ci-6a'
  const read = async () =>
    (await list('staff-assignments', { classGroupId, academicYearId })).filter(
      (r) => r.staffId === id,
    )
  await request('commands/register-staff-member', {
    id,
    requestId: id,
    accountKind: 'human',
    firstName: 'QA',
    lastName,
    profileRole: 'secretary',
    email: null,
    phone: null,
    isActive: true,
    serviceElevated: false,
    schoolId,
    sendAccountInvitation: false,
  })
  const route = '/configuration/structure/classes/' + classGroupId + '/assignments?modal='
  await goto(route + 'form')
  await click(/Staff member/)
  await label(new RegExp(lastName)).click()
  await field('Responsibility', 'QA roster reader')
  await page.getByRole('checkbox', { name: 'View class rosters' }).click()
  await received('commands/assign-staff', () => click('Save'))
  const assignments = await read()
  assert.equal(assignments.length, 1)
  assert.deepEqual(assignments[0].permissions, ['CLASS_READ'])
  await goto(route + 'delete-assignment&modalTarget=' + assignments[0].id)
  await received('commands/remove-staff-assignment', () => click('Remove'))
  assert.equal((await read()).length, 0)
}
await run({ calendar, access })

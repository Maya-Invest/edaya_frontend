import assert from 'node:assert/strict'
import { randomUUID } from 'node:crypto'
import { run } from './workspace.mjs'

async function chapters({ page, goto, field, label, click, button, received, list }) {
  const subjectId = 'ci-subj-fr'
  const route = '/classes/ci-6a/teaching/ci-cs-6a-fr/progression'
  const chapter = 'QA chapter ' + randomUUID().slice(0, 7)
  const read = async () =>
    (await list('subject-matters', { subjectId })).filter((r) => r.name.startsWith(chapter))
  const save = () => received('commands/configure-subject-matter', () => click('Save'))
  await goto(route)
  await click('Add chapter')
  await field(/^Name$/, chapter)
  await field('Order', '76')
  await field('Progress weight', '1')
  await field('Estimated hours', '2')
  await save()
  const [row] = await read()
  assert.equal(row?.name, chapter)
  assert.equal(row.subjectId, subjectId)
  console.log('Chapter created')
  const reopen = async (name, action) => {
    await goto(route)
    await click('Catalog · ' + name)
    await label(action).click()
  }
  await reopen(chapter, 'Edit chapter')
  await field(/^Name$/, chapter + ' revised')
  await save()
  const [after] = await read()
  assert.equal(after.id, row.id)
  assert.equal(after.name, chapter + ' revised')
  console.log('Chapter updated')
  await reopen(after.name, 'Remove from catalog')
  await received('commands/remove-subject-matter', () => click('Delete'))
  assert.equal((await read()).length, 0)
  await goto(route)
  await button('Add chapter').waitFor()
  assert.equal(await page.getByText(new RegExp(chapter)).count(), 0)
}
async function impact({
  schoolId,
  academicYearId,
  request,
  list,
  field,
  label,
  goto,
  click,
  received,
}) {
  const staffId = randomUUID(),
    profileId = randomUUID()
  const cmd = (key, data) => request('commands/' + key, data)
  await cmd('register-staff-member', {
    id: staffId,
    requestId: staffId,
    accountKind: 'human',
    firstName: 'QA',
    lastName: 'Impact',
    profileRole: 'secretary',
    email: null,
    phone: null,
    isActive: true,
    serviceElevated: false,
    schoolId,
    sendAccountInvitation: false,
  })
  const profile = {
    id: profileId,
    schoolId,
    name: 'Audit ' + profileId.slice(0, 6),
    shortName: 'T' + profileId.slice(0, 4),
    permissions: ['CLASS_READ'],
  }
  await cmd('configure-permission-profile', profile)
  const scopes = [{ kind: 'class_group', classGroupId: 'ci-6a' }]
  await cmd('apply-staff-permission-profile', {
    staffId,
    profileId,
    academicYearId,
    useDefaultScopes: false,
    customScopes: scopes,
  })
  const current = async () =>
    (await list('staff-permission-profiles', { schoolId })).find((r) => r.id === profileId)
  await goto('/configuration/permission-profiles/' + profileId)
  await label(/Staff · 1/).waitFor()
  await click('Edit')
  await field('Filter', 'View student dossiers')
  await label(/View student dossiers/).click()
  const target = 'commands/configure-permission-profile'
  const preview = await received(target, () => click('Review impact'))
  assert.equal(preview.request().postDataJSON().previewOnly, true)
  const [added] = (await preview.json()).resolution.changes
  assert.equal(added.staffId, staffId)
  assert.equal(added.permission, 'STUDENT_READ')
  assert.deepEqual(added.afterScopes, scopes)
  assert.deepEqual((await current()).permissions, profile.permissions)
  await label(/QA Impact/).waitFor()
  await label(/6ème 1/).waitFor()
  console.log('Nonempty scope preview verified without mutation')
  const save = await received(target, () => click('Save'))
  assert.ok(!save.request().postDataJSON().previewOnly)
  assert.deepEqual((await current()).permissions.sort(), ['CLASS_READ', 'STUDENT_READ'])
  await goto('/school/staff/' + staffId + '/permissions')
  await click(profile.name)
  await label(/View student dossiers/).waitFor()
  await label(/6ème 1/).waitFor()
}
await run({ chapters, impact })

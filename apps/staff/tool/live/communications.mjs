import assert from 'node:assert/strict'
import { randomUUID } from 'node:crypto'
import { workspace } from './workspace.mjs'
import { openStaff } from './staff.mjs'
import { schoolBearerFromPage } from '../../../../../edaya_frontend/apps/webapp/tests/integration/support/playwright-identity.ts'

const school = await workspace(14982)
const {
  page,
  api,
  origin,
  schoolId,
  academicYearId,
  request,
  label,
  click,
  button,
  field,
  received,
  goto,
} = school
const command = (path, data) => request('commands/' + path, { requestId: randomUUID(), ...data })
async function family(index, path, data) {
  const guardianId = 'qa-reviewer-' + index
  const guardian = await openStaff(14982, { email: 'qa-review-' + index + '@family.test' })
  try {
    const token = await schoolBearerFromPage(guardian.page, origin, api, api)
    const res = await guardian.page.request.post(api + '/core/commands/' + path, {
      headers: {
        origin,
        authorization: 'Bearer ' + token,
        'X-Actor-Kind': 'guardian',
        'X-Actor-Id': guardianId,
        'X-School-Id': schoolId,
        'X-Academic-Year-Id': academicYearId,
      },
      data: { requestId: randomUUID(), ...data },
      maxRedirects: 0,
    })
    const result = await res.json()
    assert.equal(res.status(), 200, path + ' ' + result.code)
    return result
  } finally {
    await guardian.close()
  }
}
async function messages() {
  const id = randomUUID()
  await request('commands/create-announcement', {
    schoolId,
    id,
    title: 'QA staff draft',
    content: 'Private synthetic notice',
  })
  await goto('/school/announcements/' + id)
  await label(/QA staff draft/).waitFor()
  await click('Announcement actions')
  await label('Edit').waitFor()
  await page.reload()
  await label(/Private synthetic notice/).waitFor()
  console.log('Announcement reloaded')
  const thread = await family(1, 'start-conversation', {
    destination: 'school',
    studentId: 'qa-family-1',
    subject: 'QA course dates',
    body: 'Which day?',
  })
  await goto('/school/messages/' + thread.id)
  await label(/Which day/).waitFor()
  await click('Reply')
  await field('Your reply', 'Our QA course begins Thursday')
  await received('commands/reply-conversation', () => click('Send'))
  await label(/Our QA course begins Thursday/).waitFor()
  await received('commands/resolve-conversation', () => click('Mark resolved'))
  await page.reload()
  await label(/Our QA course begins Thursday/).waitFor()
  await label(/Resolved/).waitFor()
  assert.equal(await button('Mark resolved').count(), 0)
  console.log('Guardian thread resolved')
}
async function feedback() {
  const id = randomUUID(),
    templateId = randomUUID()
  const url = '/school/family-feedback/' + id
  await command('create-family-feedback-template', {
    id: templateId,
    title: 'QA learning experience',
    allowComment: true,
    questions: [{ id: 'clarity', order: 1, label: 'Clarity' }],
  })
  await command('create-family-feedback-campaign', {
    id,
    title: 'QA lesson feedback',
    templateId,
    academicYearId,
    academicPeriodId: 'ci-2025-t1',
    classGroupIds: ['qa-family'],
  })
  const started = await command('open-family-feedback-campaign', { id })
  assert.equal(started.eligibleSlotCount, 10)
  const campaign = () => request('queries/get-family-feedback-campaign', { id })
  const [target] = (await campaign()).targets
  assert.equal(target.teacherId, 'ci-t1')
  console.log('Feedback open')
  const privateText = 'QA private response'
  for (let i = 1; i <= 10; i++) {
    const receipt = await family(i, 'submit-family-feedback-response', {
      campaignId: id,
      targetId: target.id,
      studentId: 'qa-family-' + i,
      answers: { clarity: 4 },
      comment: privateText + ' ' + i,
    })
    assert.equal(receipt.alreadyCompleted, false)
  }
  console.log('Ten independent responses')
  await command('close-family-feedback-campaign', { id })
  const raw = await request('queries/list-family-feedback-comments', {
    campaignId: id,
    targetId: target.id,
  })
  assert.equal(raw.comments.length, 10)
  for (const row of raw.comments) assert.ok(!row.studentId && !row.guardianId)
  await goto(url + '/moderation')
  await label(/QA private response/).waitFor()
  const theme = 'Families appreciated worked examples'
  await goto(url + '/moderation?modal=theme')
  await field('Themes', theme)
  await received('commands/save-family-feedback-theme-draft', () => click('Save'))
  assert.equal((await campaign()).targets[0].themeDraft, theme)
  await command('publish-family-feedback-campaign', { id })
  const summary = await request('queries/get-family-feedback-aggregate-review', { campaignId: id })
  const [result] = summary.targets
  assert.equal(result.overallSuppressed, false)
  assert.equal(result.questions[0].nScored, 10)
  assert.equal(result.questions[0].distribution['4'], 10)
  assert.ok(!JSON.stringify(summary).includes(privateText))
  for (const path of [url + '/results', '/school/teachers/ci-t1/family-feedback']) {
    await goto(path)
    await label(new RegExp(theme)).waitFor()
    assert.ok(!(await page.locator('body').ariaSnapshot()).includes(privateText))
    console.log('Verified published summary', path.split('/').at(-1))
  }
}
const tests = { feedback, messages }
try {
  for (const key of process.argv.length > 2 ? process.argv.slice(2) : Object.keys(tests)) {
    console.log('Checking', key)
    await tests[key]()
    assert.deepEqual(school.errors, [])
    console.log('Passed', key)
  }
} catch (e) {
  console.error(
    e.name,
    e.message.split('\n')[0],
    e.stack?.split('\n').find((l) => l.includes('communications.mjs')),
  )
  process.exitCode = 1
} finally {
  await school.close()
}

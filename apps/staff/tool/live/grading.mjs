// Run via python3 tool/live/replay.py grading.
// All writes go through the rendered Flutter app. The authenticated reads
// verify persistence independently of UI state. This suite needs a fresh seed.
import { resolve } from 'node:path'
import { openStaff } from './staff.mjs'
import assert from 'node:assert/strict'
import { readFile, mkdir } from 'node:fs/promises'

const lab = '/classes/grading-lab',
  base = lab + '/evaluations'
const t1 = 'ci-2025-t1',
  t2 = 'ci-2025-t2',
  annual = 'lab-annual'
const pupil = (parent) => parent + '/students/lab-1'
const port = 14982
const session = await openStaff(port)
const { page, goto, origin, api } = session
const evidence = resolve(import.meta.dir, '../../../../.ci-evidence/staff/J10')
async function capture(name, p = page) {
  await mkdir(evidence, { recursive: true })
  await p.waitForTimeout(300)
  await p.screenshot({ path: resolve(evidence, 'rust-' + name + '.png') })
}
const button = (name, p = page) =>
  p.getByRole('button', { name, exact: true }).first()
const fields = (name) => page.getByRole('textbox', { name, exact: true })
const tree = (p = page) => p.locator('body').ariaSnapshot()
async function visible(pattern, p = page) {
  const deadline = Date.now() + 30000
  while (Date.now() < deadline) {
    const text = await tree(p)
    if (pattern.test(text)) return text
    await p.waitForTimeout(120)
  }
  throw Error('Missing UI state ' + pattern)
}
async function click(locator) {
  const el = typeof locator === 'string' ? button(locator) : locator
  await el.click()
  await el.page().waitForTimeout(300)
}
async function write(name, value, index = 0) {
  await click(fields(name).nth(index))
  await page.keyboard.press('ControlOrMeta+a')
  await page.keyboard.insertText(value)
  await page.waitForTimeout(130)
}
async function command(name, action, p = page) {
  const [r] = await Promise.all([
    p.waitForResponse(
      (r) =>
        r.request().method() === 'POST' &&
        r.url() === api + '/core/commands/' + name,
    ),
    action(),
  ])
  const result = await r.json()
  assert.ok(r.ok(), name + ' failed: ' + r.status() + ' ' + result.code)
  console.log('Rust', name, r.status())
  return result
}
async function download(locator) {
  const [file] = await Promise.all([
    page.waitForEvent('download'),
    click(locator),
  ])
  const bytes = await readFile(await file.path())
  if (file.suggestedFilename().endsWith('.pdf'))
    assert.equal(bytes.subarray(0, 5).toString(), '%PDF-')
  return { bytes, name: file.suggestedFilename() }
}
await page.setViewportSize({ width: 1550, height: 1440 })
try {
  async function bearer() {
    const token = await page.request.post(api + '/auth/edaya/access-token', {
      headers: { origin },
      data: { resource: api },
    })
    assert(token.ok())
    return 'Bearer ' + (await token.json()).accessToken
  }
  const school = 'sch-edaya-ci-cocody'
  const headers = {
    origin,
    authorization: await bearer(),
    'x-school-id': school,
    'x-actor-id': 'ci-st8',
    'x-actor-kind': 'staff',
    'x-academic-year-id': '2025-ci',
  }
  async function query(path, data) {
    const read = () =>
      page.request.post(api + '/core/' + path, { headers, data })
    let response = await read()
    if (response.status() === 401) {
      headers.authorization = await bearer()
      response = await read()
    }
    const result = await response.json()
    assert(
      response.ok(),
      path + ' ' + response.status() + ' ' + (result?.code ?? ''),
    )
    return result
  }
  const book = async (periodId = t1) =>
    (
      await query('queries/get-assessment-editor-context', {
        classGroupId: 'grading-lab',
        periodId,
      })
    ).assessmentsRaw
  const review = (assessmentId) =>
    query('queries/get-assessment-marks-review', { assessmentId })
  const reports = (studentId = 'lab-1') =>
    query('entities/results/list', { studentId })

  const snapshot = async (term) =>
    (await reports()).find((r) => r.periodId === term)
  const docs = async () => {
    const r = await query('queries/list-document-issuances', {
      studentId: 'lab-1',
      academicYearId: '2025-ci',
    })
    return r.items ?? r
  }
  const context = await query('queries/get-academic-context', {
    schoolId: school,
  })
  assert(context.periods.some((p) => p.id === annual && p.isPublished))
  for (const term of [t1, t2, 'ci-2025-t3'])
    assert.equal(
      (await book(term)).length,
      0,
      'Run tool/live/replay.py grading for a fresh demo',
    )
  assert.equal((await reports()).length, 0)
  async function homework() {
    await goto(lab + '/homework?kind=other')
    await button('Table actions').waitFor()
    assert.equal(page.url(), origin + base)
    await goto(base + '?periodId=' + t2 + '&modal=create')
    await click('Type Quiz')
    await click(page.getByRole('menuitem', { name: 'Homework' }))
    await write('Title', 'Homework lab')
    await write('Due', '2027-02-12')
    await click('Add file reference')
    await write('File name', 'practice.pdf')
    await write('File size', '7 KB')
    await command('create-assessment', () => click('Save'))
    await visible(/practice\.pdf/)
    const hw = (await book(t2)).find((item) => item.title === 'Homework lab')
    await capture('homework')
    assert.equal(hw.kind, 'homework')
    assert.equal(hw.dueAt.slice(0, 10), '2027-02-12')
    assert.deepEqual(hw.attachments, [{ name: 'practice.pdf', size: '7 KB' }])
    await goto(lab + '/homework/' + hw.id + '?q=old')
    await button('Edit').waitFor()
    assert.equal(page.url(), origin + base + '/' + hw.id + '/details')
    await click('Edit')
    await write('Title', 'Updated homework')
    await command('update-assessment', () => click('Save'))
    await visible(/Updated homework/)
    assert.equal(
      (await book(t2)).find((r) => r.id === hw.id).title,
      'Updated homework',
    )
    await goto(base + '?kind=homework&periodId=' + t2)
    await visible(/Updated homework/)
    await click('Table actions')
    const csv = await download(button('Export CSV'))
    assert.equal(csv.name, 'evaluations.csv')
    assert.match(csv.bytes.toString(), /Updated homework/)
    await goto('/school/teachers/ci-t1/evaluations?periodId=' + t2)
    await visible(/Updated homework/)
    await click(page.getByRole('button', { name: /Updated homework/ }).first())
    await button('Edit').waitFor()
    assert.equal(new URL(page.url()).pathname, base + '/' + hw.id + '/details')
    const tab = await button('Grading').elementHandle()
    await click('Grading')
    await visible(/Submissions/)
    assert.ok(
      await tab.evaluate((node, active) => node === active, await button('Grading').elementHandle()),
      'The clicked grading tab must remain mounted',
    )
    await click('Details')
    await click('Delete')
    await command('remove-assessment', () => click('Delete'))
    assert.equal((await book(t2)).length, 0)
    console.log(
      'Verified homework CRUD, attachment reference, aliases, teacher route and CSV',
    )
  }
  async function quiz(title, term, date, scores) {
    await goto(base + '?periodId=' + term + '&modal=create')
    await write('Title', title)
    await write('Date', date)
    await command('create-assessment', () => click('Save'))
    await button('Enter grades').waitFor()
    const assessment = (await book(term)).find((r) => r.title === title)
    assert.equal(assessment.kind, 'quiz')
    assert.equal(assessment.startsAt.slice(0, 10), date)
    await goto(base + '/' + assessment.id + '?periodId=' + term)
    await button('Enter grades').waitFor()
    assert.equal(
      new URL(page.url()).pathname,
      base + '/' + assessment.id + '/details',
    )
    await click('Enter grades')
    await fields('Score').first().waitFor()
    assert.match(await tree(), /Aya Synthetic[\s\S]+Baba Synthetic/)
    await write('Score', '22')
    assert(await button('Save').isDisabled())
    await write('Score', String(scores[0]))
    await write('Score', String(scores[1]), 1)
    await command('record-assessment-result', () => click('Save'))
    await visible(/Revision 2/)
    const draft = await review(assessment.id)
    assert.equal(draft.assessment.marksRevision, 2)
    assert.deepEqual(
      [1, 2].map(
        (i) => draft.results.find((r) => r.studentId === 'lab-' + i).score,
      ),
      scores,
    )
    await click('Submit marks')
    await command('submit-assessment-marks', () => click('Submit marks'))
    await page.getByRole('heading', { name: 'Submitted', exact: true }).waitFor()
    await visible(/2\/2/)
    const submitted = await review(assessment.id)
    assert.equal(submitted.assessment.marksStatus, 'submitted')
    return assessment.id
  }
  async function correct(assessmentId) {
    await click('Request correction')
    await write('Score', '13')
    await write('Reason required', 'Second review')
    await command('request-assessment-marks-correction', () =>
      click('Request correction'),
    )
    await visible(/Pending · Second review/)
    const [request] = (await review(assessmentId)).corrections
    assert.equal(request.allowedActions.approve, false)
    assert.equal(request.changes[0].before.score, 9)
    assert.equal(request.changes[0].proposed.score, 13)
    const queued = await query('queries/list-teacher-corrections', {
      status: 'pending',
    })
    assert(
      queued.items.some((r) => r.workflow === 'grades' && r.id === request.id),
    )
    const reviewer = await openStaff(port, {
      email: 'j.aka@ecole-ci.edaya.dev',
    })
    try {
      const p = reviewer.page
      await reviewer.goto(
        '/school/marks-review?periodId=' + t1 + '&correction=' + request.id,
      )
      await button('Approve', p).waitFor()
      assert.equal(new URL(p.url()).pathname, '/school/corrections')
      assert.match(await tree(p), /Second review/)
      await capture('review', p)
      const answer = await command(
        'approve-assessment-marks-correction',
        () => click(button('Approve', p)),
        p,
      )
      assert.equal(answer.id, request.id)
      assert.deepEqual(reviewer.errors, [])
    } finally {
      await reviewer.close()
    }
    const approved = await review(assessmentId)
    assert.equal(approved.corrections[0].status, 'approved')
    assert.equal(
      approved.results.find((r) => r.studentId === 'lab-1').score,
      13,
    )
    for (const parent of ['/school', lab]) {
      await goto(pupil(parent) + '/grades')
      await visible(/First lab quiz/)
      assert.match(await tree(), /13/)
    }
    console.log('Verified independent approval and school/class histories')
  }

  const classReports = lab + '/report-cards?periodId=' + t1
  const profile = (parent, term) =>
    pupil(parent) + '/report-card?reportPeriod=' + term
  async function generateClass() {
    await goto(classReports)
    await click('Generate')
    await command('generate-report-card-result', () => click('Generate'))
    await visible(/Finished\./)
    await click('Back')
    const card = await snapshot(t1)
    assert.equal(card.studentId, 'lab-1')
    assert.equal(card.overallAverage, 13)
    assert.equal(card.status, 'draft')
    await click('Generate missing reports')
    await command('generate-report-card-result', () =>
      click(
        page
          .getByRole('button', {
            name: 'Generate missing reports',
            exact: true,
          })
          .last(),
      ),
    )
    await visible(/Finished\./)
    assert.equal(
      (await reports('lab-2')).find((r) => r.periodId === t1).overallAverage,
      11,
    )
    const ranked = await snapshot(t1)
    assert.equal(ranked.id, card.id)
    assert.equal(ranked.overallAverage, card.overallAverage)
    assert.equal(ranked.rank, 1)
    console.log('Verified individual and remaining class reports')
    return ranked
  }
  const actions = {
    'Save home': 'write-homeroom-report-comment',
    'Save section': 'write-report-card-section-comments',
    Publish: 'publish-report-card-result',
    Generate: 'generate-report-card-result',
    'Request PDF': 'request-document-issuance',
    'Export published reports': 'request-document-issuance-batch',
  }
  async function confirm(action) {
    await click(action)
    const title = action === 'Regenerate' ? 'Generate' : action
    return command(actions[title], () =>
      click(page.getByRole('button', { name: title, exact: true }).last()),
    )
  }
  async function publishTerm(card) {
    await goto(lab + '/report-cards/' + card.id + '?periodId=' + t1)
    await click('Section comments')
    await write(/^Math/, 'Clear reasoning')
    await command(actions['Save section'], () => click('Save'))
    await visible(/Clear reasoning/)
    const withSection = await snapshot(t1)
    assert.ok(
      JSON.stringify(withSection.sectionResults).includes('Clear reasoning'),
    )
    await click('Homeroom comment')
    await write('Comment', 'Continued progress')
    await command(actions['Save home'], () => click('Save'))
    await visible(/Continued progress/)
    const reviewed = await snapshot(t1)
    assert.equal(reviewed.teacherComment, 'Continued progress')
    assert.equal(reviewed.version, card.version + 2)
    await confirm('Publish')
    await button('Request PDF').waitFor()
    const published = await snapshot(t1)
    assert.equal(published.status, 'published')
    assert.equal(published.teacherComment, 'Continued progress')
    assert.equal(published.overallAverage, 13)
    await capture('publication')
    const issued = await confirm('Request PDF')
    assert.notEqual(issued.status, 'failed')
    await goto(classReports)
    await click('Table actions')
    const batch = await confirm('Export published reports')
    assert.equal(batch.items.length, 1)
    assert.equal(batch.items[0].sourceId, card.id)
    assert(batch.items[0].issuanceId)
    assert.notEqual(batch.items[0].status, 'failed')
    await visible(/Finished\./)
    console.log(
      'Verified comments, publication, one published export and class export',
    )
    return published
  }
  async function pdf(template, parent) {
    const deadline = Date.now() + 60000
    let row
    while (Date.now() < deadline) {
      row = (await docs())
        .filter((r) => r.templateKey === template)
        .sort((a, b) => (b.number ?? '').localeCompare(a.number ?? ''))[0]
      if (row?.status === 'ready') break
      await page.waitForTimeout(500)
    }
    assert.equal(row?.status, 'ready', 'Missing ready ' + template)
    assert.equal(
      row.sourceId,
      (await snapshot(template === 'report-card.v1' ? t1 : annual)).id,
    )
    await goto(pupil(parent) + '/documents')
    await visible(/Download/)
    const links = page.getByRole('button', { name: 'Download', exact: true })
    const expected = 'student-' + row.id.replace(/[^A-Za-z0-9_-]/g, '') + '.pdf'
    let r
    for (let index = 0; index < (await links.count()); index++) {
      r = await download(links.nth(index))
      if (r.name === expected) break
    }
    assert.equal(r?.name, expected)
    assert.ok(r.bytes.length > 500)
    console.log('Verified', template, 'PDF', r.bytes.length)
  }
  async function secondTerm() {
    await quiz('Winter quiz', t2, '2027-01-25', [17, 10])
    await goto(profile('/school', t2))
    await confirm('Generate')
    await button('Publish').waitFor()
    assert.equal((await snapshot(t2)).overallAverage, 17)
    await confirm('Publish')
    await button('Request PDF').waitFor()
    assert.equal((await snapshot(t2)).status, 'published')
  }
  async function aggregate() {
    await goto(
      pupil('/school') +
        '/documents?modal=annual-report-card&modalTarget=' +
        annual,
    )
    await click(page.getByRole('checkbox', { name: 'Trimestre 1' }))
    await click(page.getByRole('checkbox', { name: 'Trimestre 2' }))
    await write('Weight', '3', 1)
    await command('generate-report-card-result', () =>
      click('Calculate results'),
    )
    await button('Publish').waitFor()
    const combined = await snapshot(annual)
    assert.equal(combined.overallAverage, 16)
    assert.equal(combined.aggregation.sourceReportVersions.length, 2)
    assert.deepEqual(combined.aggregation.periodWeightsByPeriodId, {
      [t1]: 1,
      [t2]: 3,
    })
    await command('publish-report-card-result', () => click('Publish'))
    await button('Generate PDF').waitFor()
    assert.equal((await snapshot(annual)).status, 'published')
    await capture('annual')
    const issuance = await command('request-document-issuance', () =>
      click('Generate PDF'),
    )
    assert.notEqual(issuance.status, 'failed')
    await pdf('annual-report-card.v1', lab)
    console.log('Verified weighted annual sources, publication and PDF')
  }
  async function revise(published) {
    await quiz('Late quiz', t1, '2026-12-04', [15, 12])
    await goto(profile(lab, t1))
    await confirm('Regenerate')
    await button('Review draft').waitFor()
    const { revisedDraft, ...current } = await snapshot(t1)
    assert.equal(revisedDraft.status, 'draft')
    assert.equal(revisedDraft.overallAverage, 14)
    for (const field of [
      'status',
      'publishedAt',
      'version',
      'sourceMarks',
      'overallAverage',
      'teacherComment',
      'sectionResults',
    ])
      assert.deepEqual(current[field], published[field])
    await click('Review draft')
    await visible(/14\.00/)
    await capture('revised')
    await click('View published')
    await visible(/13\.00/)
    await goto(profile('/school', t1))
    await click('Review draft')
    await confirm('Publish')
    await button('Request PDF').waitFor()
    const updated = await snapshot(t1)
    assert.equal(updated.overallAverage, 14)
    assert.equal(updated.status, 'published')
    assert(!updated.revisedDraft)
    console.log(
      'Verified original publication, revised draft and reviewed publication',
    )
  }

  async function moreDecisions() {
    const t3 = 'ci-2025-t3'
    await goto(base + '?periodId=' + t3 + '&modal=create')
    await write('Title', 'Exception quiz')
    await write('Date', '2027-06-01')
    await command('create-assessment', () => click('Save'))
    await button('Complete').waitFor()
    await click('Complete')
    await command('complete-assessment', () => click('Complete'))
    await button('Enter grades').waitFor()
    const [record] = await book(t3)
    assert.ok(record.completedAt)
    await click('Enter grades')
    for (const name of ['Absent', 'Exempt']) {
      await click('Status Scored')
      await click(page.getByRole('menuitem', { name, exact: true }))
    }
    await command('record-assessment-result', () => click('Save'))
    await visible(/Revision 3/)
    await click('Submit marks')
    await command('submit-assessment-marks', () => click('Submit marks'))
    const id = record.id
    for (const reason of ['Withdraw proposal', 'Reject proposal']) {
      await click('Request correction')
      await click('Status Absent')
      await click(page.getByRole('menuitem', { name: 'Scored', exact: true }))
      await write('Score', '15')
      await write('Reason required', reason)
      const proposed = await command(
        'request-assessment-marks-correction',
        () => click('Request correction'),
      )
      if (reason.startsWith('Withdraw')) {
        await click('Withdraw request')
        await command('withdraw-assessment-marks-correction', () =>
          click('Withdraw request'),
        )
        await visible(/Withdrawn · Withdraw proposal/)
      } else {
        const reviewer = await openStaff(port, {
          email: 'j.aka@ecole-ci.edaya.dev',
        })
        try {
          const p = reviewer.page
          await reviewer.goto(
            '/school/corrections?workflow=grades&periodId=' +
              t3 +
              '&correction=' +
              proposed.id,
          )
          await click(button('Reject', p))
          await click(p.getByRole('textbox', { name: 'Rejection reason' }))
          await p.keyboard.insertText('Attendance confirmed')
          await command(
            'reject-assessment-marks-correction',
            () => click(button('Reject', p)),
            p,
          )
          assert.deepEqual(reviewer.errors, [])
        } finally {
          await reviewer.close()
        }
      }
    }
    const data = await review(id)
    assert.deepEqual(data.corrections.map((c) => c.status).sort(), [
      'rejected',
      'withdrawn',
    ])
    assert.deepEqual(data.results.map((r) => r.designation).sort(), [
      'absent',
      'exempt',
    ])
    console.log(
      'Verified completion, absence, exemption, withdrawal and rejection',
    )
  }

  await homework()
  const first = await quiz('First lab quiz', t1, '2026-11-25', [9, 11])
  await correct(first)

  const card = await generateClass()
  const published = await publishTerm(card)
  await pdf('report-card.v1', '/school')
  await secondTerm()
  await aggregate()
  await revise(published)

  await moreDecisions()

  assert.deepEqual(session.errors, [])
} catch (error) {
  console.error('Failed on', new URL(page.url()).pathname)
  console.error(
    (await tree())
      .split('Collapse navigation')
      .at(-1)
      .replace(/[\w-]{35,}/g, '[key]')
      .slice(-960),
  )
  throw error
} finally {
  await session.close()
}

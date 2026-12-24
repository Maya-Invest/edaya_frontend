// Run via python3 tool/live/replay.py attendance with a fresh fixture.
// All operations below target new QA-only classes in a temporary Rust worker.
import assert from 'node:assert/strict'
import { existsSync, mkdirSync } from 'node:fs'
import { resolve } from 'node:path'
import { featureFields, openStaff } from './staff.mjs'
import { legacyWeb } from './legacy_support.mjs'

const qa = process.env.QA_ROSTER
assert.match(
  qa ?? '',
  /\/staff-qa-register-[\w-]+\/\.local\/app-integration\/staff-qa-register-[\w-]+$/,
)
assert.ok(existsSync(resolve(qa, 'otp.jsonl')), 'Start the disposable register fixture')
const school = 'sch-edaya-ci-cocody',
  year = '2025-ci',
  day = '2026-11-17'
const daily = 'qa-register-daily',
  session = 'qa-register-session'
const pupils = (id) => [1, 2, 3].map((i) => id + '-' + i)
const sheet = 'daily:' + daily + ':' + day
const lesson = session + '-lesson-0'
const statuses = (roster, id) =>
  pupils(id).map((p) => roster.records.find((r) => r.studentId === p)?.status)
const root = '/classes/' + daily + '/attendance'
const dayPath = root + '/' + sheet
const profile = '/school/students/' + daily + '-1'
const classProfile = '/classes/' + daily + '/students/' + daily + '-1'
const lessonPath = '/classes/' + session + '/timetable/' + lesson
const schoolDay = { kind: 'daily', classGroupId: daily, date: day }
const lessonCall = { kind: 'lesson', lessonSessionId: lesson }
const ctx = await openStaff(14983)
const { page, api, origin, goto, errors } = ctx
const output = resolve(process.cwd(), '../../.ci-evidence/staff/live/attendance')
mkdirSync(output, { recursive: true })
page.setDefaultTimeout(45000)
const aria = () => page.locator('body').ariaSnapshot()
const pause = (ms = 340) => page.waitForTimeout(ms)
const button = (name) => page.getByRole('button', { name, exact: typeof name === 'string' })
const mark = async (name, i = 0) => {
  await page.getByRole('checkbox', { name, exact: true }).nth(i).click()
  await pause()
}
const click = async (name, i = 0) => {
  await button(name).nth(i).click()
  await pause()
}
const seen = async (match) => {
  for (let i = 0; i < 310; i++) {
    if (match.test(await aria())) return
    await pause(140)
  }
  throw new Error('Missing rendered state: ' + match)
}
const visit = async (url, match) => {
  await goto(url)
  await seen(match)
  await pause()
}
const snapshot = async (name) => {
  await pause()
  await page.screenshot({ path: resolve(output, name + '.png') })
}
const type = async (i, value) => {
  const field = featureFields(page).nth(i)
  await field.click()
  await pause(220)
  await page.keyboard.press('ControlOrMeta+a')
  await page.keyboard.insertText(value)
  await pause()
}
const core = (actor, kind) => {
  let refreshAt = 0
  const headers = {
    origin,
    'X-School-Id': school,
    'X-Actor-Kind': kind,
    'X-Academic-Year-Id': year,
  }
  return async (path, data, expected = 200) => {
    assert.ok(
      path.startsWith('queries/') || path.startsWith('entities/') || path.startsWith('commands/'),
    )
    // The teacher and reviewer have independent sessions. Refresh before
    // a long replay can outlast their short-lived local access tokens.
    if (Date.now() >= refreshAt) {
      const auth = await actor.page.request.post(api + '/auth/edaya/access-token', {
        headers: { origin },
        data: { resource: api },
        maxRedirects: 0,
      })
      assert.equal(auth.status(), 200)
      headers.authorization = 'Bearer ' + (await auth.json()).accessToken
      refreshAt = Date.now() + 90_000
    }
    const response = await actor.page.request.post(api + '/core/' + path, {
      headers,
      data,
      maxRedirects: 0,
    })
    const json = await response.json()
    assert.equal(
      response.status(),
      expected,
      path + ' ' + JSON.stringify(json.error ?? json.code ?? response.status()),
    )
    return json
  }
}
// Chromium can evict a response body when Flutter changes views. Check
// completion and the exact status on every command. Most writes are verified
// independently below by reading back the roster, correction or incident.
const respond = (op, status = 200) =>
  page
    .waitForResponse(
      (r) => r.url() === api + '/core/commands/' + op && r.request().method() === 'POST',
    )
    .then(async (r) => {
      assert.equal(await r.finished(), null, op + ' response interrupted')
      assert.equal(r.status(), status, op + ' HTTP ' + r.status())
      console.log('Rust', op, r.status())
      if (op === 'record-incident' || op === 'request-document-issuance') {
        const body = await r.json()
        assert.ok(body.id, op + ' missing ID')
        return body
      }
    })
const save = async (op, name = 'Save', i = 0) => {
  const [res] = await Promise.all([respond(op), click(name, i)])
  await pause(450)
  return res
}
let teacher
try {
  const staff = core(ctx, 'staff')
  const call = (occurrence) => staff('queries/get-attendance-call', { occurrence })
  for (const [occurrence, id] of [
    [schoolDay, daily],
    [lessonCall, session],
  ]) {
    const roster = await call(occurrence)
    assert.deepEqual(roster.students.map((s) => s.id).sort(), pupils(id))
  }

  teacher = await openStaff(14983, { email: 'attendance-teacher@roster.test' })
  const teacherApi = core(teacher, 'teacher')
  const propose = async (proposal, reason) => {
    const state = await teacherApi('queries/get-teacher-workflow-state', { proposal })
    console.log('Teacher state', proposal.workflow, state.locked, state.version)
    const row = await teacherApi('commands/request-teacher-correction', {
      requestId: crypto.randomUUID(),
      expectedVersion: state.version,
      proposal,
      reason,
    })
    return row.id
  }

  const review = async (workflow, correctionId, reason, confirm = false) => {
    const query =
      'workflow=' + workflow + '&classGroupId=' + (workflow === 'attendance' ? daily : session)
    const pending = await staff('queries/list-teacher-corrections', {
      workflow,
      status: 'pending',
      limit: 25,
      offset: 0,
    })
    assert.ok(pending.items.some((item) => item.id === correctionId))
    await visit(
      '/school/corrections?' + query + '&correction=' + encodeURIComponent(correctionId),
      new RegExp(reason),
    )
    await seen(/button "Approve"/)
    await snapshot(workflow + '-review')
    if (confirm) {
      await click('Approve')
      await seen(/Confirm the consequences/)
    }
    await save('approve-teacher-correction', 'Approve')
    await seen(/Request processed/)
    const result = await staff('queries/get-teacher-correction', { correctionId })
    assert.equal(result.correction.status, 'approved')
    assert.equal(result.allowedActions.approve, false)
    console.log('PASS approved and reloaded', workflow)
  }

  // J08 — attendance draft, actual concurrent conflict and justification.
  assert.equal((await call(schoolDay)).submitted, false)
  await visit(profile + '/attendance?modal=add-absence', /Record absence/)
  await type(0, day)
  await save('save-attendance-draft')
  const draft = await call(schoolDay)
  assert.equal(draft.submitted, false)
  assert.deepEqual(
    draft.entries.map((e) => [e.studentId, e.status]),
    [[daily + '-1', 'absent']],
  )
  console.log('PASS daily student draft persists')

  await visit(root, /2026-11-17 Partial · 1 \/ 3/)
  await click('Filter')
  await click('Partial')
  await page.waitForURL((url) => url.searchParams.get('completion') === 'partial')
  await click('Open day')
  await seen(/1 of 3 marked/)
  await mark('Late', 1)
  await click('Mark remaining present')
  await save('submit-attendance')
  const submitted = await call(schoolDay)
  assert.equal(submitted.submitted, true)
  assert.deepEqual(statuses(submitted, daily), ['absent', 'late', 'present'])
  await seen(/Justification/)
  await snapshot('daily-submitted')
  console.log('PASS complete three-pupil roster persisted')

  // An independent, real committed edit wins the race before the Flutter
  // command reaches Rust. Forward the original request unchanged and require
  // its genuine version conflict, then retry from the same Flutter editor.
  const beforeRetry = (await call(schoolDay)).records.find((r) => r.studentId === daily + '-2')
  assert.equal(beforeRetry.status, 'late')
  await click('Edit', 1)
  await mark('Present')
  const correct = 'commands/correct-attendance-mark'
  await page.route(
    api + '/core/' + correct,
    async (route) => {
      const data = route.request().postDataJSON()
      assert.equal(data.recordId, beforeRetry.id)
      await staff(correct, { ...data, requestId: crypto.randomUUID(), status: 'absent' })
      await route.continue()
    },
    { times: 1 },
  )
  await Promise.all([respond('correct-attendance-mark', 409), click('Save')])
  await seen(/Attendance or enrollment changed/)
  assert.deepEqual(statuses(await call(schoolDay), daily), ['absent', 'absent', 'present'])
  await save('correct-attendance-mark')
  const afterRetry = await call(schoolDay)
  assert.deepEqual(statuses(afterRetry, daily), ['absent', 'present', 'present'])
  console.log('PASS committed concurrent change, 409 and retry')

  await click('Justification')
  await seen(/textbox "Reason"/)
  await click('Confirm')
  await seen(/Reason required/)
  await type(0, 'QA medical note')
  await save('review-attendance-justification', 'Confirm')
  const reviewed = (await call(schoolDay)).records.find((r) => r.studentId === daily + '-1')
  assert.equal(reviewed.justificationStatus, 'excused')
  console.log('PASS excused absence persisted')

  for (const url of [profile, classProfile]) {
    await visit(url + '/attendance', /2026-11-17/)
    assert.match(await aria(), /Absent/)
    await snapshot(url === profile ? 'school-history' : 'class-history')
    console.log('PASS official absent mark', url)
  }

  const attendanceCorrection = await propose(
    {
      workflow: 'attendance',
      targetId: reviewed.id,
      status: 'present',
      teacherExplanation: null,
      notes: null,
    },
    'QA verified arrival',
  )
  assert.ok(attendanceCorrection)

  await review('attendance', attendanceCorrection, 'QA verified arrival', true)
  assert.deepEqual(statuses(await call(schoolDay), daily), ['present', 'present', 'present'])
  await visit(dayPath, /QADay Abel Present/)
  await snapshot('daily-approved')
  for (const url of [profile, classProfile]) {
    await visit(url + '/attendance', /2026-11-17/)
    assert.match(await aria(), /Present/)
  }
  await visit(classProfile + '/attendance?modal=add-absence', /Record absence/)
  await type(0, '2026-11-16')
  await mark('Late')
  await save('save-attendance-draft')
  const anotherDay = await call({ ...schoolDay, date: '2026-11-16' })
  assert.deepEqual(
    anotherDay.entries.map((e) => [e.studentId, e.status]),
    [[daily + '-1', 'late']],
  )
  console.log('PASS corrected pupil histories and class profile late draft')

  // J09 — the same lesson through the roster, notes and review.
  await visit(lessonPath + '/attendance', /0 of 3 marked/)
  await click('Take attendance')
  await mark('Absent')
  await click('Mark remaining present')
  await save('submit-attendance')
  assert.deepEqual(statuses(await call(lessonCall), session), ['absent', 'present', 'present'])
  // The Flutter view wrote these marks. Read them through the generated
  // Svelte client in the teacher's independent authenticated context.
  const { createSchoolClient } = await import(resolve(legacyWeb, '../../.generated/api-client/dist/index.js'))
  const reader = createSchoolClient({
    request(method, path, { body }) {
      assert.equal(method, 'POST')
      assert.equal(path, '/core/queries/get-attendance-call')
      return teacherApi(path.slice('/core/'.length), body)
    },
  })
  const observed = await reader.queries.getAttendanceCall({ occurrence: lessonCall })
  assert.deepEqual(statuses(observed, session), ['absent', 'present', 'present'])
  console.log('PASS Flutter Staff attendance read through Svelte client as teacher')
  await seen(/QASession Abel Absent/)
  await snapshot('lesson-attendance')
  await click('Logbook')
  await seen(/Edit notes/)
  await click('Edit notes')
  await featureFields(page).first().waitFor()

  await type(0, 'QA Fractions lesson')
  await mark('Fractions et proportions')
  await save('save-teacher-logbook')
  await seen(/Lesson notes saved/)
  await seen(/QA Fractions lesson/)
  await click('Validate logbook')
  await seen(/Further changes will require/)
  await save('validate-teacher-logbook', 'Confirm')
  await seen(/Logbook validated/)
  const baseProposal = {
    workflow: 'logbook',
    formatVersion: 2,
    targetId: lesson,
    sessionNote: null,
    progress: [],
  }
  const workflow = (proposal) => teacherApi('queries/get-teacher-workflow-state', { proposal })
  const locked = await workflow(baseProposal)
  assert.equal(locked.locked, true)
  assert.match(locked.official.sessionNote, /QA Fractions lesson/)
  assert.equal(locked.official.progress.length, 1)
  console.log('PASS saved, locked and read back the lesson content and chapter')
  const revised = {
    ...locked.official,
    sessionNote: locked.official.sessionNote.replace('QA Fractions lesson', 'QA Fractions revised'),
  }
  const logCorrection = await propose(revised, 'QA review of chapter content')
  await review('logbook', logCorrection, 'QA review of chapter content')
  const updated = await workflow(baseProposal)
  assert.match(updated.official.sessionNote, /QA Fractions revised/)

  const teaching = '/classes/' + session + '/teaching'
  await visit(
    teaching + '/' + session + '-math/logbook?periodId=ci-2025-t1',
    /Fractions et proportions · Covered/,
  )
  await click('Table actions')
  const subjectExport = await save('request-document-issuance', 'Export logbook')
  await seen(/Export requested/)
  assert.notEqual(subjectExport.status, 'failed')
  console.log('PASS class term logbook export', subjectExport.status)
  await seen(/QA Fractions revised/)
  await snapshot('class-logbook')
  await visit(teaching, /Table actions/)
  await click('Table actions')
  const exported = await save('request-document-issuance', 'Export class logbook')
  await seen(/Class logbook export requested/)
  assert.notEqual(exported.status, 'failed')
  console.log('PASS class logbook export', exported.status)

  for (const [url, name] of [
    ['/classes/' + session + '/timetable/' + session + '-lesson-1/attendance', /Cancelled/],
    ['/classes/' + session + '/timetable/qa-register-quiz/attendance', /QA nonlesson/],
  ]) {
    await visit(url, name)
    await seen(/Access unavailable/)
    assert.doesNotMatch(await aria(), /Take attendance/)
  }
  console.log('PASS cancelled lesson and quiz cannot take attendance')

  // J12 — discipline, outcomes and privacy.
  const sanction = crypto.randomUUID()
  await staff('commands/configure-disciplinary-action', {
    id: sanction,
    kind: 'sanction',
    name: 'QA discussion',
    shortName: 'QA talk',
    description: 'QA synthetic intervention',
    severity: 1,
    defaultDurationDays: 1,
  })
  await visit(profile + '/incidents?modal=add-incident', /textbox "Title"/)
  await type(0, 'QA classroom observation')
  await type(1, 'QA recorded facts')
  const [created] = await Promise.all([
    respond('record-incident'),
    respond('add-student-involvement'),
    click('Save'),
  ])
  const incident = created.id
  assert.ok(incident)
  await seen(/QA classroom observation/)
  await snapshot('incident-created')
  await visit('/school/events/' + incident, /QA classroom observation/)
  await click('Resolve')
  await seen(/Resolution notes/)
  await button(/Disciplinary action/).click()
  await pause()
  await page.getByRole('menuitem', { name: 'QA discussion' }).click()
  await pause()

  const named = async (name, text) => {
    const field = page.getByRole('textbox', { name, exact: true })
    await field.click()
    await pause(200)
    await page.keyboard.press('ControlOrMeta+a')
    await page.keyboard.insertText(text)
    await pause(240)
  }
  await named('Start', '2026-12-15')
  await named('End', '2026-12-16')
  await named('Action notes', 'QA supervised practice')
  await named('Resolution notes', 'QA discussed and resolved')
  await save('resolve-incident-with-outcomes', 'Resolve')
  await seen(/Resolved/)
  const outcomes = await staff('queries/get-incident-sanctions', { incidentId: incident })
  assert.equal(outcomes.sanctions[0].disciplinaryActionId, sanction)
  assert.equal(outcomes.sanctions[0].studentId, daily + '-1')
  assert.equal(outcomes.sanctions[0].notes, 'QA supervised practice')
  await visit('/school/events/' + incident, /QA discussed and resolved/)
  await seen(/QA discussion/)
  await snapshot('incident-resolved')
  console.log('PASS linked measure, notes and resolution persisted')
  for (const url of [profile, classProfile]) {
    await visit(url + '/incidents', /QA classroom observation/)
    assert.match(await aria(), /Resolved/)
    assert.doesNotMatch(await aria(), /QA supervised practice|QA discussed and resolved/)
    await snapshot(url === profile ? 'school-incidents' : 'class-incidents')
  }
  await visit('/school/students/' + daily + '-2/incidents', /No incidents/)
  assert.doesNotMatch(await aria(), /QA classroom observation/)
  console.log('PASS both student histories scoped to the linked pupil')

  const classIncident = crypto.randomUUID()
  const details = {
    title: 'QA class observation',
    description: 'QA practice',
    kind: 'minor_infraction',
  }
  await teacherApi('commands/record-incident', {
    ...details,
    id: classIncident,
    schoolId: school,
    classGroupId: session,
    lessonSessionId: lesson,
    date: '2026-11-17T08:30:00Z',
  })
  await teacherApi('commands/add-student-involvement', {
    id: crypto.randomUUID(),
    incidentId: classIncident,
    studentId: session + '-1',
    role: 'subject',
    notes: null,
    createdAt: new Date().toISOString(),
  })
  await visit('/school/events?q=QA+class+observation', /QA class observation/)
  await visit('/school/events/' + classIncident, /Take over/)
  await save('take-over-teacher-incident', 'Take over')
  const incidentCorrection = await propose(
    {
      ...details,
      title: 'QA confirmed observation',
      workflow: 'discipline',
      targetId: classIncident,
      studentIds: [session + '-1'],
    },
    'QA updated incident title',
  )
  await review('discipline', incidentCorrection, 'QA updated incident title')
  await visit('/school/events/' + classIncident, /QA confirmed observation/)
  await snapshot('incident-reviewed')
  console.log('PASS teacher incident, staff takeover and correction review')

  await visit(root, /Attendance sheet PDF/)
  const dayPDF = await save('request-document-issuance', 'Attendance sheet PDF')
  await visit(profile + '/incidents', /QA classroom observation/)
  const eventPDF = await save('request-document-issuance', 'PDF report')
  // Give the local renderer time to finish and validate all four files.
  // Never forward fixture credentials or downloads to a remote endpoint.
  assert.equal(new Set([dayPDF.id, eventPDF.id, exported.id, subjectExport.id]).size, 4)
  for (const [record, template] of [
    [dayPDF, 'attendance-sheet.v1'],
    [eventPDF, 'incident-report.v1'],
    [exported, 'logbook.v1'],
    [subjectExport, 'logbook.v1'],
  ]) {
    let doc = record
    for (let i = 0; i < 30 && doc.status !== 'ready'; i++) {
      assert.notEqual(doc.status, 'failed')
      await pause(1000)
      doc = await staff('queries/get-document-issuance', { id: record.id })
    }
    assert.equal(doc.status, 'ready')
    assert.equal(doc.templateKey, template)
    const { downloadUrl } = await staff('queries/grant-document-download', { id: record.id })
    const local = new URL(downloadUrl)
    assert.equal(local.origin, api)
    assert.ok(local.pathname.startsWith('/core/files/memory/'))
    const pdf = await page.request.get(downloadUrl, { maxRedirects: 0 })
    assert.equal(pdf.status(), 200)
    assert.equal((await pdf.body()).subarray(0, 5).toString(), '%PDF-')
    console.log('PASS file readback', doc.templateKey)
  }
  assert.deepEqual(errors, [])
} catch (error) {
  console.log(new URL(page.url()).pathname, (await aria()).slice(-1050))
  throw error
} finally {
  await teacher?.close()
  await ctx.close()
}

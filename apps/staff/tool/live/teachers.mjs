// Run via python3 tool/live/replay.py teachers.
// The test writes only to its own new teacher, class, student and linked records.
import assert from 'node:assert/strict'
import { randomUUID as uuid } from 'node:crypto'
import { readFile } from 'node:fs/promises'
import { basename, dirname } from 'node:path'
import { schoolBearerFromPage } from '../../../../../edaya_frontend/apps/webapp/tests/integration/support/playwright-identity.ts'
import { featureFields, openStaff } from './staff.mjs'
import { recipientInvitationLink } from '../../../../../edaya_frontend/apps/webapp/tests/integration/support/invitation-mailbox.ts'
import { acceptInvitationCodeWithRetry } from '../../../../../edaya_frontend/apps/webapp/tests/integration/support/api-provision.ts'

let step = 'local fixture'
const stage = (name) => {
  step = name
  console.log('Checking', name)
}
const wait = (ms) => new Promise((r) => setTimeout(r, ms))
const unbox = (row) => ({ ...row.data, ...row })
async function run() {
  const local = JSON.parse(
    (await readFile(process.argv[2], 'utf8'))
      .split('\n')
      .find((s) => s.startsWith('{"clock"') || (s.startsWith('{') && s.includes('"schemaFingerprint"'))),
  )
  assert.equal(local.url, 'http://127.0.0.1:14984')
  assert.match(basename(local.directory), /^staff-live-teachers-[A-Za-z0-9_-]+$/)
  assert.equal(dirname(local.otp), local.directory)
  assert.equal(basename(local.otp), 'otp.jsonl')
  const { page, origin, api, errors, goto, close } = await openStaff(14984)
  try {
    page.setDefaultTimeout(60000)
    // All domain records belong to this run. Never mutate existing fixture actors.
    const teacherId = uuid(),
      classGroupId = uuid(),
      studentId = uuid()
    const suffix = teacherId.slice(0, 8)
    const email = 'qa-teacher-' + suffix + '@edaya.test'
    const teacherPath = '/school/teachers/' + teacherId
    const button = (name) => page.getByRole('button', { name, exact: true }).first()
    const click = async (name) => {
      await button(name).click()
      await wait(350)
    }
    const response = (path, method = 'POST') =>
      page.waitForResponse((r) => r.url() === api + path && r.request().method() === method)
    // A view can poll or refresh after a write while the browser is leaving.
    // Only match requests started after the new document has committed.
    const delivered = async (path, action, method = 'POST') => {
      const navigation = typeof action === 'string'
      let committed = !navigation
      const requests = new Set()
      const onFrame = (frame) => {
        if (frame === page.mainFrame() && frame.url() === origin + action) committed = true
      }
      const onRequest = (r) => {
        if (committed && r.url() === api + path && r.method() === method) requests.add(r)
      }
      if (navigation) page.on('framenavigated', onFrame)
      page.on('request', onRequest)
      let timer
      try {
        const [res] = await Promise.all([
          page.waitForResponse((r) => requests.has(r.request())),
          navigation ? goto(action) : action(),
        ])
        if (!res.ok()) throw new Error('HTTP ' + res.status() + ' ' + path.split('/').at(-1))
        if (res.status() === 204) return {}
        return await Promise.race([
          res.json(),
          new Promise((_, reject) => {
            timer = setTimeout(() => reject(new Error('Response body timed out')), 60000)
          }),
        ])
      } finally {
        clearTimeout(timer)
        if (navigation) page.off('framenavigated', onFrame)
        page.off('request', onRequest)
      }
    }
    stage('Flutter workspace')
    const [active] = await Promise.all([
      page.waitForRequest(
        (r) => r.url() === api + '/core/queries/get-staff-shell-supplement' && r.method() === 'POST',
      ),
      goto('/school/teachers'),
    ])
    const context = active.headers()
    const schoolId = context['x-school-id'],
      academicYearId = context['x-academic-year-id']
    assert.ok(schoolId && academicYearId && context['x-actor-id'])
    const headers = {
      origin,
      'X-School-Id': schoolId,
      'X-Academic-Year-Id': academicYearId,
      'X-Actor-Kind': 'staff',
      'X-Actor-Id': context['x-actor-id'],
    }
    const request = async (path, data) => {
      const token = await schoolBearerFromPage(page, origin, api, api)
      assert.ok(token)
      const res = await page.request.fetch(api + '/core/' + path, {
        headers: { ...headers, authorization: 'Bearer ' + token },
        method: data === undefined ? 'GET' : 'POST',
        data,
        maxRedirects: 0,
      })
      if (!res.ok()) console.warn('Rejected', path.split('/').at(-1), res.status())
      if (!res.ok()) throw new Error('HTTP ' + res.status() + ' ' + (await res.json().catch(() => ({}))).code)
      return res.status() === 204 ? {} : res.json()
    }
    const list = async (name, query) => (await request('entities/' + name + '/list', query)).map(unbox)
    const query = (name, data) => request('queries/' + name, data)
    const command = (name, data) => request('commands/' + name, data)
    const contextQuery = { schoolId, academicYearId }
    const classes = await list('class-groups', contextQuery)
    const slots = await list('period-definitions', { schoolId })
    const years = await query('get-academic-context', { schoolId })
    const year = years.years.find((y) => y.id === academicYearId)
    console.log(
      'Seed classes, teaching slots and dates',
      classes.length,
      slots.filter((s) => s.academicYearId === academicYearId && s.isTeachingSlot && !s.isBreak).length,
      year.startDate,
      year.endDate,
    )

    stage('New synthetic teacher and private invitation')
    await command('register-teacher', {
      id: teacherId,
      requestId: teacherId,
      schoolId,
      isActive: true,
      firstName: 'Teacher',
      lastName: 'Test ' + suffix,
      email,
      phone: null,
      sourceFullName: null,
    })

    await command('send-account-invitation', {
      locale: 'en',
      contactChannel: 'email',
      kind: 'teacher',
      targetId: teacherId,
      contactValue: email,
    })
    process.env.EDAYA_TEST_OTP_FILE = local.otp
    const invite = await recipientInvitationLink(email)
    assert.equal(invite.role, 'teacher')
    const accepted = await acceptInvitationCodeWithRetry(api, origin, email, '', 'Teacher Test', invite.token)
    assert.ok(accepted.ok)
    stage('Private quick login delivery')
    const login = '/core/teachers/' + teacherId + '/quick-login-code'
    const options = await delivered(login, teacherPath + '/profile', 'GET')
    assert.ok(!options.active && options.contacts.length === 1)
    await click('Create code')
    const status = await delivered(login, () => click('Send code'))
    await button('Renew code').waitFor()
    const current = await request('teachers/' + teacherId + '/quick-login-code')
    assert.ok(current.active && current.active.channel === 'email')
    assert.equal(status.status, 'active')
    console.log('R120 issued and reloaded for synthetic email')

    stage('New active class, assignments and weekly availability')
    const name = 'QA ' + suffix
    const target = {
      ...contextQuery,
      id: classGroupId,
      name,
      shortName: name,
      capacity: 12,
      attendanceMode: 'session',
      gradeLevelId: classes[0].gradeLevelId,
    }
    await command('create-class-group', target)
    const offers = (await list('class-subjects', { classGroupId })).filter(
      (s) => s.classGroupId === classGroupId && s.isOffered !== false,
    )
    assert.ok(offers.length >= 2)
    const selected = offers[0].id
    const assignment = {
      id: uuid(),
      teacherId,
      academicYearId,
      kind: 'subject',
      classGroupId,
      classSubjectId: selected,
      status: 'active',
    }
    await command('assign-teacher', assignment)
    stage('Assignment page readback')
    const assignments = await delivered('/core/entities/teacher-assignments/list', teacherPath + '/assignments')
    assert.ok(assignments.map(unbox).some((a) => a.teacherId === teacherId && a.classSubjectId === selected))
    const unavailable = {
      id: uuid(),
      teacherId,
      academicYearId,
      dayOfWeek: 'monday',
      recurrence: 'weekly',
      startTime: '08:00',
      endTime: '09:00',
      effectiveFrom: year.startDate,
      effectiveUntil: year.endDate,
      reason: 'QA appointment',
      isActive: true,
    }
    await request('entities/teacher-unavailabilities/save', unavailable)
    stage('Availability page readback')
    const availability = await delivered('/core/entities/teacher-unavailabilities/list', teacherPath + '/availability')
    assert.ok(availability.map(unbox).some((a) => a.teacherId === teacherId && a.id === unavailable.id))
    stage('Generate and regenerate only the new class')
    const startDate = '2026-10-19',
      endDate = '2026-10-23'
    const payload = {
      academicYearId,
      classGroupIds: [classGroupId],
      startDate,
      endDate,
      options: {
        generationMode: 'weekly',
        allowUnassignedTeacherPlacements: true,
        enforceWorkloadFulfillment: false,
        minDayGapSameSubject: 0,
      },
      placementParameters: {
        periodsPerWeekByClassSubjectId: Object.fromEntries(offers.map((x) => [x.id, 1])),
      },
    }
    async function generate() {
      const result = await command('generate-school-timetable', payload)
      assert.equal(result.classGroups.length, 1)
      const group = result.classGroups[0]
      assert.equal(group.classGroupId, classGroupId)
      console.log('Generated lessons and unmet', group.sessions.length, group.unmetWorkloads.length)
      return group.sessions
    }
    const first = await generate()
    const second = await generate()
    const lesson = second.find(
      (s) => s.classSubjectId === selected && s.timetableTeacherIds?.includes(teacherId),
    )
    assert.ok(lesson)
    assert.equal(first.length, second.length)
    const path = '/classes/' + classGroupId + '/timetable'
    const workspace = '/core/queries/get-class-timetable-workspace'
    const agenda = '/core/queries/get-teacher-timetable'
    const classData = await delivered(workspace, path + '?week=' + startDate)
    const generated = classData.lessonSessionsRaw.filter(
      (s) => s.timetableGenerated && s.classGroupId === classGroupId,
    )
    assert.equal(generated.length, second.length)
    assert.equal(new Set(generated.map((s) => s.startsAt)).size, generated.length)
    const teacherData = await delivered(
      agenda,
      teacherPath + '/timetable?date=' + lesson.startsAt.slice(0, 10),
    )
    const linked = teacherData.events.find((e) => e.lessonSessionId === lesson.id)
    assert.ok(linked)
    assert.equal(linked.startsAt, lesson.startsAt)
    assert.equal(linked.endsAt, lesson.endsAt)
    console.log('R069, R121 and class calendar agree', lesson.startsAt, lesson.endsAt)

    const issuePath = '/core/commands/request-document-issuance'
    const history = async (filter) => {
      const result = await query('list-document-issuances', { academicYearId, ...filter })
      return result.items ?? result
    }
    const checkStatus = async (row, filter, target) => {
      assert.ok(!row.schoolId || row.schoolId === schoolId)
      assert.equal(row.academicYearId, academicYearId)
      for (let i = 0; i < 30; i++) {
        const current = (await history(filter)).find((x) => x.id === row.id)
        if (current?.status === target) return current
        if (current?.status === 'failed') throw new Error('HTTP 500 DOCUMENT_RENDER_FAILED')
        await wait(1000)
      }
      assert.fail('Document status timeout')
    }
    const enter = async (index, value) => {
      const input = featureFields(page).nth(index)
      await input.click()
      await wait(350)
      await page.keyboard.press('ControlOrMeta+a')
      await page.keyboard.insertText(value)
      await wait(450)
    }
    const pdf = (data) => {
      assert.ok(
        data.length > 500 &&
          data.subarray(0, 5).toString() === '%PDF-' &&
          data.subarray(-200).includes('%%EOF'),
      )
    }
    const download = async (row, label) => {
      const [file, grant] = await Promise.all([
        page.waitForEvent('download'),
        response('/core/queries/grant-document-download'),
        click(label),
      ])
      assert.equal(grant.request().postDataJSON().id, row.id)
      assert.ok(file.suggestedFilename().endsWith('.pdf'))
      pdf(await readFile(await file.path()))
      await file.delete()
    }
    const voidCopy = async (row, filter) => {
      const reason = 'QA record superseded'
      await click('Void document')
      await button('Confirm void').waitFor()
      await enter(0, reason)
      const changed = await delivered('/core/commands/void-document-issuance', () => click('Confirm void'))
      assert.equal(changed.id, row.id)
      const saved = await checkStatus(row, filter, 'voided')
      assert.equal(saved.voidReason, reason)
      assert.ok(saved.voidedAt)
    }

    stage('Teacher PDF request')
    await goto(teacherPath + '/documents')
    await click('Generate')
    const teacherCopy = await delivered(issuePath, () => click('Generate PDF'))
    assert.equal(teacherCopy.templateKey, 'teacher-timetable.v1')
    assert.equal(teacherCopy.sourceId, teacherId)
    await checkStatus(teacherCopy, { sourceId: teacherId }, 'ready')
    stage('Teacher PDF transfer and void')
    await download(teacherCopy, 'Download PDF')
    await voidCopy(teacherCopy, { sourceId: teacherId })
    console.log('R117 teacher PDF ready, downloaded, voided and reason read back')
    stage('Class timetable PDF')
    await goto(path + '?week=' + startDate)
    await click('Table actions')
    const classCopy = await delivered(issuePath, () =>
      page.getByText('Export', { exact: true }).or(page.getByLabel('Export', { exact: true })).first().click(),
    )
    assert.equal(classCopy.templateKey, 'class-timetable.v1')
    assert.equal(classCopy.sourceId, classGroupId)
    await checkStatus(classCopy, { sourceId: classGroupId }, 'ready')
    const grant = await query('grant-document-download', { id: classCopy.id })
    const pdfUrl = new URL(grant.downloadUrl)
    assert.equal(pdfUrl.origin, api)
    assert.ok(pdfUrl.pathname.startsWith('/core/files/memory/'))
    const file = await page.request.get(pdfUrl.toString(), { maxRedirects: 0 })
    assert.ok(file.ok())
    pdf(await file.body())
    console.log('R029 class PDF ready, granted and downloaded')

    stage('Session URL, overlap and teacher availability')
    const sessionPath = path + '/' + encodeURIComponent(lesson.id)
    const day = lesson.startsAt.slice(0, 10)
    const conflict = generated.find((g) => g.id !== lesson.id && g.startsAt.startsWith(day))
    assert.ok(conflict)
    // Bind an actual teacher constraint to the collision, independent of solver ordering.
    const time = (iso) => iso.slice(11, 16)
    const dayName = new Date(lesson.startsAt)
      .toLocaleDateString('en', { weekday: 'long', timeZone: 'UTC' })
      .toLowerCase()
    await request('entities/teacher-unavailabilities/save', {
      ...unavailable,
      id: uuid(),
      dayOfWeek: dayName,
      startTime: time(conflict.startsAt),
      endTime: time(conflict.endsAt),
    })
    await goto(sessionPath + '?week=' + startDate)
    await button('Move').waitFor()
    assert.equal(new URL(page.url()).pathname, sessionPath + '/details')
    await click('Move')
    await button('Move lesson').waitFor()
    await enter(0, time(conflict.startsAt))
    await enter(1, time(conflict.endsAt))
    const message = (text) => page.getByText(text).or(page.getByLabel(text)).first()
    await message('Another session overlaps this time.').waitFor()
    await message('The assigned teacher is unavailable for this slot.').waitFor()
    stage('Move and recheck both calendars')
    await enter(0, '17:00')
    await enter(1, '17:45')
    const movePath = '/core/commands/reschedule-occurrence'
    await delivered(movePath, () => click('Move lesson'))
    await button('Move lesson').waitFor({ state: 'hidden' })
    const classAfter = await delivered(workspace, sessionPath + '/details?week=' + startDate)
    const moved = classAfter.lessonSessionsRaw.find((s) => s.id === lesson.id)
    assert.equal(time(moved.startsAt), '17:00')
    assert.equal(time(moved.endsAt), '17:45')
    const teacherAfter = await delivered(agenda, teacherPath + '/timetable?date=' + day)
    const mirrored = teacherAfter.events.find((e) => e.lessonSessionId === lesson.id)
    assert.equal(mirrored.classGroupId, classGroupId)
    assert.equal(mirrored.startsAt, moved.startsAt)
    assert.equal(mirrored.endsAt, moved.endsAt)
    console.log('J07 both agendas matched lesson ID and updated time')
    stage('Cancel and recheck')
    await goto(sessionPath + '/details?week=' + startDate)
    await click('Cancel lesson')
    await button('Keep lesson').waitFor()
    await delivered('/core/commands/cancel-lesson-session', () => click('Cancel lesson'))
    await button('Keep lesson').waitFor({ state: 'hidden' })
    stage('Read back the cancelled lesson')
    const cancelled = await delivered(workspace, sessionPath + '/details?week=' + startDate)
    assert.equal(cancelled.lessonSessionsRaw.find((s) => s.id === lesson.id).status, 'cancelled')
    console.log('R030/R032 cancelled status persisted')

    stage('Enroll new synthetic student')
    const enrollmentId = uuid()
    await command('register-student', {
      id: studentId,
      schoolId,
      requestId: studentId,
      identifier: 'QA-' + suffix.toUpperCase(),
      firstName: 'Pupil',
      lastName: 'Test ' + suffix,
      sendAccountInvitation: false,
    })
    await command('enroll-student', {
      id: enrollmentId,
      studentId,
      classGroupId,
      enrolledAt: year.startDate.slice(0, 10),
      createdAt: new Date().toISOString(),
    })
    const roster = '/classes/' + classGroupId + '/students/' + studentId + '/documents'
    const directory = '/school/students/' + studentId + '/documents'
    const studentHistory = async (path) => {
      const result = await delivered('/core/queries/list-document-issuances', path)
      return result.items ?? result
    }
    async function document(templateKey, from, to) {
      stage(templateKey + ' via ' + (from === roster ? 'class' : 'school'))
      await goto(from + '?modal=generate-document&modalTarget=' + templateKey)
      await button('Generate PDF').waitFor()
      const convocation = templateKey === 'convocation.v1'
      if (convocation) {
        const values = ['Test family', '2026-12-16 14:00', 'Test room', 'Progress review']
        for (const [index, value] of values.entries()) await enter(index, value)
      }
      stage('Student PDF creation ' + templateKey)
      const issued = await delivered(issuePath, () => click('Generate PDF'))
      assert.equal(issued.templateKey, templateKey)
      assert.equal(issued.studentId, studentId)
      assert.equal(issued.sourceId, convocation ? studentId : enrollmentId)
      const copy = await checkStatus(issued, { studentId }, 'ready')
      await button('Download').waitFor()
      stage('Second student context')
      const listing = await studentHistory(to)
      const match = listing.find((x) => x.id === copy.id)
      assert.equal(match?.studentId, studentId)
      assert.ok(match?.status === 'ready' && match.number === copy.number)
      stage('Student file and void')
      await download(copy, 'Download')
      await voidCopy(copy, { studentId })
      await button('Confirm void').waitFor({ state: 'hidden' })
      stage('Student void readback')
      const updated = await studentHistory(from)
      assert.ok(updated.some((x) => x.id === copy.id && x.status === 'voided'))
      console.log('R105/R016', templateKey, 'ready, downloaded and voided across contexts')
    }

    await document('schooling-certificate.v1', directory, roster)
    await document('convocation.v1', roster, directory)
    assert.equal(errors.length, 0)
    console.log('Teacher live checks passed')
  } finally {
    await close()
  }
}
run().catch((error) => {
  // Never log Playwright traces, headers, claims, contact details or URLs.
  const detail = /^HTTP \d+ [A-Za-z0-9_]+$/.test(error.message) ? error.message : error.name
  console.error('Live check failed during', step, detail, error.stack?.match(/teachers\.mjs:\d+/)?.[0] ?? '')
  process.exitCode = 1
})

import assert from 'node:assert/strict'
import { randomUUID } from 'node:crypto'
import { run } from './workspace.mjs'

async function calendars({ page, goto, button, label, click, request, schoolId, academicYearId }) {
  const capture = async (name) => {
    const directory = process.env.STAFF_ROUTE_CAPTURES
    if (!directory) return
    await page.screenshot({ path: directory + '/' + name + '.png' })
  }
  await goto('/school/calendar')
  await button('New event').waitFor()
  for (const event of [
    {
      title: 'Welcome assembly', kind: 'event', startDate: '2026-09-15',
      startTime: '09:00', endTime: '10:00', location: 'Main hall',
      description: 'Students and families meet the teaching team.',
    },
    {
      title: 'Staff development', kind: 'other', startDate: '2026-09-18',
      description: 'Classes resume on Monday.', isNonSchoolDay: true,
    },
    {
      title: 'Midterm break', kind: 'break', startDate: '2026-10-26',
      endDate: '2026-11-01', isNonSchoolDay: true,
    },
    {
      title: 'National holiday', kind: 'holiday', startDate: '2026-11-16',
      isNonSchoolDay: true,
    },
  ]) {
    await request('commands/create-calendar-event', {
      id: randomUUID(), schoolId, academicYearId, scopeKind: 'school',
      endDate: event.startDate, isNonSchoolDay: false, ...event,
      createdAt: '2026-09-01T00:00:00Z',
    })
  }
  for (const [width, french] of [[1440, false], [390, false], [1179, true], [768, true]]) {
    if (width === 1179) {
      await page.evaluate(() => localStorage.setItem('edaya-staff-appearance', 'dark'))
      await page.addInitScript(() => localStorage.setItem('edaya-staff-language', 'fr'))
    }
    await page.setViewportSize({ width, height: 960 })
    await goto('/school/calendar')
    await label(french ? /septembre 2026/i : /September 2026/).waitFor()
    await label(/Welcome assembly/).waitFor()
    await label(french ? /octobre 2026/i : /October 2026/).waitFor()
    await label(/Midterm break/).waitFor()
    await capture('school-' + width)
    const path = '/classes/ci-6a/timetable'
    await goto(path + '?week=2026-09-14')
    await label(/Africa\/Abidjan/).waitFor()
    const lesson = label(/Mathematics|Mathématiques|fractions/)
    await lesson.waitFor()
    if (width >= 1179) await label(/Staff development/).waitFor()
    await capture('class-' + width)
    await click(french ? 'Semaine suivante' : 'Next week')
    await page.waitForURL('**/timetable?week=2026-09-21')
    await click(french ? 'Semaine précédente' : 'Previous week')
    await page.waitForURL('**/timetable?week=2026-09-14')
    assert.equal(new URL(page.url()).pathname, path)
    await lesson.waitFor()
  }
}

await run({ calendars })

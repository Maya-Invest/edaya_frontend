# Attendance and incidents

[Implementation order](README.md) · [Review procedure](guide.md) · [Journeys](journeys.md)

Generated from [the plan](plan.txt) and the Svelte sources. Edit evidence separately. Each modal name is a candidate to check for access, target and tab applicability.

## R004

### 87. Daily attendance · `/classes/[classId]/attendance`

**Verified** · Page · [Evidence](evidence/R004.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [daily](live.md#daily)

Daily-mode availability, completion filters, selected date, class and justified status.

**Requires** [R013](guardians-and-students.md#r013) `/classes/[classId]/students` · [R035](school-and-reference-data.md#r035) `/configuration/academic`

**Unlocks** [R005](attendance-and-incidents.md#r005) `/classes/[classId]/attendance/[id]` · [R072](operations-and-dashboard.md#r072) `/dashboard`

**Journeys** [J08](journeys.md#j08) · [J17](journeys.md#j17)

**Svelte** [`(app)/classes/[classId]/attendance/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/attendance/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`(app)/classes/[classId]/attendance/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/attendance/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `classes.attendance` · `ATTENDANCE_READ`

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0115` | `/classes/[classId]/attendance` | Liste jours |
| `web.scenario.0116` | `/classes/[classId]/attendance` | Filtre completion |
| `web.scenario.0216` | `/classes/[classId]/attendance` | Navigation directe — contenu visible |
| `web.scenario.0379` | `/classes/[classId]/attendance` | Sidebar — lien tab.attendance accessible |

## R005

### 88. Day register · `/classes/[classId]/attendance/[id]`

**Verified** · Page · [Evidence](evidence/R005.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [daily](live.md#daily)

Open the dated roster, reconcile drafts, mark and review entries, and retry only failed changes.

**Requires** [R004](attendance-and-incidents.md#r004) `/classes/[classId]/attendance`

**Unlocks** [R104](attendance-and-incidents.md#r104) `/school/students/[id]/attendance` · [R011](assessments-and-reporting.md#r011) `/classes/[classId]/report-cards` · [R085](assessments-and-reporting.md#r085) `/school/corrections`

**Journeys** [J08](journeys.md#j08)

**Svelte** [`(app)/classes/[classId]/attendance/[[id]]/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/attendance/%5B%5Bid%5D%5D/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`(app)/classes/[classId]/attendance/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/attendance/%2Blayout.svelte) · [`(app)/classes/[classId]/attendance/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/attendance/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**class-attendance-detail** `record-attendance`, `attendance-review`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0117` | `/classes/[classId]/attendance/[dayId]` | Prendre / éditer présence jour |
| `web.scenario.0217` | `/classes/[classId]/attendance/[id]` | Navigation directe — contenu visible |

## R031

### 89. Session attendance · `/classes/[classId]/timetable/[id]/attendance`

**Verified** · Tab · [Evidence](evidence/R031.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [lesson](live.md#lesson)

Match the occurrence roster and attendance mode. Save roll call separately from a single correction or review.

**Requires** [R032](teaching-and-timetable.md#r032) `/classes/[classId]/timetable/[id]/details` · [R028](teaching-and-timetable.md#r028) `/classes/[classId]/teaching/[id]/students`

**Unlocks** [R104](attendance-and-incidents.md#r104) `/school/students/[id]/attendance` · [R011](assessments-and-reporting.md#r011) `/classes/[classId]/report-cards` · [R085](assessments-and-reporting.md#r085) `/school/corrections`

**Journeys** [J09](journeys.md#j09)

**Svelte** [`(app)/classes/[classId]/timetable/[id]/(tabs)/attendance/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/timetable/%5Bid%5D/%28tabs%29/attendance/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`(app)/classes/[classId]/timetable/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/timetable/%2Blayout.svelte) · [`(app)/classes/[classId]/timetable/[id]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/timetable/%5Bid%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**class-timetable** `new-session`, `create-schedule`, `attendance`, `reschedule`, `edit-event`, `cancel`, `session-attendance`, `attendance-review`, `session-logbook`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0103` | `/classes/[classId]/timetable/[sessionId]/attendance` | Présence séance |
| `web.scenario.0236` | `/classes/[classId]/timetable/[id]/attendance` | Navigation directe — contenu visible |

## R104

### 90. Student attendance · `/school/students/[id]/attendance`

**Verified** · Tab · [Evidence](evidence/R104.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [daily](live.md#daily)

Dated absences, justifications, corrections and decision history. Respect both attendance modes.

**Requires** [R110](guardians-and-students.md#r110) `/school/students/[id]/profile` · [R005](attendance-and-incidents.md#r005) `/classes/[classId]/attendance/[id]` · [R031](attendance-and-incidents.md#r031) `/classes/[classId]/timetable/[id]/attendance`

**Unlocks** [R015](attendance-and-incidents.md#r015) `/classes/[classId]/students/[id]/attendance`

**Journeys** [J08](journeys.md#j08) · [J09](journeys.md#j09)

**Svelte** [`(app)/school/students/[[id]]/(tabs)/attendance/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%5B%5Bid%5D%5D/%28tabs%29/attendance/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/students/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%2Blayout.svelte) · [`(app)/school/students/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**school-students-detail** `create`, `change-status`, `placement-history`, `report-comments`, `edit-profile`, `edit-annual-profile`, `remove-annual-profile`, `guardian-relationship`, `enrollment-progression`, `subject-selection`, `edit-health`, `change-class`, `link-guardian`, `note`, `edit-note`, `add-absence`, `add-incident`, `generate-document`, `void-document`, `annual-report-card`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0035` | `/school/students/[id]/attendance` | Consulter / enregistrer absence |
| `web.scenario.0266` | `/school/students/[id]/attendance` | Navigation directe — contenu visible |
| `web.scenario.0316` | `/school/students/[id]/attendance?modal=add-absence` | Modal deep-link ?modal=add-absence |

## R015

### 91. Class student attendance · `/classes/[classId]/students/[id]/attendance`

**Verified** · Tab · [Evidence](evidence/R015.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [daily](live.md#daily)

Filter to the class and check date, absence entry, decisions and return to the roster.

**Requires** [R021](guardians-and-students.md#r021) `/classes/[classId]/students/[id]/profile` · [R104](attendance-and-incidents.md#r104) `/school/students/[id]/attendance`

**Unlocks** None

**Journeys** [J08](journeys.md#j08)

**Svelte** [`(app)/classes/[classId]/students/[[id]]/(tabs)/attendance/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%5B%5Bid%5D%5D/%28tabs%29/attendance/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`(app)/classes/[classId]/students/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%2Blayout.svelte) · [`(app)/classes/[classId]/students/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**class-students-detail** `create`, `change-status`, `placement-history`, `report-comments`, `edit-profile`, `edit-annual-profile`, `remove-annual-profile`, `guardian-relationship`, `enrollment-progression`, `subject-selection`, `edit-health`, `change-class`, `link-guardian`, `note`, `edit-note`, `add-absence`, `add-incident`, `generate-document`, `void-document`, `annual-report-card`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0094` | `/classes/[classId]/students/[id]/attendance` | Assiduité |
| `web.scenario.0224` | `/classes/[classId]/students/[id]/attendance` | Navigation directe — contenu visible |

## R086

### 92. Incident register · `/school/events`

**Verified** · Page · [Evidence](evidence/R086.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [incident](live.md#incident)

Search and filter involvement, open and create incidents under the school discipline grants.

**Requires** [R045](school-and-reference-data.md#r045) `/configuration/other/discipline` · [R110](guardians-and-students.md#r110) `/school/students/[id]/profile` · [R101](staff-and-access.md#r101) `/school/staff/[id]/profile`

**Unlocks** [R086D](attendance-and-incidents.md#r086d) `/school/events/[id]` · [R072](operations-and-dashboard.md#r072) `/dashboard`

**Journeys** [J12](journeys.md#j12) · [J17](journeys.md#j17)

**Svelte** [`(app)/school/events/[[id]]/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/events/%5B%5Bid%5D%5D/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/events/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/events/%2Blayout.svelte) · [`(app)/school/events/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/events/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `school.events` · `DISCIPLINE_READ`

**authenticated-app** `account-profile`

**school-events-list** `create`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0084` | `/school/events` | Liste incidents |
| `web.scenario.0085` | `/school/events` | Créer incident |
| `web.scenario.0284` | `/school/events` | Navigation directe — contenu visible |
| `web.scenario.0311` | `/school/events?modal=create` | Modal deep-link ?modal=create |
| `web.scenario.0374` | `/school/events` | Sidebar — lien school.events accessible |

## R086D

### 93. Incident record · `/school/events/[id]`

**Verified** · Page · [Evidence](evidence/R086D.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [incident](live.md#incident)

Participants, takeover, measures, editing, resolution, deletion and required reasons with revision handling.

**Requires** [R086](attendance-and-incidents.md#r086) `/school/events`

**Unlocks** [R109](attendance-and-incidents.md#r109) `/school/students/[id]/incidents` · [R085](assessments-and-reporting.md#r085) `/school/corrections`

**Journeys** [J12](journeys.md#j12)

**Svelte** [`(app)/school/events/[[id]]/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/events/%5B%5Bid%5D%5D/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/events/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/events/%2Blayout.svelte) · [`(app)/school/events/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/events/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**school-events-detail** `create`, `edit`, `resolve`, `delete`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0086` | `/school/events/[id]` | Éditer |
| `web.scenario.0087` | `/school/events/[id]` | Résoudre incident |
| `web.scenario.0285` | `/school/events/[id]` | Navigation directe — contenu visible |
| `web.scenario.0336` | `/school/events/[id]?modal=edit` | Modal deep-link ?modal=edit |
| `web.scenario.0337` | `/school/events/[id]?modal=resolve` | Modal deep-link ?modal=resolve |

## R109

### 94. Student incidents · `/school/students/[id]/incidents`

**Verified** · Tab · [Evidence](evidence/R109.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [incident](live.md#incident)

Pupil involvement, incident creation, measures and confidential details for the permitted subject.

**Requires** [R110](guardians-and-students.md#r110) `/school/students/[id]/profile` · [R086D](attendance-and-incidents.md#r086d) `/school/events/[id]`

**Unlocks** [R020](attendance-and-incidents.md#r020) `/classes/[classId]/students/[id]/incidents`

**Journeys** [J12](journeys.md#j12)

**Svelte** [`(app)/school/students/[[id]]/(tabs)/incidents/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%5B%5Bid%5D%5D/%28tabs%29/incidents/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/students/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%2Blayout.svelte) · [`(app)/school/students/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**school-students-detail** `create`, `change-status`, `placement-history`, `report-comments`, `edit-profile`, `edit-annual-profile`, `remove-annual-profile`, `guardian-relationship`, `enrollment-progression`, `subject-selection`, `edit-health`, `change-class`, `link-guardian`, `note`, `edit-note`, `add-absence`, `add-incident`, `generate-document`, `void-document`, `annual-report-card`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0036` | `/school/students/[id]/incidents` | Consulter / créer incident |
| `web.scenario.0273` | `/school/students/[id]/incidents` | Navigation directe — contenu visible |
| `web.scenario.0317` | `/school/students/[id]/incidents?modal=add-incident` | Modal deep-link ?modal=add-incident |

## R020

### 95. Class student incidents · `/classes/[classId]/students/[id]/incidents`

**Verified** · Tab · [Evidence](evidence/R020.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [incident](live.md#incident)

Scope involvement and incident creation to the selected class and pupil.

**Requires** [R021](guardians-and-students.md#r021) `/classes/[classId]/students/[id]/profile` · [R109](attendance-and-incidents.md#r109) `/school/students/[id]/incidents`

**Unlocks** None

**Journeys** [J12](journeys.md#j12)

**Svelte** [`(app)/classes/[classId]/students/[[id]]/(tabs)/incidents/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%5B%5Bid%5D%5D/%28tabs%29/incidents/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`(app)/classes/[classId]/students/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%2Blayout.svelte) · [`(app)/classes/[classId]/students/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**class-students-detail** `create`, `change-status`, `placement-history`, `report-comments`, `edit-profile`, `edit-annual-profile`, `remove-annual-profile`, `guardian-relationship`, `enrollment-progression`, `subject-selection`, `edit-health`, `change-class`, `link-guardian`, `note`, `edit-note`, `add-absence`, `add-incident`, `generate-document`, `void-document`, `annual-report-card`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0095` | `/classes/[classId]/students/[id]/incidents` | Incidents |
| `web.scenario.0231` | `/classes/[classId]/students/[id]/incidents` | Navigation directe — contenu visible |

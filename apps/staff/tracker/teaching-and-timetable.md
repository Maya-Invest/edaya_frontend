# Teaching and timetable

[Implementation order](README.md) · [Review procedure](guide.md) · [Journeys](journeys.md)

Generated from [the plan](plan.txt) and the Svelte sources. Edit evidence separately. Each modal name is a candidate to check for access, target and tab applicability.

## R024

### 75. Class teaching · `/classes/[classId]/teaching`

**Verified** · Page · [Evidence](evidence/R024.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [lesson](live.md#lesson)

Search and offer subjects, enable or disable participation and check class-specific assignment grants.

**Requires** [R013](guardians-and-students.md#r013) `/classes/[classId]/students` · [R115](teachers-and-assignments.md#r115) `/school/teachers/[id]/assignments` · [R063](academic-structure.md#r063) `/configuration/structure/subjects`

**Unlocks** [R027](teaching-and-timetable.md#r027) `/classes/[classId]/teaching/[id]/progression` · [R028](teaching-and-timetable.md#r028) `/classes/[classId]/teaching/[id]/students` · [R023](teaching-and-timetable.md#r023) `/classes/[classId]/subjects` · [R029](teaching-and-timetable.md#r029) `/classes/[classId]/timetable` · [R006](assessments-and-reporting.md#r006) `/classes/[classId]/evaluations`

**Journeys** [J09](journeys.md#j09)

**Svelte** [`(app)/classes/[classId]/teaching/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/teaching/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`(app)/classes/[classId]/teaching/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/teaching/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `classes.teaching` · `ACADEMIC_PROGRAM_READ`, `CLASS_LOGBOOK_READ`

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0105` | `/classes/[classId]/teaching` | Liste matières |
| `web.scenario.0106` | `/classes/[classId]/teaching` | Recherche |
| `web.scenario.0107` | `/classes/[classId]/teaching` | Offer / toggle matière |
| `web.scenario.0232` | `/classes/[classId]/teaching` | Navigation directe — contenu visible |
| `web.scenario.0377` | `/classes/[classId]/teaching` | Sidebar — lien tab.teaching accessible |

## R027

### 76. Class progression · `/classes/[classId]/teaching/[id]/progression`

**Verified** · Tab · [Evidence](evidence/R027.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r027](live.md#audit-r027)

Chapter creation, updates, deletion and completion for a taught subject. Keep class progress distinct from the catalog.

**Requires** [R024](teaching-and-timetable.md#r024) `/classes/[classId]/teaching` · [R066](academic-structure.md#r066) `/configuration/structure/subjects/[id]/progression`

**Unlocks** [R025](teaching-and-timetable.md#r025) `/classes/[classId]/teaching/[id]` · [R026](teaching-and-timetable.md#r026) `/classes/[classId]/teaching/[id]/logbook` · [R023D](teaching-and-timetable.md#r023d) `/classes/[classId]/subjects/[id]`

**Journeys** [J09](journeys.md#j09)

**Svelte** [`(app)/classes/[classId]/teaching/[[id]]/(tabs)/progression/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/teaching/%5B%5Bid%5D%5D/%28tabs%29/progression/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`(app)/classes/[classId]/teaching/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/teaching/%2Blayout.svelte) · [`(app)/classes/[classId]/teaching/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/teaching/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**class-teaching-detail** `edit-subject`, `delete`, `subject-roster`

**class-teaching-progression** `add-chapter`, `edit-chapter`, `delete-chapter`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0108` | `/classes/[classId]/teaching/[id]/progression` | Chapitres / progression |
| `web.scenario.0234` | `/classes/[classId]/teaching/[id]/progression` | Navigation directe — contenu visible |
| `web.scenario.0339` | `/classes/[classId]/teaching/[id]/progression?modal=edit-subject` | Modal deep-link ?modal=edit-subject |

## R025

### 77. Teaching default tab · `/classes/[classId]/teaching/[id]`

**Verified** · Redirect · [Evidence](evidence/R025.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r025](live.md#audit-r025)

Route the teaching ID to progression without losing class or filters.

**Requires** [R027](teaching-and-timetable.md#r027) `/classes/[classId]/teaching/[id]/progression`

**Unlocks** None

**Svelte** [`(app)/classes/[classId]/teaching/[[id]]/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/teaching/%5B%5Bid%5D%5D/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`(app)/classes/[classId]/teaching/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/teaching/%2Blayout.svelte) · [`(app)/classes/[classId]/teaching/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/teaching/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**class-teaching-detail** `edit-subject`, `delete`, `subject-roster`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0294` | `/classes/[classId]/teaching/[id]` | Redirect — cible attendue |

## R028

### 78. Subject roster · `/classes/[classId]/teaching/[id]/students`

**Verified** · Tab · [Evidence](evidence/R028.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [intake](live.md#intake)

Resolve participating students, optional subject choices and scoped roster changes.

**Requires** [R024](teaching-and-timetable.md#r024) `/classes/[classId]/teaching` · [R106](guardians-and-students.md#r106) `/school/students/[id]/enrollments`

**Unlocks** [R031](attendance-and-incidents.md#r031) `/classes/[classId]/timetable/[id]/attendance` · [R006](assessments-and-reporting.md#r006) `/classes/[classId]/evaluations` · [R009](assessments-and-reporting.md#r009) `/classes/[classId]/evaluations/[id]/grading`

**Journeys** [J06](journeys.md#j06) · [J09](journeys.md#j09)

**Svelte** [`(app)/classes/[classId]/teaching/[[id]]/(tabs)/students/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/teaching/%5B%5Bid%5D%5D/%28tabs%29/students/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`(app)/classes/[classId]/teaching/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/teaching/%2Blayout.svelte) · [`(app)/classes/[classId]/teaching/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/teaching/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**class-teaching-detail** `edit-subject`, `delete`, `subject-roster`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.subject-enrollment.roster.navigation` | `/classes/[classId]/teaching/[id]/students` | Navigation directe — contenu visible |

## R026

### 79. Class logbook · `/classes/[classId]/teaching/[id]/logbook`

**Verified** · Tab · [Evidence](evidence/R026.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [lesson](live.md#lesson)

Dated entries, authorized changes, correction requests, conflict handling and independent retry.

**Requires** [R027](teaching-and-timetable.md#r027) `/classes/[classId]/teaching/[id]/progression` · [R115](teachers-and-assignments.md#r115) `/school/teachers/[id]/assignments`

**Unlocks** [R033](teaching-and-timetable.md#r033) `/classes/[classId]/timetable/[id]/logbook` · [R085](assessments-and-reporting.md#r085) `/school/corrections`

**Journeys** [J09](journeys.md#j09)

**Svelte** [`(app)/classes/[classId]/teaching/[[id]]/(tabs)/logbook/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/teaching/%5B%5Bid%5D%5D/%28tabs%29/logbook/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`(app)/classes/[classId]/teaching/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/teaching/%2Blayout.svelte) · [`(app)/classes/[classId]/teaching/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/teaching/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**class-teaching-detail** `edit-subject`, `delete`, `subject-roster`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0109` | `/classes/[classId]/teaching/[id]/logbook` | Logbook matière |
| `web.scenario.0233` | `/classes/[classId]/teaching/[id]/logbook` | Navigation directe — contenu visible |

## R023

### 80. Former subject list · `/classes/[classId]/subjects`

**Verified** · Redirect · [Evidence](evidence/R023.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r023](live.md#audit-r023)

Forward to the same class teaching list with the complete query.

**Requires** [R024](teaching-and-timetable.md#r024) `/classes/[classId]/teaching`

**Unlocks** [R023D](teaching-and-timetable.md#r023d) `/classes/[classId]/subjects/[id]`

**Svelte** [`(app)/classes/[classId]/subjects/[[id]]/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/subjects/%5B%5Bid%5D%5D/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

No dedicated QA row. Add a direct URL test and record the source behavior in the review.

## R023D

### 81. Former subject record · `/classes/[classId]/subjects/[id]`

**Verified** · Redirect · [Evidence](evidence/R023D.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r023d](live.md#audit-r023d)

Open the specified class subject progression with search intact.

**Requires** [R023](teaching-and-timetable.md#r023) `/classes/[classId]/subjects` · [R027](teaching-and-timetable.md#r027) `/classes/[classId]/teaching/[id]/progression`

**Unlocks** None

**Svelte** [`(app)/classes/[classId]/subjects/[[id]]/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/subjects/%5B%5Bid%5D%5D/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0297` | `/classes/[classId]/subjects/[id]` | Redirect — cible attendue |

## R029

### 82. Class timetable · `/classes/[classId]/timetable`

**Verified** · Page · [Evidence](evidence/R029.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [scheduling](live.md#scheduling) · [documents](live.md#documents)

Week paging, planning, create schedule, move, edit, cancel, collisions, teacher availability, timezone and revision conflicts.

**Requires** [R050](school-and-reference-data.md#r050) `/configuration/period-grid` · [R116](teachers-and-assignments.md#r116) `/school/teachers/[id]/availability` · [R115](teachers-and-assignments.md#r115) `/school/teachers/[id]/assignments` · [R024](teaching-and-timetable.md#r024) `/classes/[classId]/teaching`

**Unlocks** [R032](teaching-and-timetable.md#r032) `/classes/[classId]/timetable/[id]/details` · [R121](teaching-and-timetable.md#r121) `/school/teachers/[id]/timetable` · [R084](notifications-and-communications.md#r084) `/school/calendar` · [R069](operations-and-dashboard.md#r069) `/configuration/tools`

**Journeys** [J07](journeys.md#j07) · [J09](journeys.md#j09) · [J15](journeys.md#j15)

**Svelte** [`(app)/classes/[classId]/timetable/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/timetable/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`(app)/classes/[classId]/timetable/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/timetable/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `classes.timetable` · `TIMETABLE_READ`

**authenticated-app** `account-profile`

**class-timetable** `new-session`, `create-schedule`, `attendance`, `reschedule`, `edit-event`, `cancel`, `session-attendance`, `attendance-review`, `session-logbook`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0100` | `/classes/[classId]/timetable` | Vue semaine |
| `web.scenario.0101` | `/classes/[classId]/timetable` | Navigation semaine |
| `web.scenario.0235` | `/classes/[classId]/timetable` | Navigation directe — contenu visible |
| `web.scenario.0376` | `/classes/[classId]/timetable` | Sidebar — lien tab.timetable accessible |

## R032

### 83. Session details · `/classes/[classId]/timetable/[id]/details`

**Verified** · Tab · [Evidence](evidence/R032.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [scheduling](live.md#scheduling)

Resolve occurrence identity, type, participants, location and permitted rescheduling commands.

**Requires** [R029](teaching-and-timetable.md#r029) `/classes/[classId]/timetable`

**Unlocks** [R030](teaching-and-timetable.md#r030) `/classes/[classId]/timetable/[id]` · [R033](teaching-and-timetable.md#r033) `/classes/[classId]/timetable/[id]/logbook` · [R031](attendance-and-incidents.md#r031) `/classes/[classId]/timetable/[id]/attendance`

**Journeys** [J07](journeys.md#j07) · [J09](journeys.md#j09)

**Svelte** [`(app)/classes/[classId]/timetable/[id]/(tabs)/details/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/timetable/%5Bid%5D/%28tabs%29/details/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`(app)/classes/[classId]/timetable/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/timetable/%2Blayout.svelte) · [`(app)/classes/[classId]/timetable/[id]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/timetable/%5Bid%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**class-timetable** `new-session`, `create-schedule`, `attendance`, `reschedule`, `edit-event`, `cancel`, `session-attendance`, `attendance-review`, `session-logbook`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0102` | `/classes/[classId]/timetable/[sessionId]/details` | Détails séance |
| `web.scenario.0238` | `/classes/[classId]/timetable/[id]/details` | Navigation directe — contenu visible |

## R030

### 84. Session default tab · `/classes/[classId]/timetable/[id]`

**Verified** · Redirect · [Evidence](evidence/R030.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [scheduling](live.md#scheduling)

Preserve the occurrence ID and query when opening details.

**Requires** [R032](teaching-and-timetable.md#r032) `/classes/[classId]/timetable/[id]/details`

**Unlocks** None

**Svelte** [`(app)/classes/[classId]/timetable/[id]/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/timetable/%5Bid%5D/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`(app)/classes/[classId]/timetable/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/timetable/%2Blayout.svelte) · [`(app)/classes/[classId]/timetable/[id]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/timetable/%5Bid%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**class-timetable** `new-session`, `create-schedule`, `attendance`, `reschedule`, `edit-event`, `cancel`, `session-attendance`, `attendance-review`, `session-logbook`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0293` | `/classes/[classId]/timetable/[id]` | Redirect — cible attendue |

## R033

### 85. Session logbook · `/classes/[classId]/timetable/[id]/logbook`

**Verified** · Tab · [Evidence](evidence/R033.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [lesson](live.md#lesson)

Lesson-only entries, subject context, review, correction and pending revision. Verify non-lesson denial.

**Requires** [R032](teaching-and-timetable.md#r032) `/classes/[classId]/timetable/[id]/details` · [R026](teaching-and-timetable.md#r026) `/classes/[classId]/teaching/[id]/logbook`

**Unlocks** [R085](assessments-and-reporting.md#r085) `/school/corrections`

**Journeys** [J09](journeys.md#j09)

**Svelte** [`(app)/classes/[classId]/timetable/[id]/(tabs)/logbook/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/timetable/%5Bid%5D/%28tabs%29/logbook/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`(app)/classes/[classId]/timetable/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/timetable/%2Blayout.svelte) · [`(app)/classes/[classId]/timetable/[id]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/timetable/%5Bid%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**class-timetable** `new-session`, `create-schedule`, `attendance`, `reschedule`, `edit-event`, `cancel`, `session-attendance`, `attendance-review`, `session-logbook`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0104` | `/classes/[classId]/timetable/[sessionId]/logbook` | Cahier de texte séance |
| `web.scenario.0237` | `/classes/[classId]/timetable/[id]/logbook` | Navigation directe — contenu visible |

## R121

### 86. Teacher timetable · `/school/teachers/[id]/timetable`

**Verified** · Tab · [Evidence](evidence/R121.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [scheduling](live.md#scheduling) · [documents](live.md#documents)

Single agenda scroller, correct teacher, week, date boundaries and links to class sessions.

**Requires** [R120](teachers-and-assignments.md#r120) `/school/teachers/[id]/profile` · [R029](teaching-and-timetable.md#r029) `/classes/[classId]/timetable`

**Unlocks** None

**Journeys** [J07](journeys.md#j07)

**Svelte** [`(app)/school/teachers/[[id]]/(tabs)/timetable/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%5B%5Bid%5D%5D/%28tabs%29/timetable/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/teachers/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%2Blayout.svelte) · [`(app)/school/teachers/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**school-teachers-detail** `create`, `edit-profile`, `edit-annual-profile`, `remove-annual-profile`, `delete`, `add-unavailability`, `edit-unavailability`, `delete-unavailability`, `form`, `delete-assignment`, `generate-document`, `void-document`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0056` | `/school/teachers/[id]/timetable` | Emploi du temps |
| `web.scenario.0264` | `/school/teachers/[id]/timetable` | Navigation directe — contenu visible |

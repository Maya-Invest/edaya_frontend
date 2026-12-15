# Teachers and assignments

[Implementation order](README.md) · [Review procedure](guide.md) · [Journeys](journeys.md)

Generated from [the plan](plan.txt) and the Svelte sources. Edit evidence separately. Each modal name is a candidate to check for access, target and tab applicability.

## R113

### 54. Teacher directory · `/school/teachers`

**Verified** · Page · [Evidence](evidence/R113.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r113](live.md#audit-r113)

Search, facets, sorting, paging, creation and invitation. Preserve the separate teacher query and staff grants.

**Requires** [R048](school-and-reference-data.md#r048) `/configuration/other/staff-roles` · [R127](access-and-workspace.md#r127) `/invite/[role]/[token]`

**Unlocks** [R120](teachers-and-assignments.md#r120) `/school/teachers/[id]/profile` · [R069](operations-and-dashboard.md#r069) `/configuration/tools`

**Journeys** [J07](journeys.md#j07) · [J15](journeys.md#j15)

**Svelte** [`(app)/school/teachers/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/teachers/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `school.teachers` · `STAFF_READ`

**authenticated-app** `account-profile`

**school-teachers-list** `create`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0051` | `/school/teachers` | Liste |
| `web.scenario.0052` | `/school/teachers` | Créer enseignant |
| `web.scenario.0257` | `/school/teachers` | Navigation directe — contenu visible |
| `web.scenario.0305` | `/school/teachers?modal=create` | Modal deep-link ?modal=create |
| `web.scenario.0369` | `/school/teachers` | Sidebar — lien school.teachers accessible |

## R120

### 55. Teacher profile · `/school/teachers/[id]/profile`

**Verified** · Tab · [Evidence](evidence/R120.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [teacher-login](live.md#teacher-login)

Identity, annual information, correction and account state for the selected year.

**Requires** [R113](teachers-and-assignments.md#r113) `/school/teachers`

**Unlocks** [R114](teachers-and-assignments.md#r114) `/school/teachers/[id]` · [R115](teachers-and-assignments.md#r115) `/school/teachers/[id]/assignments` · [R116](teachers-and-assignments.md#r116) `/school/teachers/[id]/availability` · [R117](teachers-and-assignments.md#r117) `/school/teachers/[id]/documents` · [R121](teaching-and-timetable.md#r121) `/school/teachers/[id]/timetable` · [R118](assessments-and-reporting.md#r118) `/school/teachers/[id]/evaluations` · [R096](notifications-and-communications.md#r096) `/school/messages` · [R119](family-feedback.md#r119) `/school/teachers/[id]/family-feedback`

**Journeys** [J07](journeys.md#j07)

**Svelte** [`(app)/school/teachers/[[id]]/(tabs)/profile/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%5B%5Bid%5D%5D/%28tabs%29/profile/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/teachers/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%2Blayout.svelte) · [`(app)/school/teachers/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**school-teachers-detail** `create`, `edit-profile`, `edit-annual-profile`, `remove-annual-profile`, `delete`, `add-unavailability`, `edit-unavailability`, `delete-unavailability`, `form`, `delete-assignment`, `generate-document`, `void-document`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0053` | `/school/teachers/[id]/profile` | Éditer profil |
| `web.scenario.0261` | `/school/teachers/[id]/profile` | Navigation directe — contenu visible |

## R114

### 56. Teacher default tab · `/school/teachers/[id]`

**Verified** · Redirect · [Evidence](evidence/R114.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r114](live.md#audit-r114)

Keep filters and open the teacher profile for a bare ID.

**Requires** [R120](teachers-and-assignments.md#r120) `/school/teachers/[id]/profile`

**Unlocks** None

**Svelte** [`(app)/school/teachers/[[id]]/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%5B%5Bid%5D%5D/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/teachers/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%2Blayout.svelte) · [`(app)/school/teachers/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**school-teachers-detail** `create`, `edit-profile`, `edit-annual-profile`, `remove-annual-profile`, `delete`, `add-unavailability`, `edit-unavailability`, `delete-unavailability`, `form`, `delete-assignment`, `generate-document`, `void-document`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0289` | `/school/teachers/[id]` | Redirect — cible attendue |

## R115

### 57. Teacher assignments · `/school/teachers/[id]/assignments`

**Verified** · Tab · [Evidence](evidence/R115.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r115](live.md#audit-r115)

Create and remove subject and class appointments with correct scope, collisions and list refresh.

**Requires** [R120](teachers-and-assignments.md#r120) `/school/teachers/[id]/profile` · [R060](academic-structure.md#r060) `/configuration/structure/classes/[id]/profile` · [R063](academic-structure.md#r063) `/configuration/structure/subjects`

**Unlocks** [R071](teachers-and-assignments.md#r071) `/configuration/tools/teacher-assignments` · [R024](teaching-and-timetable.md#r024) `/classes/[classId]/teaching` · [R026](teaching-and-timetable.md#r026) `/classes/[classId]/teaching/[id]/logbook` · [R029](teaching-and-timetable.md#r029) `/classes/[classId]/timetable` · [R087](family-feedback.md#r087) `/school/family-feedback`

**Journeys** [J07](journeys.md#j07)

**Svelte** [`(app)/school/teachers/[[id]]/(tabs)/assignments/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%5B%5Bid%5D%5D/%28tabs%29/assignments/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/teachers/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%2Blayout.svelte) · [`(app)/school/teachers/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**school-teachers-detail** `create`, `edit-profile`, `edit-annual-profile`, `remove-annual-profile`, `delete`, `add-unavailability`, `edit-unavailability`, `delete-unavailability`, `form`, `delete-assignment`, `generate-document`, `void-document`

**school-teachers-assignments** `form`, `delete-assignment`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0054` | `/school/teachers/[id]/assignments` | CRUD affectations matière/classe |
| `web.scenario.0258` | `/school/teachers/[id]/assignments` | Navigation directe — contenu visible |
| `web.scenario.0321` | `/school/teachers/[id]/assignments?modal=form` | Modal deep-link ?modal=form |
| `web.scenario.0322` | `/school/teachers/[id]/assignments?modal=delete-assignment` | Modal deep-link ?modal=delete-assignment |

## R116

### 58. Teacher availability · `/school/teachers/[id]/availability`

**Verified** · Tab · [Evidence](evidence/R116.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r116](live.md#audit-r116)

Unavailable intervals, overlap validation and changes against the weekly grid.

**Requires** [R120](teachers-and-assignments.md#r120) `/school/teachers/[id]/profile` · [R050](school-and-reference-data.md#r050) `/configuration/period-grid`

**Unlocks** [R029](teaching-and-timetable.md#r029) `/classes/[classId]/timetable`

**Journeys** [J07](journeys.md#j07)

**Svelte** [`(app)/school/teachers/[[id]]/(tabs)/availability/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%5B%5Bid%5D%5D/%28tabs%29/availability/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/teachers/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%2Blayout.svelte) · [`(app)/school/teachers/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**school-teachers-detail** `create`, `edit-profile`, `edit-annual-profile`, `remove-annual-profile`, `delete`, `add-unavailability`, `edit-unavailability`, `delete-unavailability`, `form`, `delete-assignment`, `generate-document`, `void-document`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0055` | `/school/teachers/[id]/availability` | CRUD indisponibilités |
| `web.scenario.0262` | `/school/teachers/[id]/availability` | Navigation directe — contenu visible |

## R117

### 59. Teacher documents · `/school/teachers/[id]/documents`

**Verified** · Tab · [Evidence](evidence/R117.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [documents](live.md#documents)

History, generation, download, void, issuance state and audit reasons.

**Requires** [R120](teachers-and-assignments.md#r120) `/school/teachers/[id]/profile` · [R054](school-and-reference-data.md#r054) `/configuration/school`

**Unlocks** None

**Journeys** [J16](journeys.md#j16)

**Svelte** [`(app)/school/teachers/[[id]]/(tabs)/documents/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%5B%5Bid%5D%5D/%28tabs%29/documents/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/teachers/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%2Blayout.svelte) · [`(app)/school/teachers/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**school-teachers-detail** `create`, `edit-profile`, `edit-annual-profile`, `remove-annual-profile`, `delete`, `add-unavailability`, `edit-unavailability`, `delete-unavailability`, `form`, `delete-assignment`, `generate-document`, `void-document`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0059` | `/school/teachers/[id]/documents` | Documents |
| `web.scenario.0263` | `/school/teachers/[id]/documents` | Navigation directe — contenu visible |
| `web.scenario.0323` | `/school/teachers/[id]/documents?modal=generate-document` | Modal deep-link ?modal=generate-document |

## R071

### 60. Assignment hub · `/configuration/tools/teacher-assignments`

**Verified** · Page · [Evidence](evidence/R071.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r071](live.md#audit-r071)

Teacher and class filters, search, year, grant-specific mutations and invalidation of both perspectives.

**Requires** [R115](teachers-and-assignments.md#r115) `/school/teachers/[id]/assignments` · [R059](staff-and-access.md#r059) `/configuration/structure/classes/[id]/assignments`

**Unlocks** [R112](teachers-and-assignments.md#r112) `/school/teacher-assignments` · [R069](operations-and-dashboard.md#r069) `/configuration/tools`

**Journeys** [J07](journeys.md#j07) · [J15](journeys.md#j15)

**Svelte** [`(app)/configuration/tools/teacher-assignments/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/tools/teacher-assignments/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/tools/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/tools/%2Blayout.svelte) · [`(app)/configuration/tools/teacher-assignments/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/tools/teacher-assignments/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**configuration-teacher-assignments** `create`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0178` | `/configuration/tools/teacher-assignments` | Hub affectations enseignant (deep link) |
| `web.scenario.0179` | `/configuration/tools/teacher-assignments` | Créer / supprimer affectation |
| `web.scenario.0397` | `/configuration/tools/teacher-assignments` | Navigation directe — contenu visible |
| `web.scenario.0399` | `/configuration/tools/teacher-assignments?modal=create` | Modal deep-link ?modal=create |

## R112

### 61. Legacy assignment hub · `/school/teacher-assignments`

**Verified** · Redirect · [Evidence](evidence/R112.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r112](live.md#audit-r112)

Move to the Tools assignment hub. Retain only non-empty q, class and teacher.

**Requires** [R071](teachers-and-assignments.md#r071) `/configuration/tools/teacher-assignments`

**Unlocks** None

**Svelte** [`(app)/school/teacher-assignments/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teacher-assignments/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0060` | `/school/teacher-assignments` | Redirect vers /configuration/tools/teacher-assignments |
| `web.scenario.0398` | `/school/teacher-assignments` | Redirect — cible attendue |

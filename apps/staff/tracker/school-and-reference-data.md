# School and reference data

[Implementation order](README.md) · [Review procedure](guide.md) · [Journeys](journeys.md)

Generated from [the plan](plan.txt) and the Svelte sources. Edit evidence separately. Each modal name is a candidate to check for access, target and tab applicability.

## R054

### 12. School profile · `/configuration/school`

**Verified** · Page · [Evidence](evidence/R054.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r054](live.md#audit-r054)

Identity, issuing details, branding slots, profile sections, year creation and publishing. Keep upload failures isolated.

**Requires** [S001](access-and-workspace.md#s001) App shell

**Unlocks** [R035](school-and-reference-data.md#r035) `/configuration/academic` · [R082](staff-and-access.md#r082) `/school/administration` · [R117](teachers-and-assignments.md#r117) `/school/teachers/[id]/documents` · [R105](guardians-and-students.md#r105) `/school/students/[id]/documents`

**Journeys** [J16](journeys.md#j16)

**Svelte** [`(app)/configuration/school/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/school/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/school/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `configuration.school` · `SCHOOL_LIFECYCLE_MANAGE`, `SCHOOL_STRUCTURE_READ`

**authenticated-app** `account-profile`

**configuration-school** `identity`, `issuing`, `location`, `assets`, `timetable-settings`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0142` | `/configuration/school` | Éditer les sections du profil école |
| `web.scenario.0211` | `/configuration/school` | Navigation directe — contenu visible |
| `web.scenario.0347` | `/configuration/school?modal=location` | Modal deep-link ?modal=location |
| `web.scenario.0385` | `/configuration/school` | Sidebar — lien config.school accessible |

## R035

### 13. Academic calendar · `/configuration/academic`

**Verified** · Page · [Evidence](evidence/R035.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r035](live.md#audit-r035)

Year selection, period definitions, date validation, publishing and locked state. Distinguish school dates from clock instants.

**Requires** [R054](school-and-reference-data.md#r054) `/configuration/school`

**Unlocks** [R050](school-and-reference-data.md#r050) `/configuration/period-grid` · [R039](school-and-reference-data.md#r039) `/configuration/grade-scales` · [R061](academic-structure.md#r061) `/configuration/structure/details` · [R004](attendance-and-incidents.md#r004) `/classes/[classId]/attendance` · [R006](assessments-and-reporting.md#r006) `/classes/[classId]/evaluations` · [R078](fees-and-payments.md#r078) `/finance/fees` · [R084](notifications-and-communications.md#r084) `/school/calendar`

**Svelte** [`(app)/configuration/academic/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/academic/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/academic/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/academic/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `configuration.academic` · `ACADEMIC_CATALOG_READ`, `ACADEMIC_CATALOG_MANAGE`

**authenticated-app** `account-profile`

**configuration-academic** `create`, `archive-year`, `edit-year`, `create-period`, `edit-period`, `delete-year`, `delete-period`, `publish-year`, `publish-period`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0143` | `/configuration/academic` | Créer année scolaire |
| `web.scenario.0144` | `/configuration/academic` | Publier année |
| `web.scenario.0145` | `/configuration/academic` | Filtres liste |
| `web.scenario.0207` | `/configuration/academic` | Navigation directe — contenu visible |
| `web.scenario.0386` | `/configuration/academic` | Sidebar — lien config.academic accessible |

## R050

### 14. Weekly grid · `/configuration/period-grid`

**Verified** · Page · [Evidence](evidence/R050.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r050](live.md#audit-r050)

Period slots, breaks, collisions, keyboard editing and rollback. Check existing session dependencies.

**Requires** [R035](school-and-reference-data.md#r035) `/configuration/academic`

**Unlocks** [R116](teachers-and-assignments.md#r116) `/school/teachers/[id]/availability` · [R029](teaching-and-timetable.md#r029) `/classes/[classId]/timetable`

**Svelte** [`(app)/configuration/period-grid/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/period-grid/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/period-grid/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/period-grid/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `configuration.periodGrid` · `SCHOOL_STRUCTURE_READ`, `SCHOOL_CONFIGURE`

**authenticated-app** `account-profile`

**configuration-period-grid** `period-def`, `period-def-wizard`, `delete-period-def`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0146` | `/configuration/period-grid` | Sélecteur année |
| `web.scenario.0147` | `/configuration/period-grid` | Définitions périodes (wizard) |
| `web.scenario.0206` | `/configuration/period-grid` | Navigation directe — contenu visible |
| `web.scenario.0387` | `/configuration/period-grid` | Sidebar — lien config.periodGrid accessible |

## R039

### 15. Grading scales · `/configuration/grade-scales`

**Verified** · Page · [Evidence](evidence/R039.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r039](live.md#audit-r039)

Intervals, derived limits, draft lookup, referenced scales, edit and removal safeguards.

**Requires** [R035](school-and-reference-data.md#r035) `/configuration/academic`

**Unlocks** [R046](school-and-reference-data.md#r046) `/configuration/other/grade-scales` · [R061](academic-structure.md#r061) `/configuration/structure/details` · [R006](assessments-and-reporting.md#r006) `/classes/[classId]/evaluations`

**Journeys** [J10](journeys.md#j10)

**Svelte** [`(app)/configuration/grade-scales/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/grade-scales/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/grade-scales/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/grade-scales/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `configuration.gradeScales` · `GRADE_SCALE_CONFIGURE`, `REPORT_CARD_CONFIGURE`

**authenticated-app** `account-profile`

**configuration-grade-scales** `create`, `edit`, `delete`, `add-interval`, `edit-interval`, `delete-interval`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0162` | `/configuration/grade-scales` | Liste barèmes |
| `web.scenario.0163` | `/configuration/grade-scales` | CRUD barème |
| `web.scenario.0204` | `/configuration/grade-scales` | Navigation directe — contenu visible |
| `web.scenario.0355` | `/configuration/grade-scales?modal=create` | Modal deep-link ?modal=create |
| `web.configuration.grade-scales.navigation` | `/configuration/grade-scales` | Sidebar — lien config.gradeScales accessible |

## R046

### 16. Old grading scales · `/configuration/other/grade-scales`

**Verified** · Redirect · [Evidence](evidence/R046.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r046](live.md#audit-r046)

Move to the grading scale list with the original query.

**Requires** [R039](school-and-reference-data.md#r039) `/configuration/grade-scales`

**Unlocks** None

**Svelte** [`(app)/configuration/other/grade-scales/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/other/grade-scales/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/other/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/other/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.configuration.grade-scales.redirect` | `/configuration/other/grade-scales` | Redirect — cible attendue |

## R044

### 17. Academic disciplines · `/configuration/other/academic-disciplines`

**Verified** · Page · [Evidence](evidence/R044.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r044](live.md#audit-r044)

List, create, edit and delete with catalog grants and in-use errors.

**Requires** [S001](access-and-workspace.md#s001) App shell

**Unlocks** [R043](school-and-reference-data.md#r043) `/configuration/other` · [R063](academic-structure.md#r063) `/configuration/structure/subjects`

**Svelte** [`(app)/configuration/other/academic-disciplines/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/other/academic-disciplines/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/other/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/other/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**configuration-subject-categories** `create`, `edit`, `delete`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.configuration.academic-disciplines.page` | `/configuration/other/academic-disciplines` | Navigation directe — contenu visible |

## R047

### 18. Placement statuses · `/configuration/other/placement-statuses`

**Verified** · Page · [Evidence](evidence/R047.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r047](live.md#audit-r047)

Maintain status options and preserve existing student placements on blocked deletion.

**Requires** [S001](access-and-workspace.md#s001) App shell

**Unlocks** [R043](school-and-reference-data.md#r043) `/configuration/other` · [R102](guardians-and-students.md#r102) `/school/students` · [R106](guardians-and-students.md#r106) `/school/students/[id]/enrollments`

**Journeys** [J06](journeys.md#j06)

**Svelte** [`(app)/configuration/other/placement-statuses/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/other/placement-statuses/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/other/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/other/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**configuration-subject-categories** `create`, `edit`, `delete`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.configuration.placement-statuses.page` | `/configuration/other/placement-statuses` | Navigation directe — contenu visible |

## R048

### 19. Staff roles · `/configuration/other/staff-roles`

**Verified** · Page · [Evidence](evidence/R048.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r048](live.md#audit-r048)

Maintain descriptive roles separately from actual access rights. Check in-use deletion and read-only staff access.

**Requires** [S001](access-and-workspace.md#s001) App shell

**Unlocks** [R043](school-and-reference-data.md#r043) `/configuration/other` · [R097](staff-and-access.md#r097) `/school/staff` · [R113](teachers-and-assignments.md#r113) `/school/teachers`

**Svelte** [`(app)/configuration/other/staff-roles/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/other/staff-roles/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/other/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/other/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**configuration-subject-categories** `create`, `edit`, `delete`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.configuration.staff-roles.page` | `/configuration/other/staff-roles` | Navigation directe — contenu visible |

## R045

### 20. Disciplinary catalog · `/configuration/other/discipline`

**Verified** · Page · [Evidence](evidence/R045.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r045](live.md#audit-r045)

Kinds, measures, filtering, validation and protected entries. Keep academic disciplines separate.

**Requires** [S001](access-and-workspace.md#s001) App shell

**Unlocks** [R043](school-and-reference-data.md#r043) `/configuration/other` · [R086](attendance-and-incidents.md#r086) `/school/events`

**Journeys** [J12](journeys.md#j12)

**Svelte** [`(app)/configuration/other/discipline/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/other/discipline/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/other/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/other/%2Blayout.svelte) · [`(app)/configuration/other/discipline/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/other/discipline/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**configuration-discipline** `create`, `edit`, `delete`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0168` | `/configuration/other/discipline` | Catalogue disciplinaire |
| `web.scenario.0169` | `/configuration/other/discipline` | Filtre kind |
| `web.scenario.0170` | `/configuration/other/discipline` | CRUD entrée |
| `web.scenario.0205` | `/configuration/other/discipline` | Navigation directe — contenu visible |
| `web.scenario.0361` | `/configuration/other/discipline?modal=create` | Modal deep-link ?modal=create |

## R049

### 21. Subject categories · `/configuration/other/subject-categories`

**Verified** · Page · [Evidence](evidence/R049.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r049](live.md#audit-r049)

Manage names, dependencies and referenced categories with correct grants.

**Requires** [S001](access-and-workspace.md#s001) App shell

**Unlocks** [R043](school-and-reference-data.md#r043) `/configuration/other` · [R063](academic-structure.md#r063) `/configuration/structure/subjects`

**Svelte** [`(app)/configuration/other/subject-categories/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/other/subject-categories/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/other/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/other/%2Blayout.svelte) · [`(app)/configuration/other/subject-categories/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/other/subject-categories/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**configuration-subject-categories** `create`, `edit`, `delete`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0171` | `/configuration/other/subject-categories` | Liste catégories |
| `web.scenario.0172` | `/configuration/other/subject-categories` | CRUD catégorie |
| `web.scenario.0203` | `/configuration/other/subject-categories` | Navigation directe — contenu visible |
| `web.scenario.0362` | `/configuration/other/subject-categories?modal=create` | Modal deep-link ?modal=create |

## R043

### 22. Other settings landing · `/configuration/other`

**Verified** · Page · [Evidence](evidence/R043.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r043](live.md#audit-r043)

Select the first permitted catalog in source order, retain the query and handle no permitted destination.

**Requires** [R044](school-and-reference-data.md#r044) `/configuration/other/academic-disciplines` · [R047](school-and-reference-data.md#r047) `/configuration/other/placement-statuses` · [R048](school-and-reference-data.md#r048) `/configuration/other/staff-roles` · [R045](school-and-reference-data.md#r045) `/configuration/other/discipline` · [R049](school-and-reference-data.md#r049) `/configuration/other/subject-categories`

**Unlocks** None

**Svelte** [`(app)/configuration/other/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/other/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/other/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/other/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `configuration.other` · `DISCIPLINE_VALIDATE`, `ACADEMIC_CATALOG_READ`, `ACADEMIC_CATALOG_MANAGE`

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0148` | `/configuration/other` | Liste des catalogues |
| `web.scenario.0202` | `/configuration/other` | Navigation directe — contenu visible |
| `web.scenario.0393` | `/configuration/other` | Sidebar — lien config.other accessible |

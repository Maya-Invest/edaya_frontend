# Academic structure

[Implementation order](README.md) · [Review procedure](guide.md) · [Journeys](journeys.md)

Generated from [the plan](plan.txt) and the Svelte sources. Edit evidence separately. Each modal name is a candidate to check for access, target and tab applicability.

## R061

### 23. Grade levels · `/configuration/structure/details`

**Verified** · Page · [Evidence](evidence/R061.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r061](live.md#audit-r061)

Selected gradeLevel, grading policy, create, edit, delete and stale selection. Reconcile model links with the current Subjects behavior.

**Requires** [R035](school-and-reference-data.md#r035) `/configuration/academic` · [R039](school-and-reference-data.md#r039) `/configuration/grade-scales`

**Unlocks** [R056](academic-structure.md#r056) `/configuration/structure` · [R034](academic-structure.md#r034) `/configuration` · [R038](academic-structure.md#r038) `/configuration/grade-levels/[...path]` · [R057](academic-structure.md#r057) `/configuration/structure/classes` · [R063](academic-structure.md#r063) `/configuration/structure/subjects` · [R072](operations-and-dashboard.md#r072) `/dashboard`

**Journeys** [J17](journeys.md#j17)

**Svelte** [`(app)/configuration/structure/details/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/details/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/structure/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/%2Blayout.svelte) · [`(app)/configuration/structure/details/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/details/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**configuration-structure-levels** `create-level`, `edit-level`, `delete-level`, `level-grading`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0149` | `/configuration/structure/details` | Liste niveaux |
| `web.scenario.0150` | `/configuration/structure/details` | Créer niveau |
| `web.scenario.0151` | `/configuration/structure/details?gradeLevel=[id]` | Niveau sélectionné — éditer / supprimer |
| `web.scenario.0408` | `/configuration/structure/details` | Navigation directe — contenu visible |
| `web.scenario.0348` | `/configuration/structure/details?modal=create-level` | Modal deep-link ?modal=create-level |
| `web.scenario.0349` | `/configuration/structure/details?modal=edit-level` | Modal deep-link ?modal=edit-level |
| `web.scenario.0405` | `/configuration/structure/details?modal=level-grading` | Modal deep-link ?modal=level-grading |
| `web.scenario.0356` | `/configuration/structure/details?modal=create` | Modal deep-link ?modal=create |

## R056

### 24. Structure entry · `/configuration/structure`

**Verified** · Redirect · [Evidence](evidence/R056.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r056](live.md#audit-r056)

Forward the complete query to structure details.

**Requires** [R061](academic-structure.md#r061) `/configuration/structure/details`

**Unlocks** None

**Svelte** [`(app)/configuration/structure/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/structure/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `configuration.structure` · `SCHOOL_CONFIGURE`, `SCHOOL_STRUCTURE_READ`, `ACADEMIC_CATALOG_READ`, `ACADEMIC_CATALOG_MANAGE`, `REPORT_CARD_CONFIGURE`

**authenticated-app** `account-profile`

**configuration-structure-levels** `create-level`, `edit-level`, `delete-level`, `level-grading`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0401` | `/configuration/structure` | Redirect — cible attendue |
| `web.scenario.0406` | `/configuration/structure` | Sidebar — lien config.structure accessible |

## R034

### 25. Configuration entry · `/configuration`

**Verified** · Redirect · [Evidence](evidence/R034.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r034](live.md#audit-r034)

Open structure details with the source default and revalidate grants.

**Requires** [R061](academic-structure.md#r061) `/configuration/structure/details`

**Unlocks** None

**Svelte** [`(app)/configuration/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0407` | `/configuration` | Redirect vers /configuration/structure/details |

## R038

### 26. Old grade levels · `/configuration/grade-levels/[...path]`

**Verified** · Redirect · [Evidence](evidence/R038.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r038](live.md#audit-r038)

Resolve empty and nested tails. Decode the level and translate create, edit, delete and grading modal keys.

**Requires** [R061](academic-structure.md#r061) `/configuration/structure/details`

**Unlocks** None

**Svelte** [`(app)/configuration/grade-levels/[...path]/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/grade-levels/%5B...path%5D/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0404` | `/configuration/grade-levels` | Redirect — cible attendue |

## R057

### 27. Class directory · `/configuration/structure/classes`

**Verified** · Page · [Evidence](evidence/R057.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r057](live.md#audit-r057)

Selected level, school year, filters, creation, attendance mode and empty states.

**Requires** [R061](academic-structure.md#r061) `/configuration/structure/details`

**Unlocks** [R060](academic-structure.md#r060) `/configuration/structure/classes/[id]/profile` · [R036](staff-and-access.md#r036) `/configuration/classes/[...path]` · [R069](operations-and-dashboard.md#r069) `/configuration/tools`

**Journeys** [J06](journeys.md#j06) · [J15](journeys.md#j15)

**Svelte** [`(app)/configuration/structure/classes/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/classes/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/structure/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/%2Blayout.svelte) · [`(app)/configuration/structure/classes/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/classes/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**configuration-structure-levels** `create-level`, `edit-level`, `delete-level`, `level-grading`

**configuration-classes-list** `create`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0152` | `/configuration/structure/classes` | Liste classes |
| `web.scenario.0153` | `/configuration/structure/classes` | Créer classe |
| `web.scenario.0199` | `/configuration/structure/classes` | Navigation directe — contenu visible |
| `web.scenario.0350` | `/configuration/structure/classes?modal=create` | Modal deep-link ?modal=create |

## R060

### 28. Class profile · `/configuration/structure/classes/[id]/profile`

**Verified** · Tab · [Evidence](evidence/R060.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r060](live.md#audit-r060)

Edit class information, validate capacity and warn on attendance-mode changes without discarding records.

**Requires** [R057](academic-structure.md#r057) `/configuration/structure/classes`

**Unlocks** [R058](academic-structure.md#r058) `/configuration/structure/classes/[id]` · [R100](staff-and-access.md#r100) `/school/staff/[id]/permissions` · [R059](staff-and-access.md#r059) `/configuration/structure/classes/[id]/assignments` · [R036](staff-and-access.md#r036) `/configuration/classes/[...path]` · [R115](teachers-and-assignments.md#r115) `/school/teachers/[id]/assignments` · [R102](guardians-and-students.md#r102) `/school/students` · [R013](guardians-and-students.md#r013) `/classes/[classId]/students` · [R078](fees-and-payments.md#r078) `/finance/fees` · [R083](notifications-and-communications.md#r083) `/school/announcements`

**Journeys** [J06](journeys.md#j06)

**Svelte** [`(app)/configuration/structure/classes/[[id]]/(tabs)/profile/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/classes/%5B%5Bid%5D%5D/%28tabs%29/profile/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/structure/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/%2Blayout.svelte) · [`(app)/configuration/structure/classes/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/classes/%2Blayout.svelte) · [`(app)/configuration/structure/classes/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/classes/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**configuration-structure-levels** `create-level`, `edit-level`, `delete-level`, `level-grading`

**configuration-classes-detail** `create`, `edit`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0154` | `/configuration/structure/classes/[id]/profile` | Profil classe — éditer |
| `web.scenario.0201` | `/configuration/structure/classes/[id]/profile` | Navigation directe — contenu visible |
| `web.scenario.0351` | `/configuration/structure/classes/[id]/profile?modal=edit` | Modal deep-link ?modal=edit |

## R058

### 29. Class default tab · `/configuration/structure/classes/[id]`

**Verified** · Redirect · [Evidence](evidence/R058.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r058](live.md#audit-r058)

Forward the class identifier to its profile, preserving the query.

**Requires** [R060](academic-structure.md#r060) `/configuration/structure/classes/[id]/profile`

**Unlocks** [R036](staff-and-access.md#r036) `/configuration/classes/[...path]`

**Svelte** [`(app)/configuration/structure/classes/[[id]]/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/classes/%5B%5Bid%5D%5D/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/structure/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/%2Blayout.svelte) · [`(app)/configuration/structure/classes/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/classes/%2Blayout.svelte) · [`(app)/configuration/structure/classes/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/classes/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**configuration-structure-levels** `create-level`, `edit-level`, `delete-level`, `level-grading`

**configuration-classes-detail** `create`, `edit`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0291` | `/configuration/structure/classes/[id]` | Redirect — cible attendue |

## R063

### 30. Subject catalog and report modules · `/configuration/structure/subjects`

**Verified** · Page · [Evidence](evidence/R063.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r063](live.md#audit-r063)

Scope by level, manage subjects, group modules, preserve report configuration, ordering and dependency checks.

**Requires** [R061](academic-structure.md#r061) `/configuration/structure/details` · [R044](school-and-reference-data.md#r044) `/configuration/other/academic-disciplines` · [R049](school-and-reference-data.md#r049) `/configuration/other/subject-categories`

**Unlocks** [R066](academic-structure.md#r066) `/configuration/structure/subjects/[id]/progression` · [R067](academic-structure.md#r067) `/configuration/structure/subjects/level` · [R068](academic-structure.md#r068) `/configuration/subjects/[...path]` · [R052](academic-structure.md#r052) `/configuration/report-cards` · [R062](academic-structure.md#r062) `/configuration/structure/details/report-cards/[...rest]` · [R100](staff-and-access.md#r100) `/school/staff/[id]/permissions` · [R115](teachers-and-assignments.md#r115) `/school/teachers/[id]/assignments` · [R106](guardians-and-students.md#r106) `/school/students/[id]/enrollments` · [R024](teaching-and-timetable.md#r024) `/classes/[classId]/teaching` · [R011](assessments-and-reporting.md#r011) `/classes/[classId]/report-cards` · [R069](operations-and-dashboard.md#r069) `/configuration/tools`

**Journeys** [J10](journeys.md#j10) · [J15](journeys.md#j15)

**Svelte** [`(app)/configuration/structure/subjects/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/subjects/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/structure/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/%2Blayout.svelte) · [`(app)/configuration/structure/subjects/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/subjects/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**configuration-structure-levels** `create-level`, `edit-level`, `delete-level`, `level-grading`

**configuration-subjects-list** `create-subject`, `module-create`, `module-edit`, `module-members`, `module-delete`, `module-order`, `report-settings`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0156` | `/configuration/structure/subjects` | Liste matières |
| `web.scenario.0157` | `/configuration/structure/subjects` | Filtre niveau |
| `web.scenario.0158` | `/configuration/structure/subjects` | Créer matière |
| `web.scenario.0164` | `/configuration/structure/subjects` | Liste modules de résultats |
| `web.scenario.0165` | `/configuration/structure/subjects` | Créer / supprimer un module |
| `web.scenario.0166` | `/configuration/structure/subjects` | Groupement des matières |
| `web.scenario.0214` | `/configuration/structure/subjects` | Navigation directe — contenu visible |
| `web.scenario.0353` | `/configuration/structure/subjects?modal=create-subject` | Modal deep-link ?modal=create-subject |
| `web.report.modules.module-create` | `/configuration/structure/subjects?modal=module-create` | Modal deep-link ?modal=module-create |
| `web.report.modules.module-edit` | `/configuration/structure/subjects?modal=module-edit` | Modal deep-link ?modal=module-edit |
| `web.report.modules.module-members` | `/configuration/structure/subjects?modal=module-members` | Modal deep-link ?modal=module-members |
| `web.report.modules.module-delete` | `/configuration/structure/subjects?modal=module-delete` | Modal deep-link ?modal=module-delete |
| `web.report.modules.report-settings` | `/configuration/structure/subjects?modal=report-settings` | Modal deep-link ?modal=report-settings |

## R066

### 31. Subject progression · `/configuration/structure/subjects/[id]/progression`

**Verified** · Tab · [Evidence](evidence/R066.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r066](live.md#audit-r066)

Read and manage chapters for the selected subject with correct catalog authority and retry.

**Requires** [R063](academic-structure.md#r063) `/configuration/structure/subjects`

**Unlocks** [R064](academic-structure.md#r064) `/configuration/structure/subjects/[id]` · [R065](academic-structure.md#r065) `/configuration/structure/subjects/[id]/logbook` · [R068](academic-structure.md#r068) `/configuration/subjects/[...path]` · [R027](teaching-and-timetable.md#r027) `/classes/[classId]/teaching/[id]/progression` · [R069](operations-and-dashboard.md#r069) `/configuration/tools`

**Journeys** [J15](journeys.md#j15)

**Svelte** [`(app)/configuration/structure/subjects/[[id]]/(tabs)/progression/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/subjects/%5B%5Bid%5D%5D/%28tabs%29/progression/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/structure/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/%2Blayout.svelte) · [`(app)/configuration/structure/subjects/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/subjects/%2Blayout.svelte) · [`(app)/configuration/structure/subjects/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/subjects/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**configuration-structure-levels** `create-level`, `edit-level`, `delete-level`, `level-grading`

**configuration-subjects-detail** `create-subject`, `edit-subject`, `delete`

**configuration-subjects-progression** `add-chapter`, `edit-chapter`, `delete-chapter`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0159` | `/configuration/structure/subjects/[id]/progression` | Chapitres CRUD |
| `web.scenario.0210` | `/configuration/structure/subjects/[id]/progression` | Navigation directe — contenu visible |
| `web.scenario.0354` | `/configuration/structure/subjects/[id]/progression?modal=add-chapter` | Modal deep-link ?modal=add-chapter |

## R064

### 32. Subject default tab · `/configuration/structure/subjects/[id]`

**Verified** · Redirect · [Evidence](evidence/R064.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r064](live.md#audit-r064)

Preserve the query and open the selected subject progression.

**Requires** [R066](academic-structure.md#r066) `/configuration/structure/subjects/[id]/progression`

**Unlocks** [R068](academic-structure.md#r068) `/configuration/subjects/[...path]`

**Svelte** [`(app)/configuration/structure/subjects/[[id]]/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/subjects/%5B%5Bid%5D%5D/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/structure/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/%2Blayout.svelte) · [`(app)/configuration/structure/subjects/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/subjects/%2Blayout.svelte) · [`(app)/configuration/structure/subjects/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/subjects/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**configuration-structure-levels** `create-level`, `edit-level`, `delete-level`, `level-grading`

**configuration-subjects-detail** `create-subject`, `edit-subject`, `delete`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0292` | `/configuration/structure/subjects/[id]` | Redirect — cible attendue |

## R065

### 33. Subject logbook · `/configuration/structure/subjects/[id]/logbook`

**Verified** · Tab · [Evidence](evidence/R065.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r065](live.md#audit-r065)

Redirect catalog subjects to progression. Keep eligible non-catalog logbooks and their return context.

**Requires** [R066](academic-structure.md#r066) `/configuration/structure/subjects/[id]/progression`

**Unlocks** [R068](academic-structure.md#r068) `/configuration/subjects/[...path]`

**Svelte** [`(app)/configuration/structure/subjects/[[id]]/(tabs)/logbook/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/subjects/%5B%5Bid%5D%5D/%28tabs%29/logbook/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/structure/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/%2Blayout.svelte) · [`(app)/configuration/structure/subjects/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/subjects/%2Blayout.svelte) · [`(app)/configuration/structure/subjects/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/subjects/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**configuration-structure-levels** `create-level`, `edit-level`, `delete-level`, `level-grading`

**configuration-subjects-detail** `create-subject`, `edit-subject`, `delete`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0160` | `/configuration/structure/subjects/[id]/logbook` | Redirection catalogue vers progression |
| `web.scenario.0209` | `/configuration/structure/subjects/[id]/logbook` | Navigation directe — contenu visible |

## R067

### 34. Legacy level selection · `/configuration/structure/subjects/level`

**Verified** · Redirect · [Evidence](evidence/R067.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r067](live.md#audit-r067)

Bootstrap the session, retain trimmed search, and handle the missing level.

**Requires** [R063](academic-structure.md#r063) `/configuration/structure/subjects` · [R128](access-and-workspace.md#r128) `/login`

**Unlocks** [R067D](academic-structure.md#r067d) `/configuration/structure/subjects/level/[level]` · [R068](academic-structure.md#r068) `/configuration/subjects/[...path]`

**Svelte** [`(app)/configuration/structure/subjects/level/[[level]]/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/subjects/level/%5B%5Blevel%5D%5D/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/structure/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/%2Blayout.svelte) · [`(app)/configuration/structure/subjects/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/subjects/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**configuration-structure-levels** `create-level`, `edit-level`, `delete-level`, `level-grading`

**configuration-subjects-detail** `create-subject`, `edit-subject`, `delete`

No dedicated QA row. Add a direct URL test and record the source behavior in the review.

## R067D

### 35. Legacy named level · `/configuration/structure/subjects/level/[level]`

**Verified** · Redirect · [Evidence](evidence/R067D.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r067d](live.md#audit-r067d)

Resolve encoded ID or name to gradeLevel. Omit unknown levels and discard unrelated query keys.

**Requires** [R067](academic-structure.md#r067) `/configuration/structure/subjects/level`

**Unlocks** [R068](academic-structure.md#r068) `/configuration/subjects/[...path]`

**Svelte** [`(app)/configuration/structure/subjects/level/[[level]]/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/subjects/level/%5B%5Blevel%5D%5D/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/structure/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/%2Blayout.svelte) · [`(app)/configuration/structure/subjects/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/subjects/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**configuration-structure-levels** `create-level`, `edit-level`, `delete-level`, `level-grading`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0161` | `/configuration/structure/subjects/level/[level]` | Redirect vers /configuration/structure/subjects?gradeLevel=[id] |
| `web.scenario.0301` | `/configuration/structure/subjects/level/[level]` | Redirect — cible attendue |

## R068

### 36. Old subject paths · `/configuration/subjects/[...path]`

**Verified** · Redirect · [Evidence](evidence/R068.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r068](live.md#audit-r068)

Map the empty path, record, progression, logbook and level tails to the structure URLs with query preservation.

**Requires** [R063](academic-structure.md#r063) `/configuration/structure/subjects` · [R064](academic-structure.md#r064) `/configuration/structure/subjects/[id]` · [R065](academic-structure.md#r065) `/configuration/structure/subjects/[id]/logbook` · [R066](academic-structure.md#r066) `/configuration/structure/subjects/[id]/progression` · [R067](academic-structure.md#r067) `/configuration/structure/subjects/level` · [R067D](academic-structure.md#r067d) `/configuration/structure/subjects/level/[level]`

**Unlocks** None

**Svelte** [`(app)/configuration/subjects/[...path]/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/subjects/%5B...path%5D/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0402` | `/configuration/subjects` | Redirect — cible attendue |

## R052

### 37. Old report models · `/configuration/report-cards`

**Verified** · Redirect · [Evidence](evidence/R052.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r052](live.md#audit-r052)

Route to Subjects with gradeLevel only. Track the difference from the older models specification.

**Requires** [R063](academic-structure.md#r063) `/configuration/structure/subjects`

**Unlocks** [R052D](academic-structure.md#r052d) `/configuration/report-cards/[id]`

**Svelte** [`(app)/configuration/report-cards/[[id]]/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/report-cards/%5B%5Bid%5D%5D/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

No dedicated QA row. Add a direct URL test and record the source behavior in the review.

## R052D

### 38. Old report model record · `/configuration/report-cards/[id]`

**Verified** · Redirect · [Evidence](evidence/R052D.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r052d](live.md#audit-r052d)

Check a supplied model ID and the actual gradeLevel-only redirect. Never infer a model editor.

**Requires** [R052](academic-structure.md#r052) `/configuration/report-cards`

**Unlocks** None

**Svelte** [`(app)/configuration/report-cards/[[id]]/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/report-cards/%5B%5Bid%5D%5D/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.configuration.report-cards.redirect` | `/configuration/report-cards/[id]` | Redirect — cible attendue |

## R062

### 39. Structure model links · `/configuration/structure/details/report-cards/[...rest]`

**Verified** · Redirect · [Evidence](evidence/R062.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r062](live.md#audit-r062)

Test empty and nested report-card tails, retain only gradeLevel and reconcile the source redirect to Subjects.

**Requires** [R063](academic-structure.md#r063) `/configuration/structure/subjects`

**Unlocks** None

**Svelte** [`(app)/configuration/structure/details/report-cards/[...rest]/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/details/report-cards/%5B...rest%5D/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/structure/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/%2Blayout.svelte) · [`(app)/configuration/structure/details/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/details/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**configuration-structure-levels** `create-level`, `edit-level`, `delete-level`, `level-grading`

No dedicated QA row. Add a direct URL test and record the source behavior in the review.

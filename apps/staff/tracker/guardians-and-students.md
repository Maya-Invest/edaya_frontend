# Guardians and students

[Implementation order](README.md) · [Review procedure](guide.md) · [Journeys](journeys.md)

Generated from [the plan](plan.txt) and the Svelte sources. Edit evidence separately. Each modal name is a candidate to check for access, target and tab applicability.

## R093

### 62. Guardian directory · `/school/guardians`

**Verified** · Page · [Evidence](evidence/R093.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r093](live.md#audit-r093)

Filters, matching totals, search, create and invitation flow with parent grants.

**Requires** [S001](access-and-workspace.md#s001) App shell · [R127](access-and-workspace.md#r127) `/invite/[role]/[token]`

**Unlocks** [R094](guardians-and-students.md#r094) `/school/guardians/[id]` · [R102](guardians-and-students.md#r102) `/school/students` · [R069](operations-and-dashboard.md#r069) `/configuration/tools`

**Journeys** [J05](journeys.md#j05) · [J15](journeys.md#j15)

**Svelte** [`(app)/school/guardians/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/guardians/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/guardians/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/guardians/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `school.guardians` · `PARENT_READ`

**authenticated-app** `account-profile`

**school-guardians-list** `create`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0042` | `/school/guardians` | Liste — affichage / recherche |
| `web.scenario.0043` | `/school/guardians` | Créer tuteur |
| `web.scenario.0274` | `/school/guardians` | Navigation directe — contenu visible |
| `web.scenario.0303` | `/school/guardians?modal=create` | Modal deep-link ?modal=create |
| `web.scenario.0367` | `/school/guardians` | Sidebar — lien school.guardians accessible |

## R094

### 63. Guardian record · `/school/guardians/[id]`

**Verified** · Page · [Evidence](evidence/R094.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r094](live.md#audit-r094)

Contact changes, linked pupils, priorities, relationship commands, removal and invitation state. Exercise return from a pupil.

**Requires** [R093](guardians-and-students.md#r093) `/school/guardians`

**Unlocks** [R110](guardians-and-students.md#r110) `/school/students/[id]/profile` · [R089](family-feedback.md#r089) `/school/family-feedback/[id]/audience`

**Journeys** [J05](journeys.md#j05)

**Svelte** [`(app)/school/guardians/[[id]]/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/guardians/%5B%5Bid%5D%5D/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/guardians/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/guardians/%2Blayout.svelte) · [`(app)/school/guardians/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/guardians/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**school-guardians-detail** `create`, `edit-profile`, `guardian-relationship`, `delete`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0044` | `/school/guardians/[id]` | Drawer — éditer |
| `web.scenario.0045` | `/school/guardians/[id]` | Élèves liés |
| `web.scenario.0275` | `/school/guardians/[id]` | Navigation directe — contenu visible |
| `web.scenario.0318` | `/school/guardians/[id]?modal=edit-profile` | Modal deep-link ?modal=edit-profile |

## R102

### 64. Student directory · `/school/students`

**Verified** · Page · [Evidence](evidence/R102.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [intake](live.md#intake)

Student query, filters, photo review, columns, selection, pagination, export, creation, subject selection and bulk outcomes.

**Requires** [R060](academic-structure.md#r060) `/configuration/structure/classes/[id]/profile` · [R047](school-and-reference-data.md#r047) `/configuration/other/placement-statuses` · [R093](guardians-and-students.md#r093) `/school/guardians`

**Unlocks** [R110](guardians-and-students.md#r110) `/school/students/[id]/profile` · [R013](guardians-and-students.md#r013) `/classes/[classId]/students` · [R074](fees-and-payments.md#r074) `/finance/billing` · [R069](operations-and-dashboard.md#r069) `/configuration/tools` · [R072](operations-and-dashboard.md#r072) `/dashboard`

**Journeys** [J03](journeys.md#j03) · [J05](journeys.md#j05) · [J06](journeys.md#j06) · [J15](journeys.md#j15) · [J17](journeys.md#j17)

**Svelte** [`(app)/school/students/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/students/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `school.students` · `STUDENT_READ`

**authenticated-app** `account-profile`

**school-students-list** `create`, `subject-selection`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0020` | `/school/students` | Liste — affichage |
| `web.scenario.0021` | `/school/students` | Recherche |
| `web.scenario.0022` | `/school/students` | Filtre classe |
| `web.scenario.0023` | `/school/students` | Filtre statut (actif / inactif / archivé) |
| `web.scenario.0024` | `/school/students` | Tri colonnes |
| `web.scenario.0025` | `/school/students` | Pagination / charger plus |
| `web.scenario.0026` | `/school/students` | Créer élève (modal) |
| `web.scenario.0027` | `/school/students` | Export sélection |
| `web.scenario.0265` | `/school/students` | Navigation directe — contenu visible |
| `web.scenario.0302` | `/school/students?modal=create` | Modal deep-link ?modal=create |
| `web.scenario.0366` | `/school/students` | Sidebar — lien school.students accessible |

## R110

### 65. Student profile · `/school/students/[id]/profile`

**Verified** · Tab · [Evidence](evidence/R110.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [profile](live.md#profile) · [portrait-review](live.md#portrait-review)

Visible IDs, correction, photos, personal and annual details, health grants, status, notes and guardian links. Retain list state.

**Requires** [R102](guardians-and-students.md#r102) `/school/students` · [R094](guardians-and-students.md#r094) `/school/guardians/[id]`

**Unlocks** [R103](guardians-and-students.md#r103) `/school/students/[id]` · [R106](guardians-and-students.md#r106) `/school/students/[id]/enrollments` · [R105](guardians-and-students.md#r105) `/school/students/[id]/documents` · [R021](guardians-and-students.md#r021) `/classes/[classId]/students/[id]/profile` · [R104](attendance-and-incidents.md#r104) `/school/students/[id]/attendance` · [R086](attendance-and-incidents.md#r086) `/school/events` · [R109](attendance-and-incidents.md#r109) `/school/students/[id]/incidents` · [R108](assessments-and-reporting.md#r108) `/school/students/[id]/grades` · [R111](assessments-and-reporting.md#r111) `/school/students/[id]/report-card` · [R107](fees-and-payments.md#r107) `/school/students/[id]/finances`

**Journeys** [J05](journeys.md#j05) · [J06](journeys.md#j06)

**Svelte** [`(app)/school/students/[[id]]/(tabs)/profile/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%5B%5Bid%5D%5D/%28tabs%29/profile/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/students/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%2Blayout.svelte) · [`(app)/school/students/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**school-students-detail** `create`, `change-status`, `placement-history`, `report-comments`, `edit-profile`, `edit-annual-profile`, `remove-annual-profile`, `guardian-relationship`, `enrollment-progression`, `subject-selection`, `edit-health`, `change-class`, `link-guardian`, `note`, `edit-note`, `add-absence`, `add-incident`, `generate-document`, `void-document`, `annual-report-card`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0028` | `/school/students/[id]/profile` | Ouvrir drawer profil |
| `web.scenario.0029` | `/school/students/[id]/profile` | Éditer profil |
| `web.scenario.0030` | `/school/students/[id]/profile` | Photo |
| `web.scenario.0031` | `/school/students/[id]/profile` | Notes pédagogiques — créer / éditer |
| `web.scenario.0032` | `/school/students/[id]/profile` | Changer classe |
| `web.scenario.0033` | `/school/students/[id]/profile` | Changer statut élève |
| `web.scenario.0270` | `/school/students/[id]/profile` | Navigation directe — contenu visible |
| `web.scenario.0312` | `/school/students/[id]/profile?modal=edit-profile` | Modal deep-link ?modal=edit-profile |
| `web.student-profile.school.status` | `/school/students/[id]/profile?modal=change-status` | Modal deep-link ?modal=change-status |
| `web.scenario.0313` | `/school/students/[id]/profile?modal=change-class` | Modal deep-link ?modal=change-class |
| `web.scenario.0314` | `/school/students/[id]/profile?modal=link-guardian` | Modal deep-link ?modal=link-guardian |
| `web.scenario.0315` | `/school/students/[id]/profile?modal=note` | Modal deep-link ?modal=note |

## R103

### 66. Student default tab · `/school/students/[id]`

**Verified** · Redirect · [Evidence](evidence/R103.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [profile](live.md#profile)

Preserve the list query and open the school student profile by ID.

**Requires** [R110](guardians-and-students.md#r110) `/school/students/[id]/profile`

**Unlocks** None

**Journeys** [J05](journeys.md#j05)

**Svelte** [`(app)/school/students/[[id]]/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%5B%5Bid%5D%5D/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/students/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%2Blayout.svelte) · [`(app)/school/students/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**school-students-detail** `create`, `change-status`, `placement-history`, `report-comments`, `edit-profile`, `edit-annual-profile`, `remove-annual-profile`, `guardian-relationship`, `enrollment-progression`, `subject-selection`, `edit-health`, `change-class`, `link-guardian`, `note`, `edit-note`, `add-absence`, `add-incident`, `generate-document`, `void-document`, `annual-report-card`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0287` | `/school/students/[id]` | Redirect — cible attendue |

## R106

### 67. Student enrollments · `/school/students/[id]/enrollments`

**Verified** · Tab · [Evidence](evidence/R106.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [intake](live.md#intake)

Placement history, class changes, subject choices, progression and prior schooling across years.

**Requires** [R110](guardians-and-students.md#r110) `/school/students/[id]/profile` · [R063](academic-structure.md#r063) `/configuration/structure/subjects` · [R047](school-and-reference-data.md#r047) `/configuration/other/placement-statuses`

**Unlocks** [R013](guardians-and-students.md#r013) `/classes/[classId]/students` · [R017](guardians-and-students.md#r017) `/classes/[classId]/students/[id]/enrollments` · [R028](teaching-and-timetable.md#r028) `/classes/[classId]/teaching/[id]/students` · [R079](fees-and-payments.md#r079) `/finance/fees/[feeId]` · [R089](family-feedback.md#r089) `/school/family-feedback/[id]/audience`

**Journeys** [J06](journeys.md#j06)

**Svelte** [`(app)/school/students/[[id]]/(tabs)/enrollments/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%5B%5Bid%5D%5D/%28tabs%29/enrollments/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/students/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%2Blayout.svelte) · [`(app)/school/students/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**school-students-detail** `create`, `change-status`, `placement-history`, `report-comments`, `edit-profile`, `edit-annual-profile`, `remove-annual-profile`, `guardian-relationship`, `enrollment-progression`, `subject-selection`, `edit-health`, `change-class`, `link-guardian`, `note`, `edit-note`, `add-absence`, `add-incident`, `generate-document`, `void-document`, `annual-report-card`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0039` | `/school/students/[id]/enrollments` | Historique inscriptions |
| `web.student-profile.school.enrollments` | `/school/students/[id]/enrollments` | Navigation directe — contenu visible |

## R105

### 68. Student documents · `/school/students/[id]/documents`

**Verified** · Tab · [Evidence](evidence/R105.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [documents](live.md#documents) · [reports](live.md#reports)

Issued history, generation, download, invalidation and missing file behavior.

**Requires** [R110](guardians-and-students.md#r110) `/school/students/[id]/profile` · [R054](school-and-reference-data.md#r054) `/configuration/school`

**Unlocks** [R016](guardians-and-students.md#r016) `/classes/[classId]/students/[id]/documents`

**Journeys** [J16](journeys.md#j16)

**Svelte** [`(app)/school/students/[[id]]/(tabs)/documents/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%5B%5Bid%5D%5D/%28tabs%29/documents/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/students/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%2Blayout.svelte) · [`(app)/school/students/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**school-students-detail** `create`, `change-status`, `placement-history`, `report-comments`, `edit-profile`, `edit-annual-profile`, `remove-annual-profile`, `guardian-relationship`, `enrollment-progression`, `subject-selection`, `edit-health`, `change-class`, `link-guardian`, `note`, `edit-note`, `add-absence`, `add-incident`, `generate-document`, `void-document`, `annual-report-card`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0040` | `/school/students/[id]/documents` | Historique documents |
| `web.scenario.0041` | `/school/students/[id]/documents` | Générer / télécharger / annuler |
| `web.scenario.0271` | `/school/students/[id]/documents` | Navigation directe — contenu visible |

## R013

### 69. Class roster · `/classes/[classId]/students`

**Verified** · Page · [Evidence](evidence/R013.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [intake](live.md#intake) · [cards](live.md#cards)

Class-constrained search, filters, totals, create and export. Keep class context independent of the school directory.

**Requires** [R102](guardians-and-students.md#r102) `/school/students` · [R060](academic-structure.md#r060) `/configuration/structure/classes/[id]/profile` · [R106](guardians-and-students.md#r106) `/school/students/[id]/enrollments`

**Unlocks** [R003](guardians-and-students.md#r003) `/classes/[classId]` · [R021](guardians-and-students.md#r021) `/classes/[classId]/students/[id]/profile` · [R024](teaching-and-timetable.md#r024) `/classes/[classId]/teaching` · [R004](attendance-and-incidents.md#r004) `/classes/[classId]/attendance` · [R072](operations-and-dashboard.md#r072) `/dashboard`

**Journeys** [J05](journeys.md#j05) · [J06](journeys.md#j06) · [J17](journeys.md#j17)

**Svelte** [`(app)/classes/[classId]/students/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`(app)/classes/[classId]/students/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `classes.students` · `CLASS_READ`, `STUDENT_READ`

**authenticated-app** `account-profile`

**class-students-list** `create`, `subject-selection`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0089` | `/classes/[classId]/students` | Liste élèves classe |
| `web.scenario.0090` | `/classes/[classId]/students` | Filtres |
| `web.scenario.0091` | `/classes/[classId]/students` | Créer élève (scope classe) |
| `web.scenario.0223` | `/classes/[classId]/students` | Navigation directe — contenu visible |
| `web.scenario.0338` | `/classes/[classId]/students?modal=create` | Modal deep-link ?modal=create |
| `web.scenario.0375` | `/classes/[classId]/students` | Sidebar — lien tab.students accessible |

## R003

### 70. Class entry · `/classes/[classId]`

**Verified** · Redirect · [Evidence](evidence/R003.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r003](live.md#audit-r003)

Resolve the requested class to its roster, including an inaccessible or stale class.

**Requires** [R013](guardians-and-students.md#r013) `/classes/[classId]/students`

**Unlocks** None

**Svelte** [`(app)/classes/[classId]/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0088` | `/classes/[classId]` | Redirect vers /students |

## R021

### 71. Class student profile · `/classes/[classId]/students/[id]/profile`

**Verified** · Tab · [Evidence](evidence/R021.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [profile](live.md#profile) · [portrait-review](live.md#portrait-review)

Recheck class scope for personal facts, health, guardian return, notes, status and photos. Restore the roster.

**Requires** [R013](guardians-and-students.md#r013) `/classes/[classId]/students` · [R110](guardians-and-students.md#r110) `/school/students/[id]/profile`

**Unlocks** [R014](guardians-and-students.md#r014) `/classes/[classId]/students/[id]` · [R017](guardians-and-students.md#r017) `/classes/[classId]/students/[id]/enrollments` · [R016](guardians-and-students.md#r016) `/classes/[classId]/students/[id]/documents` · [R015](attendance-and-incidents.md#r015) `/classes/[classId]/students/[id]/attendance` · [R020](attendance-and-incidents.md#r020) `/classes/[classId]/students/[id]/incidents` · [R019](assessments-and-reporting.md#r019) `/classes/[classId]/students/[id]/grades` · [R022](assessments-and-reporting.md#r022) `/classes/[classId]/students/[id]/report-card` · [R018](fees-and-payments.md#r018) `/classes/[classId]/students/[id]/finances`

**Journeys** [J05](journeys.md#j05)

**Svelte** [`(app)/classes/[classId]/students/[[id]]/(tabs)/profile/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%5B%5Bid%5D%5D/%28tabs%29/profile/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`(app)/classes/[classId]/students/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%2Blayout.svelte) · [`(app)/classes/[classId]/students/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**class-students-detail** `create`, `change-status`, `placement-history`, `report-comments`, `edit-profile`, `edit-annual-profile`, `remove-annual-profile`, `guardian-relationship`, `enrollment-progression`, `subject-selection`, `edit-health`, `change-class`, `link-guardian`, `note`, `edit-note`, `add-absence`, `add-incident`, `generate-document`, `void-document`, `annual-report-card`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0092` | `/classes/[classId]/students/[id]/profile` | Profil élève |
| `web.scenario.0228` | `/classes/[classId]/students/[id]/profile` | Navigation directe — contenu visible |
| `web.student-profile.class.status` | `/classes/[classId]/students/[id]/profile?modal=change-status` | Modal deep-link ?modal=change-status |

## R014

### 72. Class student default tab · `/classes/[classId]/students/[id]`

**Verified** · Redirect · [Evidence](evidence/R014.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [profile](live.md#profile)

Keep class ID, student ID and search through the default profile redirect.

**Requires** [R021](guardians-and-students.md#r021) `/classes/[classId]/students/[id]/profile`

**Unlocks** None

**Journeys** [J05](journeys.md#j05)

**Svelte** [`(app)/classes/[classId]/students/[[id]]/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%5B%5Bid%5D%5D/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`(app)/classes/[classId]/students/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%2Blayout.svelte) · [`(app)/classes/[classId]/students/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**class-students-detail** `create`, `change-status`, `placement-history`, `report-comments`, `edit-profile`, `edit-annual-profile`, `remove-annual-profile`, `guardian-relationship`, `enrollment-progression`, `subject-selection`, `edit-health`, `change-class`, `link-guardian`, `note`, `edit-note`, `add-absence`, `add-incident`, `generate-document`, `void-document`, `annual-report-card`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0295` | `/classes/[classId]/students/[id]` | Redirect — cible attendue |

## R017

### 73. Class student enrollments · `/classes/[classId]/students/[id]/enrollments`

**Verified** · Tab · [Evidence](evidence/R017.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [intake](live.md#intake)

Reuse placement history, progression and optional subjects. Verify roster return after a transfer.

**Requires** [R021](guardians-and-students.md#r021) `/classes/[classId]/students/[id]/profile` · [R106](guardians-and-students.md#r106) `/school/students/[id]/enrollments`

**Unlocks** None

**Journeys** [J06](journeys.md#j06)

**Svelte** [`(app)/classes/[classId]/students/[[id]]/(tabs)/enrollments/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%5B%5Bid%5D%5D/%28tabs%29/enrollments/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`(app)/classes/[classId]/students/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%2Blayout.svelte) · [`(app)/classes/[classId]/students/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**class-students-detail** `create`, `change-status`, `placement-history`, `report-comments`, `edit-profile`, `edit-annual-profile`, `remove-annual-profile`, `guardian-relationship`, `enrollment-progression`, `subject-selection`, `edit-health`, `change-class`, `link-guardian`, `note`, `edit-note`, `add-absence`, `add-incident`, `generate-document`, `void-document`, `annual-report-card`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0098` | `/classes/[classId]/students/[id]/enrollments` | Inscriptions |
| `web.student-profile.class.enrollments` | `/classes/[classId]/students/[id]/enrollments` | Navigation directe — contenu visible |

## R016

### 74. Class student documents · `/classes/[classId]/students/[id]/documents`

**Verified** · Tab · [Evidence](evidence/R016.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [documents](live.md#documents) · [reports](live.md#reports)

Class-bound document issue, download and cancellation with independent authority.

**Requires** [R021](guardians-and-students.md#r021) `/classes/[classId]/students/[id]/profile` · [R105](guardians-and-students.md#r105) `/school/students/[id]/documents`

**Unlocks** None

**Journeys** [J16](journeys.md#j16)

**Svelte** [`(app)/classes/[classId]/students/[[id]]/(tabs)/documents/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%5B%5Bid%5D%5D/%28tabs%29/documents/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`(app)/classes/[classId]/students/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%2Blayout.svelte) · [`(app)/classes/[classId]/students/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**class-students-detail** `create`, `change-status`, `placement-history`, `report-comments`, `edit-profile`, `edit-annual-profile`, `remove-annual-profile`, `guardian-relationship`, `enrollment-progression`, `subject-selection`, `edit-health`, `change-class`, `link-guardian`, `note`, `edit-note`, `add-absence`, `add-incident`, `generate-document`, `void-document`, `annual-report-card`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0099` | `/classes/[classId]/students/[id]/documents` | Documents |
| `web.scenario.0229` | `/classes/[classId]/students/[id]/documents` | Navigation directe — contenu visible |

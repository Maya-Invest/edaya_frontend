# Assessments and reporting

[Implementation order](README.md) · [Review procedure](guide.md) · [Journeys](journeys.md)

Generated from [the plan](plan.txt) and the Svelte sources. Edit evidence separately. Each modal name is a candidate to check for access, target and tab applicability.

## R006

### 96. Class assessments · `/classes/[classId]/evaluations`

**Verified** · Page · [Evidence](evidence/R006.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [grading](live.md#grading)

Filter by type and term, distinguish homework, create assessments and keep locked periods read-only.

**Requires** [R024](teaching-and-timetable.md#r024) `/classes/[classId]/teaching` · [R028](teaching-and-timetable.md#r028) `/classes/[classId]/teaching/[id]/students` · [R035](school-and-reference-data.md#r035) `/configuration/academic` · [R039](school-and-reference-data.md#r039) `/configuration/grade-scales`

**Unlocks** [R008](assessments-and-reporting.md#r008) `/classes/[classId]/evaluations/[id]/details` · [R010](assessments-and-reporting.md#r010) `/classes/[classId]/homework` · [R118](assessments-and-reporting.md#r118) `/school/teachers/[id]/evaluations` · [R072](operations-and-dashboard.md#r072) `/dashboard`

**Journeys** [J10](journeys.md#j10) · [J17](journeys.md#j17)

**Svelte** [`(app)/classes/[classId]/evaluations/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/evaluations/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`(app)/classes/[classId]/evaluations/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/evaluations/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `classes.evaluations` · `ASSESSMENT_READ`, `ASSESSMENT_MANAGE`, `GRADE_READ`, `GRADE_MANAGE`

**authenticated-app** `account-profile`

**class-evaluations-list** `create`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0110` | `/classes/[classId]/evaluations` | Liste — filtre type |
| `web.scenario.0111` | `/classes/[classId]/evaluations` | Créer évaluation |
| `web.scenario.0112` | `/classes/[classId]/evaluations` | Éditer / supprimer |
| `web.scenario.0220` | `/classes/[classId]/evaluations` | Navigation directe — contenu visible |
| `web.scenario.0378` | `/classes/[classId]/evaluations` | Sidebar — lien tab.evaluations accessible |

## R008

### 97. Assessment details · `/classes/[classId]/evaluations/[id]/details`

**Verified** · Tab · [Evidence](evidence/R008.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [grading](live.md#grading)

Metadata, attachments, edit and delete, grading policy and stale record handling.

**Requires** [R006](assessments-and-reporting.md#r006) `/classes/[classId]/evaluations`

**Unlocks** [R007](assessments-and-reporting.md#r007) `/classes/[classId]/evaluations/[id]` · [R009](assessments-and-reporting.md#r009) `/classes/[classId]/evaluations/[id]/grading`

**Journeys** [J10](journeys.md#j10)

**Svelte** [`(app)/classes/[classId]/evaluations/[[id]]/(tabs)/details/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/evaluations/%5B%5Bid%5D%5D/%28tabs%29/details/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`(app)/classes/[classId]/evaluations/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/evaluations/%2Blayout.svelte) · [`(app)/classes/[classId]/evaluations/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/evaluations/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**class-evaluations-detail** `edit`, `delete`, `attach`, `grade-entry`, `correct-mark`, `submit-marks`, `request-correction`, `approve-correction`, `reject-correction`, `withdraw-correction`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0113` | `/classes/[classId]/evaluations/[id]/details` | Métadonnées évaluation |
| `web.scenario.0222` | `/classes/[classId]/evaluations/[id]/details` | Navigation directe — contenu visible |

## R007

### 98. Assessment default tab · `/classes/[classId]/evaluations/[id]`

**Verified** · Redirect · [Evidence](evidence/R007.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [grading](live.md#grading)

Route a bare evaluation to Details with the class context and query.

**Requires** [R008](assessments-and-reporting.md#r008) `/classes/[classId]/evaluations/[id]/details`

**Unlocks** [R010D](assessments-and-reporting.md#r010d) `/classes/[classId]/homework/[id]`

**Svelte** [`(app)/classes/[classId]/evaluations/[[id]]/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/evaluations/%5B%5Bid%5D%5D/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`(app)/classes/[classId]/evaluations/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/evaluations/%2Blayout.svelte) · [`(app)/classes/[classId]/evaluations/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/evaluations/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**class-evaluations-detail** `edit`, `delete`, `attach`, `grade-entry`, `correct-mark`, `submit-marks`, `request-correction`, `approve-correction`, `reject-correction`, `withdraw-correction`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0296` | `/classes/[classId]/evaluations/[id]` | Redirect — cible attendue |

## R010

### 99. Legacy homework list · `/classes/[classId]/homework`

**Verified** · Redirect · [Evidence](evidence/R010.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [grading](live.md#grading)

Use the permanent class evaluation redirect and verify filter behavior.

**Requires** [R006](assessments-and-reporting.md#r006) `/classes/[classId]/evaluations`

**Unlocks** [R010D](assessments-and-reporting.md#r010d) `/classes/[classId]/homework/[id]`

**Svelte** [`(app)/classes/[classId]/homework/[[id]]/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/homework/%5B%5Bid%5D%5D/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

No dedicated QA row. Add a direct URL test and record the source behavior in the review.

## R010D

### 100. Legacy homework record · `/classes/[classId]/homework/[id]`

**Verified** · Redirect · [Evidence](evidence/R010D.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [grading](live.md#grading)

Preserve assessment identity through the permanent redirect and default Details tab.

**Requires** [R010](assessments-and-reporting.md#r010) `/classes/[classId]/homework` · [R007](assessments-and-reporting.md#r007) `/classes/[classId]/evaluations/[id]`

**Unlocks** None

**Svelte** [`(app)/classes/[classId]/homework/[[id]]/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/homework/%5B%5Bid%5D%5D/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0298` | `/classes/[classId]/homework/[id]` | Redirect — cible attendue |

## R009

### 101. Grading · `/classes/[classId]/evaluations/[id]/grading`

**Verified** · Tab · [Evidence](evidence/R009.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [grading](live.md#grading)

Keyboard entry, scale validation, draft versus official values, submission, corrections, withdrawal and partial batch results.

**Requires** [R008](assessments-and-reporting.md#r008) `/classes/[classId]/evaluations/[id]/details` · [R028](teaching-and-timetable.md#r028) `/classes/[classId]/teaching/[id]/students`

**Unlocks** [R118](assessments-and-reporting.md#r118) `/school/teachers/[id]/evaluations` · [R108](assessments-and-reporting.md#r108) `/school/students/[id]/grades` · [R011](assessments-and-reporting.md#r011) `/classes/[classId]/report-cards` · [R085](assessments-and-reporting.md#r085) `/school/corrections`

**Journeys** [J10](journeys.md#j10)

**Svelte** [`(app)/classes/[classId]/evaluations/[[id]]/(tabs)/grading/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/evaluations/%5B%5Bid%5D%5D/%28tabs%29/grading/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`(app)/classes/[classId]/evaluations/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/evaluations/%2Blayout.svelte) · [`(app)/classes/[classId]/evaluations/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/evaluations/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**class-evaluations-detail** `edit`, `delete`, `attach`, `grade-entry`, `correct-mark`, `submit-marks`, `request-correction`, `approve-correction`, `reject-correction`, `withdraw-correction`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0114` | `/classes/[classId]/evaluations/[id]/grading` | Saisie notes |
| `web.scenario.0221` | `/classes/[classId]/evaluations/[id]/grading` | Navigation directe — contenu visible |

## R118

### 102. Teacher assessments · `/school/teachers/[id]/evaluations`

**Verified** · Tab · [Evidence](evidence/R118.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [grading](live.md#grading)

Teacher-specific periods, assigned assessments, submission and grading access.

**Requires** [R120](teachers-and-assignments.md#r120) `/school/teachers/[id]/profile` · [R006](assessments-and-reporting.md#r006) `/classes/[classId]/evaluations` · [R009](assessments-and-reporting.md#r009) `/classes/[classId]/evaluations/[id]/grading`

**Unlocks** None

**Svelte** [`(app)/school/teachers/[[id]]/(tabs)/evaluations/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%5B%5Bid%5D%5D/%28tabs%29/evaluations/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/teachers/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%2Blayout.svelte) · [`(app)/school/teachers/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**school-teachers-detail** `create`, `edit-profile`, `edit-annual-profile`, `remove-annual-profile`, `delete`, `add-unavailability`, `edit-unavailability`, `delete-unavailability`, `form`, `delete-assignment`, `generate-document`, `void-document`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0057` | `/school/teachers/[id]/evaluations` | Évaluations |
| `web.scenario.0259` | `/school/teachers/[id]/evaluations` | Navigation directe — contenu visible |

## R108

### 103. Student grades · `/school/students/[id]/grades`

**Verified** · Tab · [Evidence](evidence/R108.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [grading](live.md#grading)

Recorded marks, units, terms and missing values with grade-specific grants.

**Requires** [R110](guardians-and-students.md#r110) `/school/students/[id]/profile` · [R009](assessments-and-reporting.md#r009) `/classes/[classId]/evaluations/[id]/grading`

**Unlocks** [R019](assessments-and-reporting.md#r019) `/classes/[classId]/students/[id]/grades`

**Journeys** [J10](journeys.md#j10)

**Svelte** [`(app)/school/students/[[id]]/(tabs)/grades/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%5B%5Bid%5D%5D/%28tabs%29/grades/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/students/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%2Blayout.svelte) · [`(app)/school/students/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**school-students-detail** `create`, `change-status`, `placement-history`, `report-comments`, `edit-profile`, `edit-annual-profile`, `remove-annual-profile`, `guardian-relationship`, `enrollment-progression`, `subject-selection`, `edit-health`, `change-class`, `link-guardian`, `note`, `edit-note`, `add-absence`, `add-incident`, `generate-document`, `void-document`, `annual-report-card`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0034` | `/school/students/[id]/grades` | Consulter notes |
| `web.scenario.0267` | `/school/students/[id]/grades` | Navigation directe — contenu visible |

## R019

### 104. Class student grades · `/classes/[classId]/students/[id]/grades`

**Verified** · Tab · [Evidence](evidence/R019.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [grading](live.md#grading)

Grade history within the class and term. Preserve roster return and denied states.

**Requires** [R021](guardians-and-students.md#r021) `/classes/[classId]/students/[id]/profile` · [R108](assessments-and-reporting.md#r108) `/school/students/[id]/grades`

**Unlocks** None

**Journeys** [J10](journeys.md#j10)

**Svelte** [`(app)/classes/[classId]/students/[[id]]/(tabs)/grades/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%5B%5Bid%5D%5D/%28tabs%29/grades/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`(app)/classes/[classId]/students/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%2Blayout.svelte) · [`(app)/classes/[classId]/students/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**class-students-detail** `create`, `change-status`, `placement-history`, `report-comments`, `edit-profile`, `edit-annual-profile`, `remove-annual-profile`, `guardian-relationship`, `enrollment-progression`, `subject-selection`, `edit-health`, `change-class`, `link-guardian`, `note`, `edit-note`, `add-absence`, `add-incident`, `generate-document`, `void-document`, `annual-report-card`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0093` | `/classes/[classId]/students/[id]/grades` | Notes |
| `web.scenario.0225` | `/classes/[classId]/students/[id]/grades` | Navigation directe — contenu visible |

## R011

### 105. Class report cards · `/classes/[classId]/report-cards`

**Verified** · Page · [Evidence](evidence/R011.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [reports](live.md#reports)

Filter versions, generate per student or class, review, publish and export with revision guards.

**Requires** [R009](assessments-and-reporting.md#r009) `/classes/[classId]/evaluations/[id]/grading` · [R063](academic-structure.md#r063) `/configuration/structure/subjects` · [R005](attendance-and-incidents.md#r005) `/classes/[classId]/attendance/[id]` · [R031](attendance-and-incidents.md#r031) `/classes/[classId]/timetable/[id]/attendance`

**Unlocks** [R012](assessments-and-reporting.md#r012) `/classes/[classId]/report-cards/[id]`

**Journeys** [J10](journeys.md#j10)

**Svelte** [`(app)/classes/[classId]/report-cards/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/report-cards/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`(app)/classes/[classId]/report-cards/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/report-cards/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `classes.reportCards` · `REPORT_CARD_READ`

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0118` | `/classes/[classId]/report-cards` | Liste — filtre statut |
| `web.scenario.0119` | `/classes/[classId]/report-cards` | Générer bulletin élève |
| `web.scenario.0120` | `/classes/[classId]/report-cards` | Générer bulletin classe |
| `web.scenario.0121` | `/classes/[classId]/report-cards` | Publier |
| `web.scenario.0218` | `/classes/[classId]/report-cards` | Navigation directe — contenu visible |
| `web.scenario.0380` | `/classes/[classId]/report-cards` | Sidebar — lien tab.reportCards accessible |

## R012

### 106. Report result · `/classes/[classId]/report-cards/[id]`

**Verified** · Page · [Evidence](evidence/R012.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [reports](live.md#reports)

Selected result, comments, review, publication, version and export. Keep frozen values intact.

**Requires** [R011](assessments-and-reporting.md#r011) `/classes/[classId]/report-cards`

**Unlocks** [R111](assessments-and-reporting.md#r111) `/school/students/[id]/report-card` · [R085](assessments-and-reporting.md#r085) `/school/corrections`

**Journeys** [J10](journeys.md#j10)

**Svelte** [`(app)/classes/[classId]/report-cards/[[id]]/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/report-cards/%5B%5Bid%5D%5D/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`(app)/classes/[classId]/report-cards/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/report-cards/%2Blayout.svelte) · [`(app)/classes/[classId]/report-cards/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/report-cards/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0122` | `/classes/[classId]/report-cards/[id]` | Détail bulletin |
| `web.scenario.0123` | `/classes/[classId]/report-cards/[id]` | Commentaire |
| `web.scenario.0124` | `/classes/[classId]/report-cards/[id]` | Publier |
| `web.scenario.0219` | `/classes/[classId]/report-cards/[id]` | Navigation directe — contenu visible |

## R111

### 107. Student report card · `/school/students/[id]/report-card`

**Verified** · Tab · [Evidence](evidence/R111.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [reports](live.md#reports)

Annual and period snapshots, generation, comments, publication and document access by version.

**Requires** [R110](guardians-and-students.md#r110) `/school/students/[id]/profile` · [R012](assessments-and-reporting.md#r012) `/classes/[classId]/report-cards/[id]`

**Unlocks** [R022](assessments-and-reporting.md#r022) `/classes/[classId]/students/[id]/report-card`

**Journeys** [J10](journeys.md#j10)

**Svelte** [`(app)/school/students/[[id]]/(tabs)/report-card/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%5B%5Bid%5D%5D/%28tabs%29/report-card/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/students/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%2Blayout.svelte) · [`(app)/school/students/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**school-students-detail** `create`, `change-status`, `placement-history`, `report-comments`, `edit-profile`, `edit-annual-profile`, `remove-annual-profile`, `guardian-relationship`, `enrollment-progression`, `subject-selection`, `edit-health`, `change-class`, `link-guardian`, `note`, `edit-note`, `add-absence`, `add-incident`, `generate-document`, `void-document`, `annual-report-card`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0038` | `/school/students/[id]/report-card` | Générer / publier bulletin |
| `web.scenario.0269` | `/school/students/[id]/report-card` | Navigation directe — contenu visible |

## R022

### 108. Class student report card · `/classes/[classId]/students/[id]/report-card`

**Verified** · Tab · [Evidence](evidence/R022.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [reports](live.md#reports)

Verify class-bound period, annual result, versions, comments, publication and export.

**Requires** [R021](guardians-and-students.md#r021) `/classes/[classId]/students/[id]/profile` · [R111](assessments-and-reporting.md#r111) `/school/students/[id]/report-card`

**Unlocks** None

**Journeys** [J10](journeys.md#j10)

**Svelte** [`(app)/classes/[classId]/students/[[id]]/(tabs)/report-card/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%5B%5Bid%5D%5D/%28tabs%29/report-card/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`(app)/classes/[classId]/students/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%2Blayout.svelte) · [`(app)/classes/[classId]/students/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**class-students-detail** `create`, `change-status`, `placement-history`, `report-comments`, `edit-profile`, `edit-annual-profile`, `remove-annual-profile`, `guardian-relationship`, `enrollment-progression`, `subject-selection`, `edit-health`, `change-class`, `link-guardian`, `note`, `edit-note`, `add-absence`, `add-incident`, `generate-document`, `void-document`, `annual-report-card`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0097` | `/classes/[classId]/students/[id]/report-card` | Bulletin |
| `web.scenario.0227` | `/classes/[classId]/students/[id]/report-card` | Navigation directe — contenu visible |

## R085

### 109. Corrections · `/school/corrections`

**Verified** · Page · [Evidence](evidence/R085.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [daily](live.md#daily) · [lesson](live.md#lesson) · [incident](live.md#incident) · [grading](live.md#grading)

Independent queues, counts, filters, correction ID, old values, reasons and allowed decisions for every supported workflow.

**Requires** [R009](assessments-and-reporting.md#r009) `/classes/[classId]/evaluations/[id]/grading` · [R005](attendance-and-incidents.md#r005) `/classes/[classId]/attendance/[id]` · [R031](attendance-and-incidents.md#r031) `/classes/[classId]/timetable/[id]/attendance` · [R026](teaching-and-timetable.md#r026) `/classes/[classId]/teaching/[id]/logbook` · [R033](teaching-and-timetable.md#r033) `/classes/[classId]/timetable/[id]/logbook` · [R086D](attendance-and-incidents.md#r086d) `/school/events/[id]` · [R012](assessments-and-reporting.md#r012) `/classes/[classId]/report-cards/[id]`

**Unlocks** [R095](assessments-and-reporting.md#r095) `/school/marks-review`

**Journeys** [J08](journeys.md#j08) · [J09](journeys.md#j09) · [J10](journeys.md#j10) · [J12](journeys.md#j12)

**Svelte** [`(app)/school/corrections/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/corrections/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `inbox.marksReview` · `GRADE_VALIDATE`, `ATTENDANCE_VALIDATE`, `CLASS_LOGBOOK_VALIDATE`, `DISCIPLINE_VALIDATE`, `REPORT_CARD_REVIEW_COMMENTS`, `REPORT_CARD_PUBLISH`

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0248` | `/school/corrections` | Navigation directe — contenu visible |

## R095

### 110. Former marks review · `/school/marks-review`

**Verified** · Redirect · [Evidence](evidence/R095.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [grading](live.md#grading)

Force workflow=grades while retaining other filters. Check loader behavior before any page component mounts.

**Requires** [R085](assessments-and-reporting.md#r085) `/school/corrections`

**Unlocks** None

**Svelte** [`(app)/school/marks-review/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/marks-review/%2Bpage.svelte) · [`(app)/school/marks-review/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/marks-review/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.school.corrections.legacy-route` | `/school/marks-review` | Redirect — cible attendue |

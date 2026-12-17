# Operations and dashboard

[Implementation order](README.md) · [Review procedure](guide.md) · [Journeys](journeys.md)

Generated from [the plan](plan.txt) and the Svelte sources. Edit evidence separately. Each modal name is a candidate to check for access, target and tab applicability.

## R069

### 143. Tools and imports · `/configuration/tools`

**Verified** · Page · [Evidence](evidence/R069.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r069](live.md#audit-r069)

Validate and resume each of the ten import types, row reports, partial failures and idempotent retries. Test timetable generation and regeneration for selected classes.

**Requires** [R102](guardians-and-students.md#r102) `/school/students` · [R093](guardians-and-students.md#r093) `/school/guardians` · [R097](staff-and-access.md#r097) `/school/staff` · [R113](teachers-and-assignments.md#r113) `/school/teachers` · [R057](academic-structure.md#r057) `/configuration/structure/classes` · [R063](academic-structure.md#r063) `/configuration/structure/subjects` · [R066](academic-structure.md#r066) `/configuration/structure/subjects/[id]/progression` · [R071](teachers-and-assignments.md#r071) `/configuration/tools/teacher-assignments` · [R074](fees-and-payments.md#r074) `/finance/billing` · [R080](fees-and-payments.md#r080) `/finance/payment` · [R029](teaching-and-timetable.md#r029) `/classes/[classId]/timetable`

**Unlocks** None

**Journeys** [J15](journeys.md#j15)

**Svelte** [`(app)/configuration/tools/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/tools/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/tools/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/tools/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `configuration.tools` · `STUDENT_CREATE`, `SCHOOL_STRUCTURE_READ`, `FINANCIAL_REPORT_READ`

**authenticated-app** `account-profile`

**configuration-tools** `import`, `generate-timetable`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0176` | `/configuration/tools` | Hub outils visible |
| `web.scenario.0177` | `/configuration/tools` | Modal import données |
| `web.scenario.0180` | `/configuration/tools` | Planning EDT — générer les séances |
| `web.scenario.0181` | `/configuration/tools` | Planning EDT — régénérer sans doublons |
| `web.scenario.0182` | `/configuration/tools` | Import élèves — template, validation, import, rapport |
| `web.scenario.0183` | `/configuration/tools` | Import tuteurs |
| `web.scenario.0184` | `/configuration/tools` | Import personnel |
| `web.scenario.0185` | `/configuration/tools` | Import enseignants |
| `web.scenario.0186` | `/configuration/tools` | Import classes |
| `web.scenario.0187` | `/configuration/tools` | Import matières |
| `web.scenario.0188` | `/configuration/tools` | Import affectations enseignant |
| `web.scenario.0189` | `/configuration/tools` | Import chapitres |
| `web.scenario.0190` | `/configuration/tools` | Import facturation (prérequis: frais créés) |
| `web.scenario.0191` | `/configuration/tools` | Import paiements (prérequis: facturation élève) |
| `web.scenario.0396` | `/configuration/tools` | Navigation directe — contenu visible |
| `web.scenario.0400` | `/configuration/tools` | Sidebar — lien config.tools accessible |

## R072

### 144. Dashboard · `/dashboard`

**Verified** · Page · [Evidence](evidence/R072.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [dashboard](live.md#dashboard)

Period, timestamp, counts, calendar, class risk, portraits and each authorized action link. Verify absent data separately from zero.

**Requires** [S001](access-and-workspace.md#s001) App shell · [R061](academic-structure.md#r061) `/configuration/structure/details` · [R102](guardians-and-students.md#r102) `/school/students` · [R013](guardians-and-students.md#r013) `/classes/[classId]/students` · [R004](attendance-and-incidents.md#r004) `/classes/[classId]/attendance` · [R006](assessments-and-reporting.md#r006) `/classes/[classId]/evaluations` · [R074](fees-and-payments.md#r074) `/finance/billing` · [R086](attendance-and-incidents.md#r086) `/school/events`

**Unlocks** None

**Journeys** [J01](journeys.md#j01) · [J03](journeys.md#j03) · [J17](journeys.md#j17)

**Svelte** [`(app)/dashboard/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/dashboard/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/dashboard/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/dashboard/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0011` | `/dashboard` | Chargement KPIs |
| `web.scenario.0012` | `/dashboard` | Cartes actions cliquables |
| `web.scenario.0013` | `/dashboard` | États empty / erreur |
| `web.scenario.0239` | `/dashboard` | Navigation directe — contenu visible |
| `web.scenario.0364` | `/dashboard?modal=account-profile` | Modal deep-link ?modal=account-profile |
| `web.scenario.0395` | `/dashboard` | Sidebar — lien nav.dashboard accessible |

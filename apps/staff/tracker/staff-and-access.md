# Staff and access

[Implementation order](README.md) · [Review procedure](guide.md) · [Journeys](journeys.md)

Generated from [the plan](plan.txt) and the Svelte sources. Edit evidence separately. Each modal name is a candidate to check for access, target and tab applicability.

## R051

### 40. Permission profile catalog · `/configuration/permission-profiles`

**Verified** · Page · [Evidence](evidence/R051.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r051](live.md#audit-r051)

Search, create, edit, delete, grant templates and binding impact preview. Separate a preview from effective authority.

**Requires** [S001](access-and-workspace.md#s001) App shell

**Unlocks** [R051D](staff-and-access.md#r051d) `/configuration/permission-profiles/[id]`

**Journeys** [J04](journeys.md#j04)

**Svelte** [`(app)/configuration/permission-profiles/[[id]]/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/permission-profiles/%5B%5Bid%5D%5D/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/permission-profiles/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/permission-profiles/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `configuration.permissionProfiles` · `ACCESS_CONTROL_READ`, `ACCESS_CONTROL_MANAGE`

**authenticated-app** `account-profile`

**configuration-permission-profiles** `create`, `edit`, `delete`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0173` | `/configuration/permission-profiles` | Catalogue des profils |
| `web.scenario.0174` | `/configuration/permission-profiles` | Recherche nom / description |
| `web.scenario.0175` | `/configuration/permission-profiles` | CRUD entrée |
| `web.scenario.0198` | `/configuration/permission-profiles` | Navigation directe — contenu visible |
| `web.scenario.0363` | `/configuration/permission-profiles?modal=create` | Modal deep-link ?modal=create |
| `web.scenario.0394` | `/configuration/permission-profiles` | Sidebar — lien config.permissionProfiles accessible |

## R051D

### 41. Permission profile details · `/configuration/permission-profiles/[id]`

**Verified** · Page · [Evidence](evidence/R051D.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r051d](live.md#audit-r051d)

Read one profile, inspect mixed scopes, check affected assignments and return to the same search.

**Requires** [R051](staff-and-access.md#r051) `/configuration/permission-profiles`

**Unlocks** [R100](staff-and-access.md#r100) `/school/staff/[id]/permissions`

**Journeys** [J04](journeys.md#j04)

**Svelte** [`(app)/configuration/permission-profiles/[[id]]/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/permission-profiles/%5B%5Bid%5D%5D/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/permission-profiles/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/permission-profiles/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**configuration-permission-profiles** `create`, `edit`, `delete`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.configuration.permission-profiles.detail.navigation` | `/configuration/permission-profiles/[id]` | Navigation directe — contenu visible |

## R097

### 42. Staff directory · `/school/staff`

**Verified** · Page · [Evidence](evidence/R097.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r097](live.md#audit-r097)

Search, sort, filter, load more, invite, create and recover partially created accounts.

**Requires** [R048](school-and-reference-data.md#r048) `/configuration/other/staff-roles` · [R127](access-and-workspace.md#r127) `/invite/[role]/[token]`

**Unlocks** [R101](staff-and-access.md#r101) `/school/staff/[id]/profile` · [R099](staff-and-access.md#r099) `/school/staff/[id]/assignments` · [R055](staff-and-access.md#r055) `/configuration/staff` · [R053](staff-and-access.md#r053) `/configuration/roles` · [R069](operations-and-dashboard.md#r069) `/configuration/tools`

**Journeys** [J04](journeys.md#j04) · [J15](journeys.md#j15)

**Svelte** [`(app)/school/staff/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/staff/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/staff/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/staff/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `school.staff` · `STAFF_READ`

**authenticated-app** `account-profile`

**school-staff-list** `create`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0046` | `/school/staff` | Liste |
| `web.scenario.0047` | `/school/staff` | Créer personnel |
| `web.scenario.0280` | `/school/staff` | Navigation directe — contenu visible |
| `web.scenario.0304` | `/school/staff?modal=create` | Modal deep-link ?modal=create |
| `web.scenario.0368` | `/school/staff` | Sidebar — lien config.staff accessible |

## R101

### 43. Staff profile · `/school/staff/[id]/profile`

**Verified** · Tab · [Evidence](evidence/R101.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r101](live.md#audit-r101)

Personal and employment information, descriptive role, edit, invitation status and protected fields.

**Requires** [R097](staff-and-access.md#r097) `/school/staff`

**Unlocks** [R098](staff-and-access.md#r098) `/school/staff/[id]` · [R100](staff-and-access.md#r100) `/school/staff/[id]/permissions` · [R059](staff-and-access.md#r059) `/configuration/structure/classes/[id]/assignments` · [R086](attendance-and-incidents.md#r086) `/school/events`

**Journeys** [J04](journeys.md#j04)

**Svelte** [`(app)/school/staff/[[id]]/(tabs)/profile/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/staff/%5B%5Bid%5D%5D/%28tabs%29/profile/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/staff/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/staff/%2Blayout.svelte) · [`(app)/school/staff/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/staff/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**school-staff-detail** `create`, `edit-profile`, `delete`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0048` | `/school/staff/[id]/profile` | Éditer profil |
| `web.scenario.0283` | `/school/staff/[id]/profile` | Navigation directe — contenu visible |
| `web.scenario.0319` | `/school/staff/[id]/profile?modal=edit-profile` | Modal deep-link ?modal=edit-profile |

## R098

### 44. Staff default tab · `/school/staff/[id]`

**Verified** · Redirect · [Evidence](evidence/R098.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r098](live.md#audit-r098)

Keep query keys and select the staff profile for a bare staff ID.

**Requires** [R101](staff-and-access.md#r101) `/school/staff/[id]/profile`

**Unlocks** [R055D](staff-and-access.md#r055d) `/configuration/staff/[id]` · [R053D](staff-and-access.md#r053d) `/configuration/roles/[role]`

**Svelte** [`(app)/school/staff/[[id]]/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/staff/%5B%5Bid%5D%5D/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/staff/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/staff/%2Blayout.svelte) · [`(app)/school/staff/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/staff/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**school-staff-detail** `create`, `edit-profile`, `delete`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0288` | `/school/staff/[id]` | Redirect — cible attendue |

## R100

### 45. Staff permissions · `/school/staff/[id]/permissions`

**Verified** · Tab · [Evidence](evidence/R100.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r100](live.md#audit-r100)

Profile binding, manual assignments, resource selections, impact, effective access and eligible reorder with boundaries and rollback.

**Requires** [R101](staff-and-access.md#r101) `/school/staff/[id]/profile` · [R051D](staff-and-access.md#r051d) `/configuration/permission-profiles/[id]` · [R060](academic-structure.md#r060) `/configuration/structure/classes/[id]/profile` · [R063](academic-structure.md#r063) `/configuration/structure/subjects`

**Unlocks** [R099](staff-and-access.md#r099) `/school/staff/[id]/assignments` · [R053D](staff-and-access.md#r053d) `/configuration/roles/[role]` · [R059](staff-and-access.md#r059) `/configuration/structure/classes/[id]/assignments` · [R082](staff-and-access.md#r082) `/school/administration`

**Journeys** [J04](journeys.md#j04)

**Svelte** [`(app)/school/staff/[[id]]/(tabs)/permissions/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/staff/%5B%5Bid%5D%5D/%28tabs%29/permissions/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/staff/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/staff/%2Blayout.svelte) · [`(app)/school/staff/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/staff/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**school-staff-detail** `create`, `edit-profile`, `delete`

**school-staff-permissions** `add-permission`, `delete-permission`, `apply-profile`, `remove-profile`, `default-scopes`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0049` | `/school/staff/[id]/permissions` | Assigner permissions |
| `web.scenario.0282` | `/school/staff/[id]/permissions` | Navigation directe — contenu visible |
| `web.scenario.0320` | `/school/staff/[id]/permissions?modal=add-permission` | Modal deep-link ?modal=add-permission |

## R099

### 46. Former assignment tab · `/school/staff/[id]/assignments`

**Verified** · Redirect · [Evidence](evidence/R099.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r099](live.md#audit-r099)

Move to Permissions with the original query, or to Staff when the ID is absent.

**Requires** [R100](staff-and-access.md#r100) `/school/staff/[id]/permissions` · [R097](staff-and-access.md#r097) `/school/staff`

**Unlocks** None

**Journeys** [J04](journeys.md#j04)

**Svelte** [`(app)/school/staff/[[id]]/(tabs)/assignments/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/staff/%5B%5Bid%5D%5D/%28tabs%29/assignments/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/staff/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/staff/%2Blayout.svelte) · [`(app)/school/staff/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/staff/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0050` | `/school/staff/[id]/assignments` | Redirect — cible attendue |

## R055

### 47. Legacy staff list · `/configuration/staff`

**Verified** · Redirect · [Evidence](evidence/R055.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r055](live.md#audit-r055)

Move to the Staff directory with the source search parameters.

**Requires** [R097](staff-and-access.md#r097) `/school/staff`

**Unlocks** [R055D](staff-and-access.md#r055d) `/configuration/staff/[id]`

**Svelte** [`(app)/configuration/staff/[[id]]/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/staff/%5B%5Bid%5D%5D/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

No dedicated QA row. Add a direct URL test and record the source behavior in the review.

## R055D

### 48. Legacy staff record · `/configuration/staff/[id]`

**Verified** · Redirect · [Evidence](evidence/R055D.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r055d](live.md#audit-r055d)

Retain staff identity and query through the canonical default tab.

**Requires** [R098](staff-and-access.md#r098) `/school/staff/[id]` · [R055](staff-and-access.md#r055) `/configuration/staff`

**Unlocks** None

**Svelte** [`(app)/configuration/staff/[[id]]/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/staff/%5B%5Bid%5D%5D/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0299` | `/configuration/staff/[id]` | Redirect — cible attendue |

## R053

### 49. Legacy roles list · `/configuration/roles`

**Verified** · Redirect · [Evidence](evidence/R053.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r053](live.md#audit-r053)

Open the Staff directory. Keep the obsolete role matrix unavailable.

**Requires** [R097](staff-and-access.md#r097) `/school/staff`

**Unlocks** [R053D](staff-and-access.md#r053d) `/configuration/roles/[role]`

**Svelte** [`(app)/configuration/roles/[[role]]/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/roles/%5B%5Brole%5D%5D/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

No dedicated QA row. Add a direct URL test and record the source behavior in the review.

## R053D

### 50. Legacy role link · `/configuration/roles/[role]`

**Verified** · Redirect · [Evidence](evidence/R053D.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r053d](live.md#audit-r053d)

Verify that the supplied value is treated as a staff ID by the loader. Check profile versus Permissions landing against the contract.

**Requires** [R098](staff-and-access.md#r098) `/school/staff/[id]` · [R100](staff-and-access.md#r100) `/school/staff/[id]/permissions` · [R053](staff-and-access.md#r053) `/configuration/roles`

**Unlocks** None

**Svelte** [`(app)/configuration/roles/[[role]]/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/roles/%5B%5Brole%5D%5D/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0300` | `/configuration/roles/[role]` | Redirect — cible attendue |

## R059

### 51. Class assignments · `/configuration/structure/classes/[id]/assignments`

**Verified** · Tab · [Evidence](evidence/R059.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [class-access](live.md#class-access)

Class-level staff bindings, permissions and independent add or remove outcomes for the selected year.

**Requires** [R060](academic-structure.md#r060) `/configuration/structure/classes/[id]/profile` · [R101](staff-and-access.md#r101) `/school/staff/[id]/profile` · [R100](staff-and-access.md#r100) `/school/staff/[id]/permissions`

**Unlocks** [R036](staff-and-access.md#r036) `/configuration/classes/[...path]` · [R071](teachers-and-assignments.md#r071) `/configuration/tools/teacher-assignments`

**Journeys** [J04](journeys.md#j04)

**Svelte** [`(app)/configuration/structure/classes/[[id]]/(tabs)/assignments/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/classes/%5B%5Bid%5D%5D/%28tabs%29/assignments/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/structure/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/%2Blayout.svelte) · [`(app)/configuration/structure/classes/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/classes/%2Blayout.svelte) · [`(app)/configuration/structure/classes/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/structure/classes/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**configuration-structure-levels** `create-level`, `edit-level`, `delete-level`, `level-grading`

**configuration-classes-detail** `create`, `edit`

**configuration-classes-assignments** `form`, `delete-assignment`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0155` | `/configuration/structure/classes/[id]/assignments` | Affectations staff |
| `web.scenario.0200` | `/configuration/structure/classes/[id]/assignments` | Navigation directe — contenu visible |
| `web.scenario.0352` | `/configuration/structure/classes/[id]/assignments?modal=form` | Modal deep-link ?modal=form |

## R036

### 52. Old class paths · `/configuration/classes/[...path]`

**Verified** · Redirect · [Evidence](evidence/R036.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r036](live.md#audit-r036)

Test empty, record, profile and assignments tails. Preserve filters and identifiers through the structure redirect.

**Requires** [R057](academic-structure.md#r057) `/configuration/structure/classes` · [R058](academic-structure.md#r058) `/configuration/structure/classes/[id]` · [R059](staff-and-access.md#r059) `/configuration/structure/classes/[id]/assignments` · [R060](academic-structure.md#r060) `/configuration/structure/classes/[id]/profile`

**Unlocks** None

**Svelte** [`(app)/configuration/classes/[...path]/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/classes/%5B...path%5D/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0403` | `/configuration/classes` | Redirect — cible attendue |

## R082

### 53. School administration · `/school/administration`

**Verified** · Page · [Evidence](evidence/R082.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [support](live.md#support) · [ownership](live.md#ownership)

Owner and school access controls, restricted actions, confirmation and fresh grants. Distinguish Support and platform roles.

**Requires** [R100](staff-and-access.md#r100) `/school/staff/[id]/permissions` · [R054](school-and-reference-data.md#r054) `/configuration/school`

**Unlocks** None

**Journeys** [J04](journeys.md#j04)

**Svelte** [`(app)/school/administration/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/administration/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `school.administration` · `ACCESS_CONTROL_MANAGE`

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.administration.school.direct` | `/school/administration` | Navigation directe — contenu visible |
| `web.administration.school.sidebar` | `/school/administration` | Sidebar — lien school.administration accessible |

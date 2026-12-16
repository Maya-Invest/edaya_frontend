# Family feedback

[Implementation order](README.md) · [Review procedure](guide.md) · [Journeys](journeys.md)

Generated from [the plan](plan.txt) and the Svelte sources. Edit evidence separately. Each modal name is a candidate to check for access, target and tab applicability.

## R037

### 135. Feedback templates · `/configuration/family-feedback-templates`

**Verified** · Page · [Evidence](evidence/R037.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r037](live.md#audit-r037)

Question templates, revision history, editing and in-use rules.

**Requires** [S001](access-and-workspace.md#s001) App shell

**Unlocks** [R087](family-feedback.md#r087) `/school/family-feedback`

**Journeys** [J14](journeys.md#j14)

**Svelte** [`(app)/configuration/family-feedback-templates/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/family-feedback-templates/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/family-feedback-templates/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/family-feedback-templates/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `configuration.familyFeedbackTemplates` · `FAMILY_FEEDBACK_CAMPAIGN_READ`, `FAMILY_FEEDBACK_CAMPAIGN_MANAGE`

**authenticated-app** `account-profile`

**configuration-family-feedback-templates** `create`, `edit`, `archive`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.configuration.family-feedback-templates.direct` | `/configuration/family-feedback-templates` | Navigation directe — contenu visible |
| `web.configuration.family-feedback-templates.modal.create` | `/configuration/family-feedback-templates?modal=create` | Modal deep-link ?modal=create |
| `web.configuration.family-feedback-templates.sidebar` | `/configuration/family-feedback-templates` | Sidebar — lien config.familyFeedbackTemplates accessible |

## R087

### 136. Campaigns · `/school/family-feedback`

**Verified** · Page · [Evidence](evidence/R087.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r087](live.md#audit-r087)

Filter by status, create from a template, check school and campaign authority.

**Requires** [R037](family-feedback.md#r037) `/configuration/family-feedback-templates` · [R115](teachers-and-assignments.md#r115) `/school/teachers/[id]/assignments`

**Unlocks** [R092](family-feedback.md#r092) `/school/family-feedback/[id]/setup`

**Journeys** [J14](journeys.md#j14)

**Svelte** [`(app)/school/family-feedback/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/family-feedback/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/family-feedback/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/family-feedback/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `school.familyFeedback` · `FAMILY_FEEDBACK_CAMPAIGN_READ`, `FAMILY_FEEDBACK_CAMPAIGN_MANAGE`, `FAMILY_FEEDBACK_PUBLISH`

**authenticated-app** `account-profile`

**school-family-feedback-list** `create`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0075` | `/school/family-feedback` | Liste — filtre statut |
| `web.scenario.0076` | `/school/family-feedback` | Créer campagne |
| `web.scenario.0250` | `/school/family-feedback` | Navigation directe — contenu visible |
| `web.scenario.0310` | `/school/family-feedback?modal=create` | Modal deep-link ?modal=create |
| `web.scenario.0373` | `/school/family-feedback` | Sidebar — lien school.familyFeedback accessible |

## R092

### 137. Campaign setup · `/school/family-feedback/[id]/setup`

**Verified** · Tab · [Evidence](evidence/R092.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r092](live.md#audit-r092)

Draft questions, schedule, opening and closing transitions with source eligibility rules.

**Requires** [R087](family-feedback.md#r087) `/school/family-feedback`

**Unlocks** [R088](family-feedback.md#r088) `/school/family-feedback/[id]` · [R089](family-feedback.md#r089) `/school/family-feedback/[id]/audience`

**Journeys** [J14](journeys.md#j14)

**Svelte** [`(app)/school/family-feedback/[[id]]/(tabs)/setup/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/family-feedback/%5B%5Bid%5D%5D/%28tabs%29/setup/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/family-feedback/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/family-feedback/%2Blayout.svelte) · [`(app)/school/family-feedback/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/family-feedback/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**school-family-feedback-detail** `create`, `edit`, `schedule`, `open`, `close`, `cancel`, `theme`, `publish`, `archive`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0077` | `/school/family-feedback/[id]/setup` | Paramétrage |
| `web.scenario.0078` | `/school/family-feedback/[id]/setup` | Éditer calendrier |
| `web.scenario.0080` | `/school/family-feedback/[id]/setup` | Planifier / ouvrir / clôturer |
| `web.scenario.0251` | `/school/family-feedback/[id]/setup` | Navigation directe — contenu visible |
| `web.scenario.0327` | `/school/family-feedback/[id]/setup?modal=edit` | Modal deep-link ?modal=edit |
| `web.scenario.0329` | `/school/family-feedback/[id]/setup?modal=schedule` | Modal deep-link ?modal=schedule |
| `web.scenario.0330` | `/school/family-feedback/[id]/setup?modal=open` | Modal deep-link ?modal=open |
| `web.scenario.0331` | `/school/family-feedback/[id]/setup?modal=close` | Modal deep-link ?modal=close |
| `web.scenario.0332` | `/school/family-feedback/[id]/setup?modal=cancel` | Modal deep-link ?modal=cancel |

## R088

### 138. Campaign default tab · `/school/family-feedback/[id]`

**Verified** · Redirect · [Evidence](evidence/R088.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r088](live.md#audit-r088)

Preserve the query and select Setup for a bare campaign ID.

**Requires** [R092](family-feedback.md#r092) `/school/family-feedback/[id]/setup`

**Unlocks** None

**Svelte** [`(app)/school/family-feedback/[[id]]/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/family-feedback/%5B%5Bid%5D%5D/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/family-feedback/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/family-feedback/%2Blayout.svelte) · [`(app)/school/family-feedback/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/family-feedback/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**school-family-feedback-detail** `create`, `edit`, `schedule`, `open`, `close`, `cancel`, `theme`, `publish`, `archive`

No dedicated QA row. Add a direct URL test and record the source behavior in the review.

## R089

### 139. Campaign audience · `/school/family-feedback/[id]/audience`

**Verified** · Tab · [Evidence](evidence/R089.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r089](live.md#audit-r089)

Eligible recipients and targets, snapshots, exclusions and late changes.

**Requires** [R092](family-feedback.md#r092) `/school/family-feedback/[id]/setup` · [R106](guardians-and-students.md#r106) `/school/students/[id]/enrollments` · [R094](guardians-and-students.md#r094) `/school/guardians/[id]`

**Unlocks** [R090](family-feedback.md#r090) `/school/family-feedback/[id]/moderation`

**Journeys** [J14](journeys.md#j14)

**Svelte** [`(app)/school/family-feedback/[[id]]/(tabs)/audience/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/family-feedback/%5B%5Bid%5D%5D/%28tabs%29/audience/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/family-feedback/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/family-feedback/%2Blayout.svelte) · [`(app)/school/family-feedback/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/family-feedback/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**school-family-feedback-detail** `create`, `edit`, `schedule`, `open`, `close`, `cancel`, `theme`, `publish`, `archive`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0081` | `/school/family-feedback/[id]/audience` | Audience |
| `web.scenario.0253` | `/school/family-feedback/[id]/audience` | Navigation directe — contenu visible |

## R090

### 140. Campaign moderation · `/school/family-feedback/[id]/moderation`

**Verified** · Tab · [Evidence](evidence/R090.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r090](live.md#audit-r090)

Themes, comments, moderation outcomes and suppression of protected responses.

**Requires** [R089](family-feedback.md#r089) `/school/family-feedback/[id]/audience`

**Unlocks** [R091](family-feedback.md#r091) `/school/family-feedback/[id]/results`

**Journeys** [J14](journeys.md#j14)

**Svelte** [`(app)/school/family-feedback/[[id]]/(tabs)/moderation/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/family-feedback/%5B%5Bid%5D%5D/%28tabs%29/moderation/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/family-feedback/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/family-feedback/%2Blayout.svelte) · [`(app)/school/family-feedback/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/family-feedback/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**school-family-feedback-detail** `create`, `edit`, `schedule`, `open`, `close`, `cancel`, `theme`, `publish`, `archive`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0082` | `/school/family-feedback/[id]/moderation` | Thèmes et commentaires |
| `web.scenario.0254` | `/school/family-feedback/[id]/moderation` | Navigation directe — contenu visible |
| `web.scenario.0333` | `/school/family-feedback/[id]/moderation?modal=theme` | Modal deep-link ?modal=theme |

## R091

### 141. Campaign results · `/school/family-feedback/[id]/results`

**Verified** · Tab · [Evidence](evidence/R091.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r091](live.md#audit-r091)

Target-specific aggregates, thresholds, retry, publication and access to suppressed results.

**Requires** [R090](family-feedback.md#r090) `/school/family-feedback/[id]/moderation`

**Unlocks** [R119](family-feedback.md#r119) `/school/teachers/[id]/family-feedback`

**Journeys** [J14](journeys.md#j14)

**Svelte** [`(app)/school/family-feedback/[[id]]/(tabs)/results/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/family-feedback/%5B%5Bid%5D%5D/%28tabs%29/results/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/family-feedback/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/family-feedback/%2Blayout.svelte) · [`(app)/school/family-feedback/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/family-feedback/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**school-family-feedback-detail** `create`, `edit`, `schedule`, `open`, `close`, `cancel`, `theme`, `publish`, `archive`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0083` | `/school/family-feedback/[id]/results` | Agrégats et publication |
| `web.scenario.0252` | `/school/family-feedback/[id]/results` | Navigation directe — contenu visible |
| `web.scenario.0334` | `/school/family-feedback/[id]/results?modal=publish` | Modal deep-link ?modal=publish |
| `web.scenario.0335` | `/school/family-feedback/[id]/results?modal=archive` | Modal deep-link ?modal=archive |

## R119

### 142. Teacher feedback · `/school/teachers/[id]/family-feedback`

**Verified** · Tab · [Evidence](evidence/R119.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r119](live.md#audit-r119)

Only authorized published results for this teacher, including threshold and unavailable states.

**Requires** [R120](teachers-and-assignments.md#r120) `/school/teachers/[id]/profile` · [R091](family-feedback.md#r091) `/school/family-feedback/[id]/results`

**Unlocks** None

**Journeys** [J14](journeys.md#j14)

**Svelte** [`(app)/school/teachers/[[id]]/(tabs)/family-feedback/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%5B%5Bid%5D%5D/%28tabs%29/family-feedback/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/teachers/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%2Blayout.svelte) · [`(app)/school/teachers/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/teachers/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**school-teachers-detail** `create`, `edit-profile`, `edit-annual-profile`, `remove-annual-profile`, `delete`, `add-unavailability`, `edit-unavailability`, `delete-unavailability`, `form`, `delete-assignment`, `generate-document`, `void-document`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0058` | `/school/teachers/[id]/family-feedback` | Retour des familles |
| `web.scenario.0260` | `/school/teachers/[id]/family-feedback` | Navigation directe — contenu visible |

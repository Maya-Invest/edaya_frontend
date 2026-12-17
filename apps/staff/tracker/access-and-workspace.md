# Access and workspace

[Implementation order](README.md) · [Review procedure](guide.md) · [Journeys](journeys.md)

Generated from [the plan](plan.txt) and the Svelte sources. Edit evidence separately. Each modal name is a candidate to check for access, target and tab applicability.

## R128

### 1. Sign in · `/login`

**Verified** · Page · [Evidence](evidence/R128.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r128](live.md#audit-r128)

Email and phone, OTP delivery and expiry, enrollment, recovery, eligible registration, terms, outage and portal rejection.

**Requires** None

**Unlocks** [R129](access-and-workspace.md#r129) `/login/demo` · [R124](access-and-workspace.md#r124) `/account/security` · [R126](access-and-workspace.md#r126) `/invite` · [R130](access-and-workspace.md#r130) `/onboarding` · [R122](access-and-workspace.md#r122) `/` · [R131](access-and-workspace.md#r131) `/support` · [R067](academic-structure.md#r067) `/configuration/structure/subjects/level`

**Journeys** [J01](journeys.md#j01) · [J02](journeys.md#j02)

**Svelte** [`login/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/login/%2Bpage.svelte)

**Inherited and shared files** [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

| Scenario | Svelte target | Source check |
|---|---|---|
| `auth.04faf759` | `/login` | Affichage page connexion |
| `auth.ea9c0b75` | `/login` | Connexion OTP — succès |
| `auth.106ce7d5` | `/login` | Connexion OTP — erreur visible (message rouge inline) |
| `auth.37898642` | `/login` | Onglet signup (si activé) |
| `auth.90233791` | `/login` | Banner API indisponible |

## R129

### 2. Demo login · `/login/demo`

**Verified** · Page · [Evidence](evidence/R129.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r129](live.md#audit-r129)

Check the development switch and disabled redirect. Verify actual prefill behavior against the older picker scenarios. Keep shortcuts out of release.

**Requires** [R128](access-and-workspace.md#r128) `/login`

**Unlocks** None

**Svelte** [`login/demo/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/login/demo/%2Bpage.svelte) · [`login/demo/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/login/demo/%2Bpage.ts)

**Inherited and shared files** [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

| Scenario | Svelte target | Source check |
|---|---|---|
| `auth.2740649c` | `/login/demo` | Affichage comptes démo (dev) |
| `auth.d01a4f27` | `/login/demo` | Connexion via picker démo |

## R124

### 3. Account security · `/account/security`

**Verified** · Page · [Evidence](evidence/R124.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r124](live.md#audit-r124)

Allow access without a school. Verify identifiers, unlink confirmation, MFA, recovery codes and return to the originating account section.

**Requires** [R128](access-and-workspace.md#r128) `/login`

**Unlocks** [R127](access-and-workspace.md#r127) `/invite/[role]/[token]` · [S001](access-and-workspace.md#s001) App shell · [R002](notifications-and-communications.md#r002) `/account/notifications`

**Journeys** [J01](journeys.md#j01) · [J02](journeys.md#j02) · [J03](journeys.md#j03)

**Svelte** [`account/security/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/account/security/%2Bpage.svelte)

**Inherited and shared files** [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0286` | `/account/security` | Navigation directe — contenu visible |

## R126

### 4. Invitation entry · `/invite`

**Verified** · Page · [Evidence](evidence/R126.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r126](live.md#audit-r126)

Show instructions for a missing link and language choice. Test the sign-in exit. Token acceptance belongs to the addressed invitation.

**Requires** [R128](access-and-workspace.md#r128) `/login`

**Unlocks** [R127](access-and-workspace.md#r127) `/invite/[role]/[token]`

**Journeys** [J02](journeys.md#j02)

**Svelte** [`invite/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/invite/%2Bpage.svelte)

**Inherited and shared files** [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.invitation.teacher.link` | `/invite` | Navigation directe — contenu visible |

## R127

### 5. Invitation claim · `/invite/[role]/[token]`

**Verified** · Page · [Evidence](evidence/R127.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [invitation](live.md#invitation)

Preserve role, token and issuer through authentication, explicit acceptance, invalid or revoked claims and retry. Reject a non-Rust issuer before sending a secret.

**Requires** [R126](access-and-workspace.md#r126) `/invite` · [R124](access-and-workspace.md#r124) `/account/security`

**Unlocks** [R125](access-and-workspace.md#r125) `/account_linking/[role]/[token]` · [R130](access-and-workspace.md#r130) `/onboarding` · [R097](staff-and-access.md#r097) `/school/staff` · [R113](teachers-and-assignments.md#r113) `/school/teachers` · [R093](guardians-and-students.md#r093) `/school/guardians`

**Journeys** [J02](journeys.md#j02)

**Svelte** [`invite/[role]/[token]/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/invite/%5Brole%5D/%5Btoken%5D/%2Bpage.svelte) · [`invite/[role]/[token]/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/invite/%5Brole%5D/%5Btoken%5D/%2Bpage.ts)

**Inherited and shared files** [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

| Scenario | Svelte target | Source check |
|---|---|---|
| `auth.927e9ced` | `/invite` | Code invalide / expiré / révoqué |
| `auth.641b7ce6` | `/invite` | Acceptation invitation (signup ou login) |

## R125

### 6. Account linking redirect · `/account_linking/[role]/[token]`

**Verified** · Redirect · [Evidence](evidence/R125.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r125](live.md#audit-r125)

Check hosted and local redirects. Encode role and token, retain the allowed issuer, redact secrets and avoid accepting on navigation.

**Requires** [R127](access-and-workspace.md#r127) `/invite/[role]/[token]`

**Unlocks** None

**Journeys** [J02](journeys.md#j02)

**Svelte** [`account_linking/[role]/[token]/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/account_linking/%5Brole%5D/%5Btoken%5D/%2Bpage.svelte) · [`account_linking/[role]/[token]/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/account_linking/%5Brole%5D/%5Btoken%5D/%2Bpage.ts)

**Inherited and shared files** [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

No dedicated QA row. Add a direct URL test and record the source behavior in the review.

## R130

### 7. Onboarding · `/onboarding`

**Verified** · Page · [Evidence](evidence/R130.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r130](live.md#audit-r130)

School, Structure, Staff and Review. Verify step ceilings, saved drafts, term dates, invite validation, provisioning and resumption of the same attempt.

**Requires** [R128](access-and-workspace.md#r128) `/login` · [R127](access-and-workspace.md#r127) `/invite/[role]/[token]`

**Unlocks** [R122](access-and-workspace.md#r122) `/`

**Journeys** [J01](journeys.md#j01) · [J02](journeys.md#j02)

**Svelte** [`onboarding/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/onboarding/%2Bpage.svelte)

**Inherited and shared files** [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts) · [`onboarding/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/onboarding/%2Blayout.svelte)

| Scenario | Svelte target | Source check |
|---|---|---|
| `onboarding.42e55aed` | `/onboarding` | Redirect vers ?step=1 |
| `onboarding.e57c845f` | `/onboarding?step=1` | Formulaire profil école — validation |
| `onboarding.c22b800a` | `/onboarding?step=1` | Submit étape 1 |
| `onboarding.945a7077` | `/onboarding?step=1` | Draft persisté après refresh |
| `onboarding.40ac29b1` | `/onboarding?step=1` | Type période trimestre — dates auto |
| `onboarding.d1014d4a` | `/onboarding?step=1` | Type période semestre — dates S1 et S2 auto |
| `onboarding.e01f5552` | `/onboarding?step=1` | Ajout / suppression période |
| `onboarding.e4940928` | `/onboarding?step=2` | Sélection template structure |
| `onboarding.932f8d73` | `/onboarding?step=2` | Drawer chapitres |
| `onboarding.add98c1f` | `/onboarding?step=2` | Submit étape 2 |
| `onboarding.f48c79a6` | `/onboarding?step=3` | Ajouter invites staff |
| `onboarding.d83c0f76` | `/onboarding?step=3` | Skip invites |
| `onboarding.73d6282c` | `/onboarding?step=3` | Validation email |
| `onboarding.e55eef72` | `/onboarding?step=4` | Résumé provision |
| `onboarding.10429f00` | `/onboarding?step=4` | Fin onboarding → application |
| `onboarding.f3b74639` | `/onboarding` | Navigation steps limitée à maxReachedStep |

## R122

### 8. Root entry · `/`

**Verified** · Page · [Evidence](evidence/R122.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r122](live.md#audit-r122)

Restore once, send anonymous users to login, finish authenticated routing, retry failures and discard late responses.

**Requires** [R128](access-and-workspace.md#r128) `/login` · [R130](access-and-workspace.md#r130) `/onboarding`

**Unlocks** [S001](access-and-workspace.md#s001) App shell

**Journeys** [J01](journeys.md#j01)

**Svelte** [`+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Bpage.svelte)

**Inherited and shared files** [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

| Scenario | Svelte target | Source check |
|---|---|---|
| `auth.aa654eaf` | `/` | Redirect vers /login |

## S001

### 9. Authenticated shell · App shell

**Verified** · Shell · [Evidence](evidence/S001.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [years](live.md#years)

Check guarded navigation, account profile query and return, locale, theme, school and year, denied links, workspace disposal, dirty work, expired access, logout and the shared error view.

**Requires** [R122](access-and-workspace.md#r122) `/` · [R124](access-and-workspace.md#r124) `/account/security`

**Unlocks** [R123](access-and-workspace.md#r123) `/__design` · [R054](school-and-reference-data.md#r054) `/configuration/school` · [R044](school-and-reference-data.md#r044) `/configuration/other/academic-disciplines` · [R047](school-and-reference-data.md#r047) `/configuration/other/placement-statuses` · [R048](school-and-reference-data.md#r048) `/configuration/other/staff-roles` · [R045](school-and-reference-data.md#r045) `/configuration/other/discipline` · [R049](school-and-reference-data.md#r049) `/configuration/other/subject-categories` · [R051](staff-and-access.md#r051) `/configuration/permission-profiles` · [R093](guardians-and-students.md#r093) `/school/guardians` · [R002](notifications-and-communications.md#r002) `/account/notifications` · [R041](notifications-and-communications.md#r041) `/configuration/notifications` · [R001](notifications-and-communications.md#r001) `/account/inbox` · [R096](notifications-and-communications.md#r096) `/school/messages` · [R083](notifications-and-communications.md#r083) `/school/announcements` · [R037](family-feedback.md#r037) `/configuration/family-feedback-templates` · [R072](operations-and-dashboard.md#r072) `/dashboard`

**Journeys** [J01](journeys.md#j01) · [J02](journeys.md#j02) · [J03](journeys.md#j03)

**Svelte** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte)

**Inherited and shared files** [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0001` | `(app)` | Non connecté → redirect /login |
| `web.scenario.0002` | `(app)` | Onboarding incomplet → redirect /onboarding |
| `web.scenario.0003` | `(app)` | Sidebar — modules visibles selon permissions |
| `web.scenario.0004` | `(app)` | URL sans permission → redirect /dashboard |
| `web.scenario.0005` | `(app)` | Sélecteur école |
| `web.scenario.0006` | `(app)` | Sélecteur année scolaire |
| `web.scenario.0007` | `(app)` | Changement langue FR/EN |
| `web.scenario.0008` | `(app)` | Avatar — modal profil |
| `web.scenario.0009` | `(app)` | Logout |
| `web.scenario.0010` | `(app)` | ?modal=account-profile ouvre profil |
| `web.scenario.0192` | `(multi-comptes)` | Compte enseignant — sidebar filtrée |
| `web.scenario.0193` | `(multi-comptes)` | Compte éducateur — sidebar filtrée |
| `web.scenario.0194` | `(multi-comptes)` | URL finance sans droit → /dashboard |
| `web.scenario.0195` | `(multi-comptes)` | Boutons CRUD masqués (PermissionGate) |

## R131

### 10. Support · `/support`

**Verified** · Page · [Evidence](evidence/R131.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [support](live.md#support)

Check account help, allowed support actions and recovery outside a school workspace. Keep school administration separate.

**Requires** [R128](access-and-workspace.md#r128) `/login`

**Unlocks** None

**Journeys** [J03](journeys.md#j03)

**Svelte** [`support/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/support/%2Bpage.svelte)

**Inherited and shared files** [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.administration.support.direct` | `/support` | Navigation directe — contenu visible |

## R123

### 11. Design specimens · `/__design`

**Verified** · Dev · [Evidence](evidence/R123.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r123](live.md#audit-r123)

Inventory the dev fixtures. Reuse Admin pack equivalents. Verify the release guard and absence of sample actions or navigation.

**Requires** [S001](access-and-workspace.md#s001) App shell

**Unlocks** None

**Svelte** [`__design/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/__design/%2Bpage.svelte) · [`__design/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/__design/%2Bpage.ts)

**Inherited and shared files** [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

No dedicated QA row. Add a direct URL test and record the source behavior in the review.

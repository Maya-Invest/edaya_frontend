# Admin and Staff web promotion checklist · version 2

Use a fresh copy for each candidate and environment. Record the reviewer, UTC time, commits, build digests, evidence and decision per app. A missing critical result means hold. [Release setup](reference/ci-setup.md#web-workers) describes the publishers. This checklist grants no deployment authority.

## Destinations

All names below end in `.edayaplus.com`. Prefix **every** name with `staging.` for staging. These are planned transfers. Verify live ownership separately.

| Host | Before the switch | After acceptance |
| --- | --- | --- |
| admin | Svelte Admin | Flutter Admin |
| staff | Verify the existing staging alias and provisioned production destination | Flutter Staff |
| app | Svelte Staff and mobile link files | Entry with role choice, Staff bookmarks, invitations and mobile link files |
| guardian, teacher | Verify role hosts and installed-app handling | Same role and environment, with a working browser fallback |

- [ ] Record active Worker, domains, routes, TLS, deployment receipts, fallback version and recovery contact for each host. Resolve competing Admin scripts. Account for app-dart and admin-dart aliases. Stop on ambiguous ownership.
- [ ] Compare the full dev diff with remote staging. Use only a same-repository dev → staging PR. Review web, shared package, font, native store and workflow effects before a merge that can publish. Isolate unaccepted releases. Retain independent branch checks and protected environment approval.
- [ ] Verify the deployed Rust version and origin lists before publishing dependent clients. Regenerate clients with the selected backend. Check school additions separately from the frozen schema hash. Verify both generations on the same isolated stores. No storage conversion or reset belongs to this switch.

## Separate acceptance records

Use [Admin parity](../apps/admin/README.md#feature-parity) and [Staff parity](../apps/staff/PARITY.md) with the current Svelte release. Record a matched Svelte and Flutter attempt for every supported outcome. Include role and grants, environment, browser version, locale, starting state, expected result, actual result, denial, interruption and readback. Use synthetic data and redact captures. Record onboarding, mobile handoff and link tests separately from app tests.

- [ ] Admin operators and support users can search large directories, assign an organization, handle invitations, inspect incidents, jobs or delivery and manage grants. Confirm old links, stale updates, cancellation and restricted access. Verify the saved scope and audit once.
- [ ] Staff can create or take ownership of a school, import records, find and transfer students, manage family links and return to the same list. Test scheduling conflicts, attendance, corrections, marks, report cards with images, finance, messages and documents. Check denied and revoked access, draft recovery, a lost payment response and a deliberate second payment.
- [ ] Compare unaided completion, median effort, time, user errors and observed failures on the same representative tasks against predeclared thresholds. Require lower effort, fewer user errors and fewer observed failures than Svelte, with regression coverage for failures. Require team preference for the visual design and coverage of supported workflows and exceptions.
- [ ] Pass every critical case and resolve high-impact regressions. Record each lesser gap with impact, decision, owner and revisit date. Obtain explicit team and owner acceptance for each app. Repeat affected tests on any change.

## Switch and restore

- [ ] Exercise old bookmarks and both invitation prefixes, school transfer fragments, expired links, login return, history, wrong role, cache refresh, session expiry and logout. Check association JSON and test installed and browser-only devices. Reconcile unsent work before changing origins. Never transfer session credentials.
- [ ] Rehearse per-host restoration with both publishers held. Use the [recovery runbook](web-recovery.md). Older legacy commands deploy both sites. Restore the recorded versions and bindings independently of publication. Keep the accepted API state and reconcile outstanding effects before reopening. Stop on wrong scope, duplicate effects, lost work, broken links, failed critical flows or ownership drift.
- [ ] Obtain explicit approval of versions, window, operator, limits and fallback for each live move. On staging transfer Admin first and leave app unchanged. Confirm Staff and all role destinations before transferring app to Entry. Observe a representative daily operating cycle with all roles.
- [ ] Require separate Rust production acceptance, then repeat with separate production approvals. Retain exact prior artifacts for at least seven full days after the last successful production web switch. Extend retention for incidents, outstanding dependencies or unexplained traffic.
- [ ] Verify an ordinary Flutter release and independent recovery before separate owner approval for legacy retirement. Archive the Svelte repository read-only with history and tags. Preserve recovery records, shared hosts, active redirects, mobile associations and shared infrastructure. Retire only individually approved resources used exclusively by Svelte. Backend retirement needs separate approval.

# Live integration testing

`dart run edaya_repo:repo test integration` runs the API, guardian and teacher suites independently and aggregates JSON outcomes. `dart run edaya_repo:repo ci validate-integration` validates their current artifacts. CI runs each suite in a separate job against its own disposable seeded stack. Each job saves diagnostics and a sanitized `.ci-evidence/integration/<suite>.json` report. Qualification requires matching evidence for all three suites. A failed child never prevents the other local suites from executing.

Run these commands from the repository root with an owned, disposable seeded local API and its private OTP capture configured. The runner enables `EDAYA_INTEGRATION_TESTS=1` automatically. Pass `api`, `guardian_v2` or `teacher_v2` after `test integration` to run one suite. Run `dart run edaya_repo:repo ci integration` to provision disposable Rust Workers for all three suites, or append one suite ID to reproduce its CI job. Run `dart run edaya_repo:repo test rust admin` for the isolated browser suite. See [Admin setup](../../apps/admin/README.md).

For individual API tests, use the native test runner from `tooling/integration_tests`:

```bash
EDAYA_INTEGRATION_TESTS=1 dart -DTEST_OTP_ACCESS=true test --tags integration --name 'test name'
```

This focused run does not produce the complete runner evidence required for qualification.

### Staging smoke

Use already provisioned private fixture sessions, without OTP capture or a test clock. From the repository root:

```bash
EDAYA_API_URL=https://staging.api.edayaplus.com \
SEED_AUTH_SESSIONS_FILE=/absolute/path/to/private-sessions.json \
dart run edaya_repo:repo maintenance smoke
```

The session file must have mode `0600` and contain sessions for the smoke suite's seeded teacher and guardian accounts. Leave `EDAYA_TEST_OTP_FILE` and `EDAYA_TEST_CLOCK_FILE` unset and `TEST_OTP_ACCESS` unset or `false`. The runner writes the sanitized result to `.ci-evidence/staging-smoke/summary.json` in the mobile repository.

### Integration coverage

Feature/action contracts are in `tooling/integration_tests/features.json`; live scenario IDs are in `scenarios.json`. The unit job runs the named `widgetScenarios`, walks both production GoRouter trees, and compares them with the feature registry. It seals the observed routes and successful widget cases in `.ci-evidence/widget-contracts.json` for the same source fingerprint. Non-route actions and overlays must be registered explicitly. Update contract and assertions in the same feature PR. Reviewers verify behavioral meaning; an opened screen cannot prove a saved mutation.

The gate rejects empty discovery, duplicate IDs, missing or removed scenarios, unmapped routes, fixture failures, blocked tests, unexpected skips, machine-reported errors even with exit zero, incomplete streams and stale source fingerprints. Edit first, then rerun the complete suites. `dart run edaya_repo:repo test tooling` verifies these failure modes.

Live Flutter widget tests use production controllers, routes and real local HTTP services without a device or emulator. OTP is captured at the Identity delivery port; enrollment and verification still use the real identity application. The private mailbox, authenticator secrets and recovery codes must not be uploaded. The runner redacts JSON string values without corrupting machine events.

Mutable fixtures belong to their scenario. Reuse immutable school catalogs only. Dispose scopes, clear local session/settings state and reset outboxes between independent scenarios. Screenshot-generation suites remain separate from functional tests.

Coverage limits: actual WhatsApp/SMS/email delivery, push delivery, camera, native file opening, native secure storage and future support-assisted recovery require separate validation.

CI backend selection, credentials, required gates and evidence handling are described in [ci-setup.md](./ci-setup.md). All matrix jobs use one resolved backend SHA and matching release contracts.

`teacher.account.signature` draws a signature through the production editor, saves it using real private upload commands, verifies the teacher's stored attachment, replaces it with a new attachment and confirms removal. Unit/widget tests additionally cover alpha/proportions, rectangular cropping, invalid images, undo/clear/cancel, interrupted PUTs, failed completion/removal, receipt reuse and profile/sign-out races. Native gallery/camera selection and permission dialogs remain device validation; the editor and controller run in the Flutter test harness.

## Authenticated startup

Run `dart run melos run verify` and `dart run edaya_repo:repo ci integration` for the isolated API, Guardian and Teacher checks. The session tests exercise background push setup, registration retries, account transitions and notification navigation. The integration stack uses disposable accounts.

Measure cold starts separately on dedicated test phones. Use the same OS, profile build mode, school and network for both revisions. Compare ten or more launches per app and OS from process start to the first usable authenticated screen. Record push readiness separately and exercise delayed APNs, denied permission, token changes, notification launches, year and profile changes, and logout during registration. Report the median and p95 for each device. A 20% median improvement requires device measurements.

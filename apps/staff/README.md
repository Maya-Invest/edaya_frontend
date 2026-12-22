# EDAYA Staff for Flutter Web

In debug and staging, choose **API settings** on the sign-in screen or the workspace error screen to switch servers. The browser remembers the Staff preset and reloads the page. Select the configured URL to reset. Production and `--dart-define=PIN_WEB_API=true` always use the compiled origin. For a local staging release, pass `--dart-define=PRODUCTION=false` and `--dart-define=API_URL=https://staging.api.edayaplus.com`.

Staff is the school workspace for Flutter Web. It uses Levit 0.2.0, the [Admin design pack](../admin/DESIGN.md) and the Rust API. The [migration tracker](tracker/README.md) maps 131 Svelte page directories to 143 route milestones, including both forms of 12 optional paths. Each milestone links to its prerequisites, source review, implementation and comparison. The [journeys](tracker/journeys.md) cover workflows across pages. See the [verification notes](tracker/verification.md) for test boundaries and the [pre-port assessment](../../docs/reference/staff-pre-port.md) for the initial findings.

## Workspace

- Sign in, register, accept invitations, link an account, set up a school and manage account security. The [Staff shell](../../docs/specs/staff-shell-spec.md) restores the session and applies school, year and role restrictions to navigation. The dashboard shows school figures, events and class risks for the selected period.
- Manage students, enrollment, guardians, staff, teachers, invitations and assignments. Open profiles from school and class directories.
- Configure the school, academic calendar, grade levels, classes, subjects, permissions, period grid, grading scales, templates and reference data. Import records and generate timetables.
- Review teaching assignments, schedules, lesson logs, daily and session attendance, incidents and corrections. Manage assessments, enter grades and prepare, publish and export reports.
- Manage fees, billing, payments, receipts, cash ledgers and financial checks.
- Read the personal inbox, handle school conversations, announcements and family feedback, configure delivery preferences and inspect the notification log.

Deployment is separate. The Flutter app has no automatic production rollout.

The [collection header inventory](collection-headers.md) links the shared component to its Staff screens and lists the focused checks for this UI change.

## Run the Staff app

[Replay the seeded Rust checks](tool/live/README.md) to verify persisted workflows in disposable schools. The [validation report](tracker/live.md) links the results to individual milestones.

Use the Flutter SDK selected for this workspace. From the mobile root run the source inventory and unit tests.

```sh
flutter pub get
python3 apps/staff/tool/review.py
bun apps/staff/tool/tracker.mjs --check
bun test apps/staff/tool/tracker.test.mjs
(cd apps/staff && flutter test --no-pub)
```

For inbox and history QA, run `python3 apps/staff/tool/inbox_fixture.py` with a sibling Rust checkout and its fixtures worker already built. It starts a separate local Rust server on port 14982 with historical records for the Cocody owner. The initial page has 25 inbox entries, the full inbox has 54, and the delivery log includes a separate conversation. The launcher prints its temporary OTP file path. Use the printed path only for local automated login. Restart the fixture to restore the original read states.

Run a disposable Rust demo Worker in another terminal from the same root. Leave it running for the browser checks.

```sh
cd ../edaya_backend_rust
cargo xtask serve --label flutter-staff-review --port 14986 --demo
```

For manual use, serve the app from the allowed loopback origin. Open `/login/demo` and choose Aminata Koné for the owner view. Test codes are for the local demo only.

```sh
cd apps/staff
flutter run -d chrome --web-hostname=127.0.0.1 --web-port=14177 \
  --dart-define=API_URL=http://127.0.0.1:14986 --dart-define=TEST_OTP_ACCESS=true
```

For the automated journey, use the local Playwright Chromium build. The harness serves the compiled files by request interception and blocks requests outside the app and fixture origins.

```sh
(cd apps/staff && npm ci --ignore-scripts && npx playwright install chromium)
(cd apps/staff && flutter build web --debug --no-pub --no-web-resources-cdn --no-wasm-dry-run \
  --dart-define=API_URL=http://127.0.0.1:14986 --dart-define=TEST_OTP_ACCESS=true)
bun apps/staff/tool/browser.mjs
```

To keep a manual preview running, launch the test Worker with port `14985` and a separate label. For the test build use `--output=build/journey` and `--dart-define=API_URL=http://127.0.0.1:14985`. Run `bun apps/staff/tool/browser.mjs --isolated` to use that build and Worker.

For account and onboarding journeys, build the same debug app with `--output=build/auth` against that disposable Worker. Set `EDAYA_TEST_OTP_FILE` to the absolute path of the fixture's private `otp.jsonl`. School creation uses the sibling frontend checkout's test invitation helper and a fresh synthetic address. The tests intentionally drop a successful provision response. The second variant edits the draft and verifies that the original school is recovered without a second write.

```sh
bun apps/staff/tool/auth_browser.mjs
bun apps/staff/tool/onboarding_browser.mjs
bun apps/staff/tool/onboarding_browser.mjs --edit-retry
```

The screenshots in `.ci-evidence/staff/` use synthetic data. Do not commit captures of real people.

## Verify a release build locally

Build into a separate directory to preserve the running demo. Local releases default to the Rust production API. [Web CI](../../docs/reference/ci-setup.md#web-workers) explicitly selects the canonical API for its environment. The browser check intercepts requests locally, supplies a signed-out session and verifies that the demo URL redirects to the ordinary login. Neither command deploys the app.

```sh
(cd apps/staff && flutter build web --release --no-pub --no-web-resources-cdn --no-wasm-dry-run --output=build/release)
bun apps/staff/tool/release_browser.mjs
```

## Levit 0.2.0

Read the [Staff architecture specification](spec.md) before adding features. [StaffSession](lib/services/staff_session.dart) owns admission. [StaffRouter](lib/router/staff_router.dart) owns browser navigation. [AppShellPage](lib/app_shell/app_shell_page.dart) scopes each admitted workspace. Each [feature](lib/features/) has a page and controller. The [directory](lib/common/directory/) and [profile](lib/common/profile/) components share controllers through the widget scope hierarchy.

For local DevTools and MCP, start the workspace [MCP launcher](../../tooling/levit-mcp.sh) from the editor and choose **Staff Web · Levit DevTools + MCP**. It uses the private ignored token file and [main_inspect.dart](lib/main_inspect.dart). Only debug builds on the fixture origins accept this entry point. Omit the token to inspect with DevTools alone. Keep these options out of release builds. The [workspace Levit guide](../../spec/levit/AGENTS.md) links the skill.

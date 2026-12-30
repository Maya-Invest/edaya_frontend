# EDaya Mobile

Flutter monorepo for the EDaya mobile apps, managed with [Melos](https://melos.invertase.dev/) and [pub workspaces](https://dart.dev/tools/pub/workspaces).

[EDaya Admin for Flutter Web](apps/admin/README.md) runs live Flutter integration tests against Rust alongside Guardian and Teacher. Browser smoke tests check the web build separately.

## Staff Web

[Staff](apps/staff/README.md) shares the [Admin design pack](apps/admin/DESIGN.md) through [edaya_web_design](packages/edaya_web_design/lib/edaya.dart). Follow the [Staff architecture specification](apps/staff/spec.md) for feature structure and Levit ownership. Use the [route tracker](apps/staff/tracker/README.md) for dependencies and milestone evidence, and the [pre-port review](docs/reference/staff-pre-port.md) for the initial findings. The existing Svelte app remains in service.

## Inspect Admin Web with Levit

The [Admin inspection guide](apps/admin/README.md#inspect-admin-lifetimes) covers the dedicated local Web entry point, the shared MCP launcher and the repeatable lifecycle audit. Only use synthetic fixture data.

## Inspect a mobile demo with Levit

The Guardian and Teacher debug entry points in `apps/*/lib/main_inspect.dart` attach
[DevTools](https://pub.dev/packages/levit_devtools/versions/0.5.0) and optional
[MCP](https://pub.dev/packages/levit_mcp/versions/0.5.0) telemetry.
They start or resume the device's ordinary offline demo. Use synthetic data
only, including photos and drafts. Leaving the demo stops inspection before
erasing the demo and enabling live sign-in. Restart the inspection launch to
reconnect. The normal entry points, background handlers, profile builds and
store builds do not attach either transport.

### DevTools

Run `flutter pub get` in the mobile root. Choose **Guardian demo · Levit
DevTools** or **Teacher demo · Levit DevTools** in VS Code. From a terminal,
run the following in either app directory.

```sh
flutter run --debug -t lib/main_inspect.dart
```

Open Flutter's DevTools link, enable **levit_devtools** under Extensions and
select State Explorer, Tasks or Timeline. No MCP client is needed.

### MCP

1. Start **edaya-levit** in VS Code using **MCP: List Servers**. Other stdio
   clients can run `sh` with the absolute path to `tooling/levit-mcp.sh` as
   its argument. The client needs Dart, OpenSSL and a POSIX shell on its path.
   Start only one client for both apps. To use a single Codex CLI session
   instead, run this from the mobile root.

   ```sh
   codex -c 'mcp_servers.edaya_levit.command="sh"' \
     -c "mcp_servers.edaya_levit.args=[\"$PWD/tooling/levit-mcp.sh\"]"
   ```

2. On Android, forward the device's loopback port to the host with
   `adb -s DEVICE_ID reverse tcp:19210 tcp:19210`. The iOS simulator shares
   host loopback. On physical iOS use DevTools only.
3. Choose the app's **Levit DevTools + MCP** launch or run the following
   in its app directory.

   ```sh
   flutter run --debug -t lib/main_inspect.dart \
     --dart-define-from-file=../../.dart_tool/edaya-levit.json
   ```

4. Call `list_sessions`. Use the connected `edaya-guardian-demo` or
   `edaya-teacher-demo` session ID with `inspect_scope_tree`,
   `inspect_task_tree`, `query_timeline` or `diagnose_runtime`.

The relay listens only on `127.0.0.1:19210`. The launcher generates a random
token in a private, gitignored file on first start. The token is embedded in
the MCP debug build. Keep the file and build private. If the file is missing,
start the server first. Stop the client to discard its retained session
history. To rotate credentials, stop the apps and client, remove
`.dart_tool/edaya-levit.json`, then restart the client and rebuild the apps.
Remove Android forwarding with `adb -s DEVICE_ID reverse --remove tcp:19210`.

## Releases

Review the [mobile update and older-installation procedure](docs/reference/mobile-upgrades.md) before enabling a Guardian or Teacher minimum build.

[Web CI](docs/reference/ci-setup.md#web-workers) publishes separate Cloudflare Workers for Admin, Staff, Guardian, Teacher and Entry. Android and iOS releases build `apps/guardian` and `apps/teacher`. Pushes validate only. Approved manual releases on `staging` target Play internal testing and TestFlight. On `main` they target Play production review and Apple App Review. See [CI setup](docs/reference/ci-setup.md), [Google Play](docs/reference/google-play-releases.md), and [Apple release credentials](docs/reference/apple-releases.md).

## Layout

```text
edaya_frontend/
├── apps/
│   ├── guardian/              parent/guardian release app
│   ├── guardian_next/         new Guardian design, not released
│   ├── teacher/               teacher release app
│   └── teacher_next/          new Teacher design, not released
├── packages/
│   ├── edaya_api_client/      domain-shaped Core API client
│   ├── edaya_auth/            Better Auth HTTP client
│   └── edaya_shared/          shared config, UI, auth scaffolding, and utilities
├── tooling/
│   └── integration_tests/     live API integration tests (teacher portal, shared harness)
├── tooling/repo/              Dart generation, integration, design-review and release tooling
└── pubspec.yaml               workspace root (Melos config lives here)
```

### Apps

| App | Package | Audience | Notes |
|-----|---------|----------|-------|
| Guardian | `edaya_guardian_v2` | Parents and guardians | `ca.mayainvest.edaya.guardian` — Accueil-first IA + live API; [design-language-spec](docs/specs/design-language-spec.md) |
| Teacher | `edaya_teacher_v2` | Teachers and staff | `ca.mayainvest.edaya.teacher` — Accueil-first IA + live OTP; [teacher-shell-spec](docs/specs/teacher-shell-spec.md) |

Both apps share auth, bootstrap, theme, and most UI primitives via `edaya_shared`. Each app keeps a thin layer for routes, domain features, and app-specific preferences.

## UI foundations

EDAYA UI 1.0.0 uses the [mobile design-language specification](docs/specs/design-language-spec.md), [local design tokens](packages/edaya_shared/design-system/tokens.json), bundled fonts and supplied logos. Each app keeps its own review gallery. Historical proposals are unapproved feature records. `melos run verify` includes brand drift and asset checks.

## Prerequisites

- Flutter stable (Dart SDK ^3.11)
- Melos (`dart pub global activate melos`)

## Setup

From this directory:

```bash
dart pub get
melos bootstrap
```

## Shared packages

### `edaya_shared`

Cross-app Flutter code used by guardian and teacher:

- **Config** — `ApiBaseUrlConfig` resolves the build's `API_URL`. `DeveloperSettingsConfig.production` controls whether `DevApiUrlSettings` can override it.
- **UI** — `PersonAvatar`, `DataState`, `RouteErrorPage`, `AccountSheetBody`, `ModalBottomSheetPage`, `AppTheme`
- **App scaffolding** — `EdayaAppRoot`, `EdayaRootScope`, `EdayaRouterRefresh`, `registerEdayaDependencies`, `createEdayaSchoolClient`
- **Auth** — `AuthSessionStorage`, `AppSessionController`, `AppBootstrapController`, `LoginPage` / `LoginController`
- **Utils** — date/time formatting, shared entity query helpers (`entitiesByIds`, scope builders, etc.)

Import from a single entry point:

```dart
import 'package:edaya_shared/edaya_shared.dart';
```

App-specific code (routes, feature controllers, extra `SessionStorage` keys, push implementations) stays under each app’s `lib/`.

### `edaya_api_client`

The mobile repository owns the Dart client and generator.

- `Transport` abstraction for HTTP
- `createSchoolClient()` with generated entity/command/query bindings
- `HttpTransport` for origin-pinned Bearer requests against the API
- Typed `EffectiveGrantsResponse` for `/core/authorization/effective-grants`

Bindings are generated from `contracts/openapi.json` in one immutable Rust checkout, including school and authentication routes. Preparation is required before analysis or builds on a clean checkout:

```sh
flutter pub get
dart run edaya_repo:repo generate client staging
flutter pub get --enforce-lockfile
dart run edaya_repo:repo ci verify
```

Use `--ref <branch-or-commit>` for explicit local validation or `--backend-root <clean-checkout>` for an existing detached backend. Generated Dart files and `.generated/client-bindings.json` are ignored build inputs. Do not commit snapshots. See [CI setup](docs/reference/ci-setup.md) for branch selection, independent releases and signing.

### `edaya_auth`

Better Auth client for mobile sign-in flows:

- email OTP send + native sign-in (`/edaya/native/sign-in/email-otp`)
- sign-out
- in-memory cookie jar for identity cookies
- origin-keyed API access tokens (`getAccessToken(resource:)` / `invalidateAccessToken`)

Auth routes live under `/auth/*` and are separate from the Core API client. `POST /auth/edaya/access-token` sends `{ "resource": "<API origin>" }`. Each API origin has its own cached JWT; identity lifecycle calls use the renewal session, never an API access token.

## Wiring auth + API in an app

At runtime, apps resolve the API base URL through `ApiBaseUrlConfig`, register shared clients with Levit, and build a school client from the authenticated session:

```dart
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_shared/edaya_shared.dart';

// Called in main() before runApp:
await ApiBaseUrlConfig.load();

// Registered once in the app DI module:
registerEdayaDependencies(scope, cookieJar: cookieJar);

final authClient = scope.find<AuthClient>();
await authClient.sendEmailOtp(email: 'parent@school.edu');
await authClient.signInWithEmailOtp(email: 'parent@school.edu', otp: code);

final schoolClient = createEdayaSchoolClient(
  authClient,
  getAcademicYearId: () => selectedYearId,
);
final grants = await schoolClient.effectiveGrants();
final students = await schoolClient.students.list({'schoolId': grants.schoolId});
```

Guardian and teacher wrap this in `AppSessionController` and `AppBootstrapController` from `edaya_shared`, with small app-specific hooks (grant validation, context initialization, push notifications).

The guardian inbox queries the selected guardian profile and school together with the login subject. Profile switches and sign-out clear previous results and discard pending responses for the old identity. A push-message open fetches the current authorized delivery; push payload content is not a substitute for that record.

## Local development

See the [mobile run and build variable reference](docs/reference/mobile-run-build-variables.md) for the Guardian and Teacher build matrix, Dart defines, release inputs and local test settings.

### API URL

Both apps default to `https://staging.api.edayaplus.com`, except Teacher in debug mode on an iOS simulator, which defaults to `http://localhost:9999`. Use the following endpoints for local development and staging.

| Target | API URL |
|--------|---------|
| Android emulator | `http://10.0.2.2:9999` |
| iOS simulator / desktop | `http://localhost:9999` |
| Staging | `https://staging.api.edayaplus.com` |

Set the API URL at build time:

```bash
flutter run --dart-define=API_URL=http://localhost:9999
flutter run --dart-define=API_URL=http://10.0.2.2:9999
flutter run --dart-define=API_URL=https://staging.api.edayaplus.com
```

Run these Flutter commands from `apps/guardian` or `apps/teacher`. Use an explicit staging URL when targeting staging.

| Build | `PRODUCTION` | API switcher on login |
|---|---|---|
| Local debug | Defaults to `false` | Visible |
| Staging TestFlight and Google Play internal testing | `false` | Visible |
| Public App Store and Google Play | `true` | Hidden |
| Manual profile or release | Defaults to `true` | Hidden by default |

To run a local release build with the picker, use `flutter run --release --dart-define=PRODUCTION=false` from either app directory. On the login screen, open **Developer settings**, choose a preset or enter a URL, and tap **Save**. The app remembers the selection and starts a fresh sign-in against that API immediately. **Reset default** restores the build's URL. Production builds ignore saved overrides. The account-screen picker is available only in non-production debug builds.

Guardian and Teacher ignore historical invitation routing hints, including on WhatsApp links. Opening a link never switches the API. The first launch after the issuer change requires a fresh sign-in and discards old school selections. Production always uses `https://api.edayaplus.com`.

### Dev credentials

Run `cargo xtask seed local` in `../edaya_backend` for disposable schools and local OTP capture. Both apps provide **Enter test code** to fill the input on tap. Tap Verify separately. Teacher enables discovery in debug by default, and Guardian opts in with `TEST_OTP_ACCESS=true`. CI uses the separate internal testing composition and a private captured mailbox; normal staging/production builds omit testing access.

| App | Email define | Default |
|-----|--------------|---------|
| Guardian | `DEV_GUARDIAN_EMAIL` | `m.kone@mail.ci` |
| Teacher | `DEV_TEACHER_EMAIL` | `a.toure@ecole-ci.edaya.dev` |

### Run an app

```bash
(cd apps/guardian && flutter run --dart-define=API_URL=http://10.0.2.2:9999)
(cd apps/teacher && flutter run --dart-define=API_URL=http://10.0.2.2:9999)
```

## Common commands

Melos exposes workspace maintenance tasks:

| Command | Description |
|---------|-------------|
| `melos run analyze` | Static analysis across all packages |
| `melos run test` | Unit/widget tests, excluding integration, staging and design-review suites |
| `melos run format` | Format Dart code |
| `melos run fix` | Apply Dart fixes in package source and tests |
| `melos run generated:update` | Acquire backend staging and generate the ignored client |
| `melos run generated:check` | Check generated bindings and mobile contracts |
| `melos run brand:generate` | Regenerate Dart tokens from the local brand snapshot |
| `melos run verify` | Prepared client, brand integrity, analysis, unit/widget and tooling tests |

Run specialized workflows directly from the repository root:

| Command | Description |
|---------|-------------|
| `dart run edaya_repo:repo test integration` | Run the three demo suites against an existing server |
| `dart run edaya_repo:repo test integration api` | Run and validate only API integration tests |
| `dart run edaya_repo:repo ci validate-integration` | Validate existing integration results, including freshness and completeness |
| `dart run edaya_repo:repo maintenance smoke` | Staging smoke with provisioned private sessions; see [integration guidance](docs/reference/integration-testing.md) |
| `dart run edaya_repo:repo maintenance design-review guardian` | Generate guardian screenshots using mock fixtures; use `teacher` for the teacher app |
| `dart run edaya_repo:repo check` | Check tokens, assets, contrast and visual literals |
| `dart run edaya_repo:repo maintenance keystore` | Create Play Store upload signing configuration |
| `dart run edaya_repo:repo build production` | Build release AABs for both apps; both applications are always required |

Use `flutter clean` from an app directory when needed. `melos list` lists workspace packages.

Run package tests only:

```bash
melos exec --scope=edaya_api_client -- flutter test
melos exec --scope=edaya_auth -- flutter test
```

### Local Rust Worker

Prepare the generated mobile client and install the Worker tools in a sibling `edaya_backend` checkout. Set `EDAYA_RUST_ROOT` to use a different checkout. The schema fingerprint must match the prepared client.

Before running Guardian, [install Chromium from the Rust checkout](docs/reference/integration-testing.md) so the Worker can render school certificates.

- `dart run edaya_repo:repo test rust` runs API, Guardian, Teacher and Admin against separate Rust Workers. Append `api`, `guardian_v2`, `teacher_v2` or `admin` to run one suite.
- `dart run edaya_repo:repo test rust-benchmark` measures Teacher and Guardian requests through the Dart client. Set `MOBILE_SAMPLES` to change the default of 40 rounds. Results go to `.ci-evidence/rust-mobile.json`.

Both commands build the fixture Worker by default. Set `EDAYA_RUST_REUSE_BUILD=1` to reuse a matching `cargo xtask build fixtures` output.

### Live API integration tests

Shared integration tests live in `tooling/integration_tests`. They use `edaya_auth` + `edaya_api_client` against a running API (local seed or staging).

**PR CI** starts independent workflows for affected apps. Each run pins its own Rust commit and prepares its client and any required fixture. Shared checks run separately. Use the Admin, Guardian or Teacher workflow to validate one app manually. See [CI setup](docs/reference/ci-setup.md) for the required read-only checkout permissions and release destinations.

Run `cargo xtask seed local` in `../edaya_backend` for disposable schools and local OTP capture. Both apps provide **Enter test code** to fill the input on tap. Tap Verify separately. Teacher enables discovery in debug by default, and Guardian opts in with `TEST_OTP_ACCESS=true`. CI uses the separate internal testing composition and a private captured mailbox; normal staging/production builds omit testing access.

```bash
# Isolated Rust fixtures for API, Guardian, Teacher and Admin
dart run edaya_repo:repo test rust

# Or run only the API suite
dart run edaya_repo:repo test rust api
```

Environment variables:

| Variable | Fallback | Default |
|----------|----------|---------|
| `EDAYA_API_URL` | `BASE_URL` | `http://localhost:9999` |
| `EDAYA_TEACHER_EMAIL` | `TEACHER_EMAIL` | `a.toure@ecole-ci.edaya.dev` |
| `EDAYA_ACADEMIC_YEAR_ID` | `ACADEMIC_YEAR_ID` | `2025-ci` |
| `EDAYA_CLASS_GROUP_ID` | `CLASS_GROUP_ID` | `ci-6a` |

Set `EDAYA_INTEGRATION_TESTS=1` (done automatically by `dart run edaya_repo:repo test integration`). Unit test runs skip tagged integration tests.

Integration tests run against two demo-ci teacher profiles automatically:

| Profile | Email | Primary class |
|---------|-------|---------------|
| Subject teacher (ci-t1) | `a.toure@ecole-ci.edaya.dev` | `ci-6a` |
| Homeroom teacher (ci-t2) | `k.diomande@ecole-ci.edaya.dev` | `ci-6b` |

Covered API chains mirror the teacher app: bootstrap/context, calendar/timetable enrichment, evaluations, session detail (enrollments, students, attendance, logbook reads), and `recordAttendance` write-back. `EDAYA_TEACHER_EMAIL` only overrides the subject-teacher defaults when running a single profile manually.

Guardian v2 is available in `apps/guardian`, with a child picker, two Home menu groups and unified period results. See [its workspace specification](docs/specs/guardian-v2-workspace-spec.md). A [new design](apps/guardian_next/README.md) stands beside it and is not released.

Teacher also has a [new design](apps/teacher_next/README.md) beside `apps/teacher`. It is not released.

## Optional workspace queries

Teacher supports independent Dart defines `EDAYA_TEACHER_CATALOG_QUERY`, `EDAYA_TEACHER_ROSTER_QUERY` and `EDAYA_TEACHER_EVALUATIONS_QUERY` for assignment labels, class rosters and period evaluations. Guardian supports `EDAYA_GUARDIAN_HOME_QUERY` and `EDAYA_GUARDIAN_CURRICULUM_QUERY` for Home and subject progress or logbooks. Each defaults to false. Enable a query with `--dart-define=NAME=true` after deploying the matching API. Disable it and rebuild to restore the earlier reads. Demo sessions always use the local client. Run isolated integration with `EDAYA_TEST_WORKSPACE_QUERIES=1` to test all five together.

## Offline mobile demo

Choose **Try demo** or **Essayer la démo** at sign-in. Guardian opens as Moussa Koné and Teacher opens as Aminata Traoré. Both apps use the school day of 10 November 2026. Each installation has its own copy of the fictional school. Edits persist on the device and messages stay in the app where they were composed. Use **Exit demo** in Account to clear that copy. A PDF exported through the device file picker belongs to the user.

The shared fixture and PDF assets live in `packages/edaya_shared/assets/demo`. The demo uses the production screens and school client with a local SQLite transport. Run `flutter test test/offline_demo_test.dart` in `packages/edaya_shared` for persistence and workflow coverage. Run `flutter test integration_test/offline_demo_test.dart -d <device-id>` from either app on a disposable Android or iOS device for the sign-in, restart and exit journey.

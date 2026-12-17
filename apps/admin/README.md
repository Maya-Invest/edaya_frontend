# EDaya Admin for Flutter Web

Admin ships as Flutter Web and uses the workspace Dart client. Live integration tests need only this workspace and the Rust backend.

## EDAYA Design Pack

Start with the [pack index](design/README.md), [visual contract](DESIGN.md), [page recipes](design/patterns.md) and [Flutter API](lib/design/edaya.dart). The [Staff migration contract](../../docs/reference/staff-flutter-migration.md) covers a future consumer.

## Navigation and layout review

Use **Find a page** or **Cmd/Ctrl K** to search destinations available to your operator account. Enter opens the first match. On the overview, select an attention row to open the filtered list, or expand **Daily figures** for keyboard access to delivery history.

From `apps/admin`, run `flutter test --no-pub --dart-define=ADMIN_CAPTURES=build/admin-preview test/admin_layout_test.dart` to render synthetic examples of sign-in, overview, schools, operations, operators, settings and account at seven widths. The same fixture suite renders the shared Syncfusion calendar in month and week modes. The same tests exercise enlarged text and restricted navigation. These local widget captures complement the release browser checks below.

## Prepare the client

Use the Flutter SDK from this workspace (tested locally with Flutter 3.44.9), Bun, Node 22 and the sibling Rust checkout. Run these commands from the Flutter workspace root.

```sh
flutter pub get
dart run edaya_repo:repo generate client staging --backend-root ../edaya_backend_rust
dart run edaya_repo:repo check
```

Client preparation reads `contracts/openapi.json` from the Rust checkout. Only matching OpenAPI fingerprints may run against a Rust fixture. Generated files live in ignored directories.

## Local Syncfusion packages

Admin imports Core, Charts, DataGrid, Date Range Picker and Localizations by relative path from `external_packages/Syncfusion/35.2.12/Flutter/Packages`. Keep the checkout intact when building. Core provides the grid theme.

The local widgets import `package:material_ui/material_ui.dart`. The standalone dependency requires a newer SDK than the workspace's Flutter 3.44 release line. The Admin Pub override points that single entry point at `compat/material_ui`, which exports the SDK's Material library. This keeps one Material theme and localization system. Pub applies the override across the workspace. Only the Admin dependency graph currently consumes it. Recheck consumers before adding any standalone Material dependency. Remove the override and bridge when migrating the workspace to standalone Material.

Run `flutter test --no-pub test/syncfusion_test.dart test/web_fonts_test.dart` in this directory for focused coverage. Keep the vendor icon fonts intact when packaging local web fonts.

- **Overview** lets operators toggle series, inspect daily counts and follow points or daily links to delivery history. The final day preserves the snapshot cutoff. A summary-only day leaves gaps for unavailable outcomes.
- **Lists** support resizing, hiding and restoring optional columns, and sorting by header. Sorting applies to the loaded page. The server still controls pagination, filters and eligible actions. Operators have a complete local list. Compact widths and large type use stacked records.
- **Date filters** accept calendar ranges, UTC shortcuts and keyboard entry including one-sided bounds. Choosing dates changes the draft. Select Filter to apply it.

## Run locally

Prepare the Worker tools as described in the Rust README. Run `cargo xtask seed local` in `edaya_backend_rust`. With the Rust demo running on localhost port 9999, launch the Admin from the Flutter workspace.

```sh
cd apps/admin
flutter run -d chrome --web-hostname localhost --web-port 5174 --dart-define=TEST_OTP_ACCESS=true
```

The local demo bootstrap address is `fixture-admin@edaya.test`. Verify the email, complete registration if offered and continue. The test-code button fills the field only in an opted-in debug build with a compatible local backend. The dedicated browser suite has a separate empty Admin fixture.

CI sets `API_URL` to the canonical API for the target environment. Staging enables **API settings** on sign-in and in the account menu. Production or `--dart-define=PIN_WEB_API=true` hides the picker and ignores saved choices.

Local debug defaults to `http://localhost:9999`. Release defaults to `https://api-rs.edayaplus.com`. A release with `--dart-define=PRODUCTION=false` uses `https://staging.api-rs.edayaplus.com` and enables the preset picker. `--dart-define=API_URL=...` overrides the compiled API. Always use a separate trusted Admin origin, distinct from Staff and the API. Static hosting needs a fallback to index.html for application URLs.

## Verify

Run `dart run edaya_repo:repo test rust admin` for all 24 live scenarios. The runner starts the Rust platform fixture on 127.0.0.1:14987, exercises production Flutter widgets, sessions and API calls, then verifies the scenario registry. It saves sanitized results in `.ci-evidence/integration/admin.json`. The full `test rust` command also runs API, Guardian and Teacher. The commands below include the separate browser release check.

The complete workspace check also runs Apple tooling tests. Put Ruby 3.3 on the path and install the locked gems with `(cd tooling/apple && bundle install)` once. For a focused check, run `(cd apps/admin && flutter test --no-pub --exclude-tags integration)`.

Set `EDAYA_RUST_ROOT` for non-default checkout paths. From the Flutter workspace root, run the following on a stable source tree.

```sh
dart run melos run verify
dart run edaya_repo:repo test rust admin
cd tooling/web
npm ci --ignore-scripts
node_modules/.bin/playwright install chromium
cd ../../apps/admin
dart tool/build_web.dart --dart-define=API_URL=https://api.edayaplus.com --dart-define=PIN_WEB_API=true
TARGET=production bun ../../tooling/web/release-check.ts
```

For staging use `--dart-define=API_URL=https://staging.api.edayaplus.com`, replace `--dart-define=PIN_WEB_API=true` with `--dart-define=PRODUCTION=false` and run the check with `TARGET=staging`. To keep builds separate, use `--output=build/staging` and set `ADMIN_BUILD="$PWD/build/staging"` for the check. See [CI setup](../../docs/reference/ci-setup.md#web-workers) for Worker configuration.

The release check opens the same build twice in Chromium. It verifies Skwasm selection, then forces CanvasKit through Flutter's loader in the test. Playwright intercepts all traffic and supplies synthetic accounts. Both runs verify the API origin, deep-link return URL, local fonts, API preference handling and disabled test codes and stable retry IDs after a failed job request.

## Web release fonts

Use `dart tool/build_web.dart` from `apps/admin` for releases. CI uses this command too. It builds with `--wasm`, bundles both renderers locally and packages full WOFF2 versions of Inter 400/500/600/700 and Poppins 600. The script updates Flutter's font and asset manifests, retains both OFL notices and leaves Material Icons alone. Flutter's default Roboto family points to the same local Inter Regular file. Text outside the bundled fonts' coverage may still trigger an engine fallback. Debug runs and native apps keep the shared TTFs.

The committed WOFF2 files live under `assets/fonts`. The build checks the source and encoded file hashes. When the shared fonts change, refresh these files from `apps/admin` using an isolated Python environment and commit the refreshed checksums with the fonts.

```sh
python3 -m venv /tmp/edaya-fonts
/tmp/edaya-fonts/bin/pip install fonttools==4.69.1 brotli==1.2.1
/tmp/edaya-fonts/bin/python tool/encode_fonts.py
```

## Optional browser review

For the browser-only checks and screenshot gallery, start a fresh Admin Worker from the Rust checkout with `cargo xtask serve --label admin --port 14987`. Install the local browser dependencies as above. From `apps/admin` run

```sh
dart tool/build_web.dart --output=build/browser --dart-define=PRODUCTION=false --dart-define=API_URL=http://127.0.0.1:14987
bun tool/browser.ts
```

The script serves the local build on port 14176. It checks reloads, storage, concurrent edits, key handling and 240 visual captures. Stop the Worker after the review.

Open [the offline visual review](tool/review.html) after a passing browser run. The page uses only the local captures from that run. Check `.ci-evidence/admin/results.json` for the completion flag, browser version and scenario outcomes. A failed run can leave older images in the same ignored directory.

## Architecture

GoRouter owns the login page and a persistent authenticated shell. Admission changes refresh the router. The shell mounts a workspace only for an admitted operator, and routes check permissions before constructing controllers. `AdminLocation` parses the existing URLs. Changing the applied query replaces the feature scope. Opening a detail or settings modal borrows the current list and keeps the same page owner.

Levit owns the session, preferences, router, workspace and route controllers. Each editor and lookup owns a child scope. Controllers use latest-only reads, private reactive results and joined submissions. Validate the admission generation after I/O. Keep drafts and retry identifiers local to one operation, preserve the identifier across uncertain retries and merge only the active settings section into its revisioned snapshot. Keep Flutter focus, DOM listeners and overlay dismissal in the view.

## Inspect Admin lifetimes

Run the local audit from the mobile root after preparing Flutter, the generated client and Admin Playwright dependencies described above.

```sh
bun test apps/admin/tool/levit-inventory.test.ts
sh apps/admin/tool/levit-check.sh
```

The audit compares controller ownership and listener counts across ten visits to each page. It fails if tasks, controllers or reactive variables remain after unmount. It compiles a private debug target, runs a separate MCP relay on loopback port 19211, and intercepts API calls in Chromium with synthetic responses. It does not require a running backend or an editor MCP connection. Its temporary credential and build are deleted on exit. Review the sanitized summary in `.ci-evidence/admin/levit/results.json`. CI runs the deterministic lifecycle tests alongside regular Admin tests.

For interactive inspection, start a disposable local Rust Admin fixture on `http://127.0.0.1:14987` with synthetic accounts. The Flutter app must use `http://127.0.0.1:14176`. Keep the regular Rust Admin suite stopped while using those ports.

1. Use one stdio client per relay. The EDaya workspace's project-local Codex server is `edaya_levit`. In a fresh checkout, configure a trusted project's `.codex/config.toml` with command `sh` and the absolute path to `tooling/levit-mcp.sh` as its only argument. VS Code can start the existing `edaya-levit` server instead.
2. Start **Admin Web · Levit DevTools + MCP** from VS Code or run the following in `apps/admin` after the relay creates its private token file.

```sh
flutter run -d chrome --debug -t lib/main_inspect.dart \
  --web-hostname=127.0.0.1 --web-port=14176 \
  --dart-define=ADMIN_INSPECT=true --dart-define=API_URL=http://127.0.0.1:14987 \
  --dart-define-from-file=../../.dart_tool/edaya-levit.json
```

3. Select the connected `edaya-admin-web` session from `list_sessions`. Inspect live owners with `inspect_scope_tree` and `inspect_reactive_graph`. Use `inspect_dependencies` to trace unexpected listeners. Check `diagnose_runtime`, `inspect_task_tree` and `query_timeline` with category `custom` to distinguish completed executions from pending work.
4. Compare equivalent settled screens. Expect no owner from a prior admission, no unowned reactives, no listener growth, and no active work after leaving a feature. Incomplete telemetry cannot establish cleanup. Close the inspected tab and stop the relay when finished. Keep the debug bundle and token private. Normal builds never import the inspection entry point.

See the [local readiness report](READINESS.md) for coverage and evidence locations.

The UI uses the shared EDAYA theme, fonts and logo with a light sidebar in light mode, a compact icon rail below 944 pixels and a drawer below 720 pixels or when the rail would be shorter than 800 pixels. Use the ellipsis on a record to open its additional actions. Each list switches to labelled, stacked records when its columns no longer fit. Admin uses the existing browser keys for locale, palette, color mode and nonproduction API selection. Spark-managed credentials and unavailable Spark policies remain read-only.

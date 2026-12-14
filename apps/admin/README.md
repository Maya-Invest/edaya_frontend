# EDaya Admin for Flutter Web

This workspace application runs alongside the SvelteKit Admin. It has no native release targets. The existing Admin deployment and the Staff app remain independent.

## Prepare the client

Use the Flutter SDK from this workspace (tested locally with Flutter 3.44.9), Bun, Node 22 and the sibling Rust checkout. Run these commands from the Flutter workspace root.

```sh
flutter pub get
dart run edaya_repo:repo generate client staging --backend-root ../edaya_backend_rust
dart run edaya_repo:repo check
```

Client preparation reads `contracts/openapi.json` from the Rust checkout. Only matching OpenAPI fingerprints may run against a Rust fixture. Generated files live in ignored directories.

## Run locally

Prepare the Worker tools as described in the Rust README. Run `cargo xtask seed local` in `edaya_backend_rust`. With the Rust demo running on localhost port 9999, launch the Admin from the Flutter workspace.

```sh
cd apps/admin
flutter run -d chrome --web-hostname localhost --web-port 5174 --dart-define=TEST_OTP_ACCESS=true
```

The local demo bootstrap address is `fixture-admin@edaya.test`. Verify the email, complete registration if offered and continue. The test-code button fills the field only in an opted-in debug build with a compatible local backend. The dedicated browser suite has a separate empty Admin fixture.

Local debug defaults to `http://localhost:9999`. Release defaults to `https://api-rs.edayaplus.com`. A release with `--dart-define=PRODUCTION=false` uses `https://staging.api-rs.edayaplus.com` and enables the preset picker. `--dart-define=API_URL=...` overrides the compiled API. Always use a separate trusted Admin origin, distinct from Staff and the API. Static hosting needs a fallback to index.html for application URLs.

## Verify

Prepare the sibling Staff checkout using the frontend README and the same Rust checkout as mobile. Include `bun repo generate setup` so Bun can resolve the SvelteKit aliases in the wizard helpers. Install Chromium with `apps/webapp/node_modules/.bin/playwright install chromium` from the frontend root. The runner uses the same Playwright version, scenario manifest, onboarding wizard helpers and authenticator helper as Staff.

The complete workspace check also runs Apple tooling tests. Put Ruby 3.3 on the path and install the locked gems with `(cd tooling/apple && bundle install)` once. For a focused check, run `(cd apps/admin && flutter test --no-pub)`.

Set `EDAYA_FRONTEND_ROOT` or `EDAYA_RUST_ROOT` for non-default checkout paths. From the Flutter workspace root, run the following on a stable source tree.

```sh
dart run melos run verify
dart run edaya_repo:repo test rust
dart run edaya_repo:repo test rust admin
cd apps/admin
npm ci --ignore-scripts
node_modules/.bin/playwright install chromium
dart tool/build_web.dart
bun tool/release-check.ts
```

For staging, add `--dart-define=PRODUCTION=false` to the build and run `TARGET=staging bun tool/release-check.ts`. To keep builds separate, use `--output=build/staging` and set `ADMIN_BUILD="$PWD/build/staging"` for the check. See [CI setup](../../docs/reference/ci-setup.md#admin-web) for Worker configuration.

The release check opens the same build twice in Chromium. It verifies Skwasm selection, then forces CanvasKit through Flutter's loader in the test. Playwright intercepts all traffic and supplies synthetic accounts. Both runs verify the API origin, deep-link return URL, local fonts, disabled development controls and stable retry IDs after a failed job request.

## Web release fonts

Use `dart tool/build_web.dart` from `apps/admin` for releases. CI and the isolated Rust suite use this command too. It builds with `--wasm`, bundles both renderers locally and packages full WOFF2 versions of Inter 400/500/600/700 and Poppins 600. The script updates Flutter's font and asset manifests, retains both OFL notices and leaves Material Icons alone. Flutter's default Roboto family points to the same local Inter Regular file. Text outside the bundled fonts' coverage may still trigger an engine fallback. Debug runs and native apps keep the shared TTFs.

The committed WOFF2 files live under `assets/fonts`. The build checks the source and encoded file hashes. When the shared fonts change, refresh these files from `apps/admin` using an isolated Python environment and commit the refreshed checksums with the fonts.

```sh
python3 -m venv /tmp/edaya-fonts
/tmp/edaya-fonts/bin/pip install fonttools==4.69.1 brotli==1.2.1
/tmp/edaya-fonts/bin/python tool/encode_fonts.py
```

## Isolated browser suite

The Admin suite uses a disposable Rust Worker on 14987, a locally compiled web app on 14176 and Staff on 14177. The browser suite controls real synthetic sessions, including MFA, creation invitations, ownership transfers and temporary access. It checks the delivered Rust link before following it. No external email provider or live API credentials are needed. Leave the three ports free. If 14176 is occupied, set `EDAYA_ADMIN_TEST_PORT=14174` for the Rust browser suite. The production build is a separate final step because the browser suite compiles a release configured for the local Worker.

Open [the offline visual review](tool/review.html) after a passing browser run. The page uses only the local captures from that run. Check `.ci-evidence/admin/results.json` for the completion flag, browser version, Rust commit, contract hash and scenario outcomes. A failed run can leave older images in the same ignored directory.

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

The UI uses the shared EDAYA theme, fonts and logo with a 1024-pixel navigation breakpoint. Each list switches to labelled, stacked records when its columns no longer fit. Admin uses the existing browser keys for locale, palette, color mode and nonproduction API selection. Spark-managed credentials and unavailable Spark policies remain read-only.

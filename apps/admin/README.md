# EDaya Admin for Flutter Web

This workspace application runs alongside the SvelteKit Admin. It has no native release targets. The existing Admin deployment and the Staff app remain independent.

## Prepare the client

Use the Flutter SDK from this workspace (tested locally with Flutter 3.44.9), Bun, Node 22 and the sibling Rust checkout. Run these commands from the Flutter workspace root.

```sh
flutter pub get
dart run edaya_repo:repo generate client staging --backend-root ../edaya_backend_rust
dart run edaya_repo:repo check
```

Client preparation also accepts the original backend checkout. Only matching OpenAPI fingerprints may run against a Rust fixture. Generated files live in ignored directories.

## Run locally

Prepare the Worker tools as described in the Rust README. Run `cargo xtask seed local` in `edaya_backend_rust`. With the Rust demo running on localhost port 9999, launch the Admin from the Flutter workspace.

```sh
cd apps/admin
flutter run -d chrome --web-hostname localhost --web-port 5174 --dart-define=TEST_OTP_ACCESS=true
```

The local demo bootstrap address is `fixture-admin@edaya.test`. Verify the email, complete registration if offered and continue. The test-code button fills the field only in an opted-in debug build with a compatible local backend. The dedicated browser suite has a separate empty Admin fixture.

Local debug defaults to `http://localhost:9999`. Release defaults to `https://api-rs.edayaplus.com`. A release with `--dart-define=PRODUCTION=false` uses `https://staging.api-rs.edayaplus.com` and enables the preset picker. `--dart-define=API_URL=...` overrides the compiled API. Always use a separate trusted Admin origin, distinct from Staff and the API. Static hosting needs a fallback to index.html for application URLs.

## Verify

Prepare the sibling Staff checkout using the frontend README. It needs its generated client and workspace dependencies. Install Chromium with `apps/webapp/node_modules/.bin/playwright install chromium` from the frontend root. The runner uses the same Playwright version, scenario manifest, onboarding wizard helpers and authenticator helper as Staff.

The complete workspace check also runs Apple tooling tests. Put Ruby 3.3 on the path and install the locked gems with `(cd tooling/apple && bundle install)` once. For a focused check, run `(cd apps/admin && flutter test --no-pub)`.

Set `EDAYA_FRONTEND_ROOT` or `EDAYA_RUST_ROOT` for non-default checkout paths. From the Flutter workspace root, run the following on a stable source tree.

```sh
dart run melos run verify
dart run edaya_repo:repo test rust
dart run edaya_repo:repo test rust admin
cd apps/admin
npm ci --ignore-scripts
node_modules/.bin/playwright install chromium
flutter build web --release --no-web-resources-cdn --no-wasm-dry-run --pwa-strategy=none
bun tool/release-check.ts
```

For staging, add `--dart-define=PRODUCTION=false` to the build and run `TARGET=staging bun tool/release-check.ts`. See [CI setup](../../docs/reference/ci-setup.md#admin-web) for Worker configuration.

The last command opens the release with Playwright interception and synthetic account responses. It verifies the production API origin, deep-link return URL, bundled fonts and disabled development controls offline. It also checks that retrying a failed background job keeps the original request ID.

The Admin suite uses a disposable Rust Worker on 14987, a locally compiled web app on 14176 and Staff on 14177. The browser suite controls real synthetic sessions, including MFA, creation invitations, ownership transfers and temporary access. It checks the delivered Rust link before following it. No external email provider or live API credentials are needed. Leave the three ports free. The production build is a separate final step because the browser suite compiles a release configured for the local Worker.

Open [the offline visual review](tool/review.html) after a passing browser run. The page uses only the local captures from that run. Check `.ci-evidence/admin/results.json` for the completion flag, browser version, Rust commit, contract hash and scenario outcomes. A failed run can leave older images in the same ignored directory.

## Architecture

The Levit scope owns the account client, operator admission and preferences. The router restores browser paths, applies permission checks, and separates operator access from ordinary sign-in. The platform client uses generated methods and dedicated service interfaces. Session changes discard the authorized workspace. Editors keep drafts and retry identities local to one operation. Settings editors merge only fields in the current section into a revisioned snapshot.

See the [local readiness report](READINESS.md) for coverage and evidence locations.

The UI uses the shared EDAYA theme, fonts and logo with a 1024-pixel navigation breakpoint. Each list switches to labelled, stacked records when its columns no longer fit. Admin uses the existing browser keys for locale, palette, color mode and nonproduction API selection. Spark-managed credentials and unavailable Spark policies remain read-only.

# Flutter CI and releases

Each app and Common have separate Push, PR and Deploy workflows. GitHub applies the path filters before scheduling runners. A change under `apps/teacher/` starts Teacher alone. A change to both native apps starts two independent runs for that event.

| Scope | Push | Pull request | Deploy | Publication |
| --- | --- | --- | --- | --- |
| Common | [Push](../../.github/workflows/common-push.yml) | [PR](../../.github/workflows/common-pr.yml) | [Deploy](../../.github/workflows/common-deploy.yml) | Shared checks only |
| Staff | [Push](../../.github/workflows/staff-push.yml) | [PR](../../.github/workflows/staff-pr.yml) | [Deploy](../../.github/workflows/staff-deploy.yml) | Staff Worker |
| Guardian | [Push](../../.github/workflows/guardian-push.yml) | [PR](../../.github/workflows/guardian-pr.yml) | [Deploy](../../.github/workflows/guardian-deploy.yml) | Web Worker, Android and iOS |
| Teacher | [Push](../../.github/workflows/teacher-push.yml) | [PR](../../.github/workflows/teacher-pr.yml) | [Deploy](../../.github/workflows/teacher-deploy.yml) | Web Worker, Android and iOS |
| Admin | [Push](../../.github/workflows/admin-push.yml) | [PR](../../.github/workflows/admin-pr.yml) | [Deploy](../../.github/workflows/admin-deploy.yml) | Admin Worker |
| Entry | [Push](../../.github/workflows/entry-push.yml) | [PR](../../.github/workflows/entry-pr.yml) | [Deploy](../../.github/workflows/entry-deploy.yml) | Shared app Worker |

Each run pins its Rust commit and restores its own generated client and lockfile. Push and PR entries have read-only permissions. Each app has its own Deploy publication jobs. Each Flutter app repeats the shared checks within its own release so the evidence matches its source, backend and attempt.

### Push and PR scheduling

All six [Push and PR preparation jobs](../../.github/ci/prepare/automatic.yml) use one checkout per workflow. Each runs the gate first and freezes the client only for selected work. Common, Entry, Admin, Guardian and Teacher compute the execution plan from those same inputs before any analysis starts. Downstream jobs restore and verify the frozen artifact in their own checkouts.

The [Push and PR scheduler](../../tooling/repo/bin/push_checks.dart) keeps the existing test exclusions and evidence checks.

- Staff runs diagnostics and three test groups in parallel. PRs also run a separate browser check.
- Entry checks its static bundle and role links on Push and PR.
- Common runs shared package tests alongside tooling tests followed by the remaining packages one at a time. Both processes must succeed before Ruby, Node and evidence recording.
- Admin, Guardian and Teacher run Levit before Dart analysis. Unit tests run on a separate runner. Guardian and Teacher retain the additional production login check.

## Editing CI

Edit the [grouped CI sources](../../.github/ci/README.md) and run `node .github/ci/entries.mjs` from the repository root. Commit the regenerated workflows and actions alongside their sources. Run `node .github/ci/entries.mjs --check` to verify them without writing. GitHub loads [workflows from the top level](https://docs.github.com/en/actions/how-tos/reuse-automations/reuse-workflows) of `.github/workflows/` and [composite actions](https://docs.github.com/en/actions/tutorials/create-actions/create-a-composite-action) from individual action directories.

For external dispatch callers, use `<scope>-deploy.yml` with the existing `workflow_dispatch` inputs. For example, `gh workflow run guardian-deploy.yml --ref staging` requests validation. Publication requires enabling `release` on an eligible branch.

## Trigger behavior

Each matching push starts one entry per scope. The branch determines which entry GitHub runs.

| Event | Entry | Work in each matching app |
| --- | --- | --- |
| Push outside `staging` and `main` | Push | Flutter analysis and unit tests or static Entry checks |
| PR into `staging` or `main` | PR | Affected checks, integrations and unsigned builds |
| Merged dev PR into `staging` | Publish merged staging web apps | Publish the checked Admin and Staff web bundles when affected. Other matching workflows validate only. |
| Push to `main` | Deploy | Validate production builds without signing or publication |
| Manual run (`workflow_dispatch`) | Deploy | Validate the selected app and all supported builds by default. The target defaults to staging. Optional mobile and Rust revisions apply to validation only. |

Only this repository’s `dev` can open a valid staging PR. For manual releases after [deployment approval](#deployment-prerequisites), choose the affected app’s **Deploy** workflow in Actions, select the current `staging` or `main` branch, enable `release` and leave the revision fields empty. The branch selects the release destination. Common only validates. Staff Deploy runs analysis, unit tests, shared checks and the web build before qualification.

Require **Staging PR source / Require same-repository dev** in staging branch protection after confirming its displayed name on a PR. This separate check runs even for documentation-only changes and needs no checkout or secrets. Keep existing PR review and validation requirements. Verify the live rules before promotion.

The old aggregate PR report is retired. Avoid making every app report a mandatory check on every PR. GitHub can leave a [path-filtered required check pending](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#onpushpull_requestpull_request_targetpathspaths-ignore).

## Change selection

Each entry watches only the reusable workflows it calls, including nested calls. Pushes compare the previous tip with the new one. PRs compare the base SHA with the tested merge commit. The [gate](../../.github/scripts/gate.mjs) examines both sides of renames and limits the result to the current entry. Missing history expands validation within that app only. Documentation-only changes skip app workflows. Each publishing app’s report verifies the job list for its entry and checks the results against the plan.

| PR change | Work |
| --- | --- |
| Staff runtime code | Staff analysis, tests, Flutter web release build and intercepted login check |
| Staff test files only | Staff analysis and tests. Skip the web build and browser check. |
| Web design package (`edaya_workbench`) | Admin, Staff and Common |
| Admin Dart code | Admin analysis, unit tests, Flutter integration, web build and offline browser check |
| Guardian or Teacher Dart code | That app's analysis, unit tests, Flutter integration, web checks and Android build. PRs into main add iOS. Staging also adds iOS for dependency changes and platform-related files such as Firebase and push notifications. |
| Guardian or Teacher web directory | Only the matching web build and browser check |
| Entry assets | Static bundle, browser navigation and association checks |
| App Android or iOS directory | Only that app's matching platform build |
| Apple or Android build tooling | Shared checks and the matching platform for both native apps |
| App unit tests or integration tests | Analysis and unit tests, or the corresponding integration suite, respectively |
| Shared UI and assets (`edaya_shared`) | Guardian, Teacher, Staff and Common. Entry also checks the five files it copies, the logo, two fonts and their licenses. |
| Authentication or API client runtime | All four Flutter apps and Common, including the shared API suite |
| One app’s `pubspec.yaml` | That app and Common, which checks the dependency graph |
| Workspace lockfile, root package or unknown package | All four Flutter apps and Common |
| Shared package tests | Shared checks only |

[Package consumers](../../.github/ci/triggers/paths.mjs) drive both generated path exclusions and the early [gate](../../.github/scripts/gate.mjs). Update them when dependencies change. The pipeline test compares the filters with the resolved Flutter package graph. Common still checks shared packages, but its API suite runs for packages used by the integration tests. App-specific integration tests remain independent.

Release planning reads only the current app's receipts. Only a native build can reserve a store number. Web-only pushes skip stores. A release started by hand considers both stores and the web Worker even if the last push changed only web assets. A web job runs for an affected web target even if its last publication receipt is current.

## Execution and recovery

The gate pins the mobile commit and Rust revision. Branch and PR runs prefer the matching Rust branch and fall back to dev. Deploy uses the [reviewed Rust commit and OpenAPI SHA-256](../../.github/scripts/release-backend.json). Only manual validation accepts overrides. Renew both frontend pins together after reviewing any backend change. Regenerate both clients, compare the schema fingerprints and requalify all three exact commits before authorizing publication.

Set `BACKEND_CHECKOUT_TOKEN` as a repository Actions secret in `edaya_frontend`. Grant **Contents: Read-only** on `Maya-Invest/edaya_backend` for the gate, preparation and all integration jobs. If the gate reports HTTP 404 for an existing Rust ref such as `dev`, check that the token includes the Rust repository. A token scoped to selected repositories may predate it. After updating access, rerun all jobs on the affected branch tip.

Flutter preparation generates and freezes one client and lockfile. When an integration is selected, the run obtains one fixture Worker and its command-line tool. Each API or app integration restores them into a private runner. Admin uses the shared Flutter integration job and a dedicated platform fixture. The same [Rust action](../../.github/ci/checks/checks.rust.action.yml) runs the API, Guardian and Teacher suites. The browser release smoke test uses the Playwright version locked in `tooling/web`.

Guardian integration and the Admin web check use GitHub-hosted Ubuntu runners on PRs. Both use [the Chromium action](../../.github/ci/checks/checks.chromium.action.yml) with their own locked Playwright installation. On PRs the action installs only the headless shell and launches it to check the runner libraries. If that fails it installs system dependencies and retries installation. The PDF and browser checks still run. Deploy keeps the full Chromium installation with system dependencies.

Teacher PR integration runs scenarios serially against the isolated fixture. Teacher workflow tests wait for controls to become visible and tappable before interacting with them. After a successful suite, the PR log shows each registered scenario ID and its elapsed milliseconds from Flutter test events. These timings exclude fixture startup and test discovery. The Teacher integration job needs no Chromium installation.

Shared analysis, unit tests and API verification must succeed before Flutter publication. Each application runs its own verification and builds concurrently. Each app has a separate check result. A deployment qualifies each affected app using shared evidence and that app's required stages. A failing platform blocks the affected application's other changed platform. Successful deliveries in another app or store remain independent.

The execution plan records the selection and previous receipts. Native decisions use reachable runtime packages, platform files, configuration and pinned tools. For configuration held outside Git, increment the matching repository variable when a change affects the delivered app. The variables are `GUARDIAN_ANDROID_CONFIG_REVISION`, `GUARDIAN_IOS_CONFIG_REVISION`, `TEACHER_ANDROID_CONFIG_REVISION` and `TEACHER_IOS_CONFIG_REVISION`. Never put secrets in revision values.

Publication records a dedicated GitHub deployment task per environment, app and platform after delivery. The first native release includes both stores when neither has a receipt. An inaccessible history blocks the decision. Each app and store shares a publication lock across environments. Each Worker has its own lock.

Publishers recheck the current branch head and receipts after restoring qualified artifacts. A higher native build already published from either branch blocks an obsolete allocation. Reconcile partial deliveries and retry with a fresh dispatch on the current tip. If another merge reaches `staging` before an app publishes, that app's run stops as superseded. Review the new tip and request another manual release. Each attempt restores only its own qualified binaries. A completed Play release remains unchanged when retrying Apple. A production iOS release counts as delivered after App Review submission. A retry after a successful upload and failed submission allocates a new iOS build.

## Web Workers

Use the [web promotion checklist](../web-promotion.md) for the planned transfer to Flutter. The assignments below remain in force until their individually approved switches.

| Mobile directory | Staging on `staging` | Production on `main` |
| --- | --- | --- |
| `apps/admin` | `edaya-webadmin-dart-staging` | `edaya-production-admin` |
| `apps/staff` | `edaya-staging-staff` | `edaya-production-staff` |
| `apps/guardian` | `edaya-staging-guardian` | `edaya-production-guardian` |
| `apps/teacher` | `edaya-staging-teacher` | `edaya-production-teacher` |
| `apps/entry` | `edaya-staging-app` | `edaya-production-app` |

**Check existing bindings before approval.** Publishing changes content on any attached host. On staging only, verify the Staff alias `staging.app-dart.edayaplus.com` and Admin alias `staging.admin-dart.edayaplus.com`. Keep `staging.staff.edayaplus.com` on the same Staff Worker until the Svelte sites retire. Require fresh ownership and routing evidence for each host. Stop if the separate `edaya-staging-admin` script is still a candidate or ownership is ambiguous. Preserve Svelte on `[staging.]app.edayaplus.com` and `[staging.]admin.edayaplus.com`, including invitation and association files. Do not bind Entry to either host. Keep Flutter production sites separate and unbound. The [shared configuration](../../tooling/web/worker.mjs) omits routes and custom domains and disables workers.dev and preview URLs. Existing Admin and Staff sites keep serving their current hosts. Configure the `CLOUDFLARE_ACCOUNT_ID` variable and `EDAYA_FLUTTER_WORKER_TOKEN` secret for each GitHub environment. The token needs Worker reads, asset uploads and deployment rights for the intended account. Only the guarded publishing step receives it. No DNS changes are part of this pipeline.

The four Flutter web bundles use `https://staging.api.edayaplus.com` or `https://api.edayaplus.com`. CI sets `PRODUCTION` from the branch and disables test OTP access. Production web builds set `PIN_WEB_API=true` and ignore saved API preferences. Guardian and Teacher retain developer settings on staging. Staff and Admin expose environment selection only for development and local fixtures. Invitation links never select an API. Before binding any hosts, confirm the canonical API serves the intended Rust environment, validate CORS and authentication, and reconcile outstanding invitation issuers. Test installed-app handoff on devices and check the association files on the real domains before switching traffic.

The [Entry bundle](../../apps/entry/web/index.html) uses the four future role hosts, with the `staging.` prefix in staging. It serves the existing mobile association files with JSON headers. Chromium tests the role links, bookmarks, both invitation prefixes, fragment preservation and unknown paths. Entry uses the standard frozen preparation and qualification records. It needs no Flutter compilation or Rust test fixture.

The [web workflows](../../.github/ci/web/) stage each bundle under `.release/<app>/web`. Admin tests Skwasm, CanvasKit and WOFF2 fonts. Staff checks signed-out login and the two school invitation fragments. The [Guardian](../../apps/guardian/tool/main_web.dart) and [Teacher](../../apps/teacher/tool/main_web.dart) web launchers enable path URLs before starting their existing apps. Their browser checks load the public FlutterFire SDK scripts and intercept application requests to verify login, invitation handoff and refresh. Each Deploy checks the downloaded bundle, runs `cf deploy --dry-run`, checks the resulting Worker configuration, exercises the HTTP responses with the pinned Miniflare runtime and compares all assets with the staged files. Both `web_<app>` and `test_web` must match the same digest. Qualification checks the digest again before publication.

The publisher rejects split traffic and compares the active Worker version message to the qualified SHA-256. It requires approval for the exact current deployment before any upload, skips identical uploads and confirms the active version before writing a GitHub deployment receipt. Each upload records the Worker, deployment and version IDs, including re-publication of the same digest after a rollback. Follow the [per-host recovery runbook](../web-recovery.md) for the deployment and bundle approval, cutover and rollback. This check uses the Cloudflare API because the existing public domains serve other deployments. A retry requires a new dispatch and a new review of the planned destinations. A manual release of Guardian or Teacher also evaluates both stores.

## Native release credentials

Keep existing platform registrations, signing identities, store tracks and approvals. Native staging uses `https://staging.api.edayaplus.com`, and production uses `https://api.edayaplus.com`. Production ignores saved API overrides.

| Actions secret | Purpose |
| --- | --- |
| `ANDROID_SIGNING_BUNDLE` | Upload keys, signing properties and Firebase configuration |
| `IOS_SIGNING_BUNDLE` | Distribution certificate and App Store profiles |
| `APP_STORE_CONNECT_API_KEY_JSON` | TestFlight and App Review |
| `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` | Play track publication |

### Store build counter

Only runs with a changed native destination reserve a build. A short shared queue creates the next `mobile-store-build/<number>` tag. Changed platforms in the same app run use that number. Concurrent Guardian and Teacher releases reserve distinct numbers. Failed releases keep their reservation. Preserve all tags and the same `PLAY_VERSION_CODE_BASE` across branches. Before migrating a repository without tags, seed the highest verified previous store build if the latest historical prepared artifact has expired.

### Upload the signing bundles

Use a terminal on the Mac holding your existing signing keys. Run these commands from the mobile repository root. The two packers below write compact JSON to a private temporary directory. You can skip the packers if you already have the two JSON bundles in a private directory.

```sh
export EDAYA_SIGNING_DIR="$(mktemp -d)"
```

**Android.** Use the existing Play upload keystore, the signing properties for each alias, and the two v2 Firebase registrations.

```sh
python3 - <<'PY'
import base64, json, os
from pathlib import Path

os.umask(0o077)
keystore = Path("android-signing/edaya-upload.jks").resolve()
apps = {}
for app in ("guardian", "teacher"):
    android = Path(f"apps/{app}/android")
    props_file = android / "key.properties"
    props = dict(line.split("=", 1) for line in props_file.read_text().splitlines()
                 if "=" in line and not line.startswith("#"))
    if (props_file.parent / props["storeFile"]).resolve() != keystore:
        raise SystemExit(f"Check the upload keystore path in {props_file}")
    apps[app] = {key: props[key] for key in ("keyAlias", "keyPassword", "storePassword")}
    apps[app]["firebase"] = json.loads((android / "app/google-services.json").read_text())
bundle = {"keystore": base64.b64encode(keystore.read_bytes()).decode("ascii"), "apps": apps}
with (Path(os.environ["EDAYA_SIGNING_DIR"]) / "android.json").open("x") as out:
    json.dump(bundle, out, separators=(",", ":"))
PY
```

**Apple.** In Keychain Access, export the Apple Distribution identity including its private key as a password-protected `.p12`. Download the two App Store distribution profiles issued for that certificate and team `SQFU4GGCX2`. Replace the three example paths below. The password prompt reads from the terminal with echo disabled. [Apple signing requirements](apple-releases.md#credentials)

```sh
python3 - /path/to/distribution.p12 /path/to/guardian.mobileprovision /path/to/teacher.mobileprovision <<'PY'
import base64, getpass, json, os, sys
from pathlib import Path

os.umask(0o077)
cert, guardian, teacher = (base64.b64encode(Path(p).read_bytes()).decode("ascii") for p in sys.argv[1:])
bundle = {"certificate": cert, "password": getpass.getpass("P12 export password: "),
          "profiles": {"guardian": guardian, "teacher": teacher}}
with (Path(os.environ["EDAYA_SIGNING_DIR"]) / "ios.json").open("x") as out:
    json.dump(bundle, out, separators=(",", ":"))
PY
```

**Upload on the current Free plan.** Repository-level Actions secrets can hold both signing bundles. The release caller explicitly passes the signing secrets to their platform build jobs. This makes each value available to eligible workflows across this repository. It also means both Android environments use the same signing bundle. The two stores also require their publishing credentials. Each JSON payload must fit GitHub's 48 KB secret limit. The CLI reads from standard input and encrypts before sending. [GitHub secret limits](https://docs.github.com/en/actions/how-tos/write-workflows/choose-what-workflows-do/use-secrets#storing-large-secrets) · [GitHub CLI](https://cli.github.com/manual/gh_secret_set)

```sh
gh secret set ANDROID_SIGNING_BUNDLE --repo Maya-Invest/edaya_frontend < "$EDAYA_SIGNING_DIR/android.json"
gh secret set IOS_SIGNING_BUNDLE --repo Maya-Invest/edaya_frontend < "$EDAYA_SIGNING_DIR/ios.json"
gh secret list --repo Maya-Invest/edaya_frontend
```

For environment-scoped signing on a supported plan, create `staging` and `production` in repository Settings → Environments. Use the commands below instead. Run `gh secret list --repo Maya-Invest/edaya_frontend --env production` (and likewise for `staging`) to verify the names.

```sh
gh secret set ANDROID_SIGNING_BUNDLE --repo Maya-Invest/edaya_frontend --env staging < "$EDAYA_SIGNING_DIR/android.json"
gh secret set ANDROID_SIGNING_BUNDLE --repo Maya-Invest/edaya_frontend --env production < "$EDAYA_SIGNING_DIR/android.json"
gh secret set IOS_SIGNING_BUNDLE --repo Maya-Invest/edaya_frontend --env staging < "$EDAYA_SIGNING_DIR/ios.json"
gh secret set IOS_SIGNING_BUNDLE --repo Maya-Invest/edaya_frontend --env production < "$EDAYA_SIGNING_DIR/ios.json"
```

If you created the temporary directory above, remove its generated `android.json` and `ios.json` after confirming the uploads. Keep the original keystore, certificate, profiles and passwords in your credential backup.

### Store and app-owner checks

Store accounts, highest uploaded versions and production push delivery still need confirmation by the respective account owners. The app identities used by the workflows are:

| App | Google Play package | App Store bundle ID |
| --- | --- | --- |
| Guardian v2 | `ca.mayainvest.edaya.guardian` | `ca.maya-invest.edaya.guardian` |
| Teacher v2 | `ca.mayainvest.edaya.teacher` | `ca.maya-invest.edaya.teacher` |

| When | Owner | Configure or verify |
| --- | --- | --- |
| Before Google Play internal testing | Google Cloud and Play admins | Enable the Android Publisher and IAM Service Account Credentials APIs. Grant each service account Token Creator on itself for the workflow's access-token flow. In Play Console, grant both accounts view access to both apps, the publisher testing-track release access, and the promoter production release access. Confirm both apps have Play App Signing, the matching upload certificates, initial AABs accepted, an internal tester list and opt-in links. Compare existing codes before choosing the base. [Google Play setup and exact signing JSON](google-play-releases.md) |
| Before TestFlight | Apple Developer and App Store Connect admins | For team `SQFU4GGCX2`, confirm both explicit identifiers, enable Push Notifications on both, issue App Store profiles covering the supplied certificate, and confirm both app records and API keys. Set up an internal group with automatic distribution for each app, add testers, and clear applicable export-compliance prompts. Both v2 pubspecs currently select `1.0.0`. Check each app's version and build history before the first upload. [Apple setup and exact signing JSON](apple-releases.md) · [Apple internal testing](https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers/) |
| Before testing push | Firebase admins | Confirm that the Firebase project `edayaplus` has production APNs credentials for both iOS registrations. Validate on store-installed builds. [Apple push setup](apple-push-notifications.md) |
| Before public release | Store release owners | Complete the applicable listing, privacy, policy, country availability and review information for both apps. Validate the tested source on `main` before authorizing a production dispatch. Release approved Apple builds manually and use Play Console managed publishing to control eligible Google Play updates. [Google Play](google-play-releases.md) · [Apple](apple-releases.md) |

## Deployment prerequisites

A merged dev PR is the staging release decision for Admin and Staff. Both web checks use the reviewed Rust pin. The PR builds each affected bundle once, tests it and saves it with the source tree, base, head, run, attempt and checksum. The staging workflow checks the merged PR and successful checks, then verifies its files against that exact tree. A direct push, an outdated PR base, an incomplete check or a changed Worker stops publication. Refresh dev against staging and pass the checks again if the base advances. A test-only change does not publish. No manual registration on main is needed for this path.

Keep the staging branch restriction and the Worker-specific secrets `EDAYA_FLUTTER_WORKER_TOKEN` for Admin and `EDAYA_STAFF_WORKER_TOKEN` for Staff. The staging variable `CLOUDFLARE_ACCOUNT_ID` must identify their account. Only the selected Worker is updated. Neither publisher can assign hostnames. A Worker serving multiple domains updates all its aliases. Check each job and its deployment receipt separately. If one fails, reconcile the actual version against the last receipt before another release. Follow [web recovery](../web-recovery.md) for rollback.

The following instructions apply to manual releases. Before merging or pushing through `dev`, `staging` and `main`, inspect the workflows that will run and stop pending older publishers. Obtain explicit approval **before** any update that could still publish.

Restrict each environment to its release branch. Require an environment reviewer unless the release owner has explicitly suspended this requirement for staging. For staging Admin, Staff and Entry use the [review interval](../web-recovery.md#staging-admin-staff-and-entry-review-interval) while that decision applies. Hold if any other control is unavailable. For one app at a time, record the reviewed commit pair, environment, targets and expected effects. In each destination set the environment secret `EDAYA_FLUTTER_APPROVAL` to `<environment>:<app>:<frontend SHA>:<backend SHA>` with full lowercase commits. Clear it after the attempt. A fresh manual dispatch with `release` enabled can create a store build tag before compilation. Inspect the plan before allowing that reservation. Inspect qualification and each destination before approving upload. Play prepares and commits a track edit. Apple uploads to TestFlight and the production review job submits the exact processed build. Web deploys the qualified assets. Verify each receipt before proceeding to the next app.

App qualification requires every planned job to succeed. Only jobs outside the plan may be skipped. The report checks for missing, failed, cancelled, abandoned or unexpectedly skipped jobs. Require the PR report check in branch protection after verifying the displayed name. Keep the Rust fixture build and the Admin harness available at the pinned revisions.

Guardian and Teacher PRs compile the existing Dart CLI in preparation with the locked workspace. The final [report job](../../.github/workflows/_native_pr_report.yml) downloads this attempt’s tool, prepared inputs and app-specific stage artifacts. It runs the same `ci finalize` checks and uploads the qualification record without a second Flutter installation. The report runs even when a prerequisite fails and includes the actual qualification step outcome. Push, Deploy and the other apps keep their existing qualification paths.

GitHub hosts Linux jobs on `ubuntu-24.04` and Apple Silicon jobs on `macos-15`. The cache warmer targets both images. Mobile and backend checkouts use the pinned GitHub checkout action. Standalone Push and PR reports fetch only `.github/scripts/report.mjs` at the triggering SHA.

Teacher iOS PR builds use `macos-15-intel` and Guardian uses `macos-15` so they can draw from separate runner pools. Both use Xcode 26.1.1. The generated PR workflows run the same unsigned compilation commands as Deploy validation and cannot accept distribution credentials. Teacher and Guardian Deploy jobs use `macos-15-intel` for iOS builds, TestFlight uploads and App Review submissions. The release planner hashes the separate Deploy build workflows.

If GitHub reports an `abandoned` build, check the job annotations for runner availability. When a hosted runner could not pick up the job, choose **Re-run all jobs** once capacity is available. Prepared inputs and stage artifacts are scoped to the run attempt, so a partial retry cannot reuse the previous attempt’s evidence.

CI uses Flutter 3.44.8, Bun 1.4.4 and Node 22.22.0. Repository tools and the Apple release bundle are pinned.

## Release evidence

`.ci-evidence/qualification.json` records source identity and mandatory outcomes. `.release/<app>/manifest.json` records source commit, environment, tool version, API fingerprint, artifact hashes and status. Consumer evidence includes backend commit and generated-client checksums. Evidence is an output; it does not pin another repository's future release. Private fixtures are disposable and logs are sanitized before they become retained evidence.

## Cache policy and fixture reuse

[Maintenance / Flutter caches](../../.github/workflows/cache-warm.yml) warms Linux and Apple Silicon macOS every Monday and Thursday at 05:23 UTC on the default branch. It can also run manually there after an SDK change. It has read-only repository access and no release steps. During Linux preparation, pushes to `dev` or the default branch and release runs can save missing Flutter SDK and Pub caches. Linux PR jobs and other branch checks only restore these caches. On Apple Silicon, releases and same-repository PRs can populate missing Flutter SDK and Pub entries. A PR can reuse its own saves on later runs of that PR. Fork PRs only restore these native caches. [GitHub cache scope](https://docs.github.com/en/actions/reference/workflows-and-actions/dependency-caching#restrictions-for-accessing-a-cache) allows feature branches to read the default branch’s caches.

| Input | Reuse policy |
| --- | --- |
| Flutter and Pub | Exact SDK revision and platform. Pub tries the lockfile hash, then the most recent download cache for that SDK. Every job still runs `dart pub get --enforce-lockfile`. |
| Web Worker, Android and iOS | Release builds and same-repository PRs enable Gradle User Home saves and save missing Swift dependencies after a successful build. SwiftPM shares bare repositories for a compatible Xcode build and CPU. Each app resolves its own pins and keeps its own binary artifacts. |
| Web and integration tools | Admin and Staff validation cache npm downloads by app lockfile. Fixture builds and consumers cache Bun registry downloads by the backend lockfile. Both use locked installs. The Cloudflare publisher keeps npm caching disabled. |
| Workflow lint | The actionlint archive is checked against the pinned SHA-256 checksum before extraction. |

The Rust repository’s `branch_check.yml` and `deploy.yml` package a separate Linux x64 fixture on pushes. The artifact name is `mobile-fixture-v1-linux-x64-<backend SHA>-<attempt>` and retention is seven days. The [mobile fetcher](../../.github/scripts/fixture.mjs) requires a successful push from that repository and revision, checks the artifact digest and validates the archive layout and embedded revision. Bump the fixture version in both repositories if the format or runtime contract changes.

To reuse backend artifacts, the existing `BACKEND_CHECKOUT_TOKEN` also needs **Actions read** on `Maya-Invest/edaya_backend`. PRs check the exact compiled cache after an unavailable backend artifact and verify its contents and revision before reuse. This lookup runs in parallel with unit tests, analysis and builds. Integration requires a matching fixture revision. On a miss, [fixture preparation](../../.github/ci/prepare/prepare_rust.workflow.yml) queues fallback jobs by ref and backend commit. They check the exact compiled cache after entering the queue. The first miss builds locally. Subsequent jobs reuse that package when available. Manual dispatch can read this cache but does not save a compiled fixture. Each run uploads a fresh attempt-scoped copy and executes its own integration tests. Test evidence, release files and signing material stay out of these caches.

## Measuring CI

Use `node .github/scripts/timings.mjs --cache RUN_ID [RUN_ID ...]` for Flutter SDK and Pub restore counts from available job logs. The report separates Pub fallback restores from exact hits. Setup seconds are combined runner time across successful setup steps, including overlapping jobs. Check the fixture job summary for the backend artifact result.

Use a read-only GitHub CLI session and run `node .github/scripts/timings.mjs B1 B2 B3 B4 B5 -- C1 C2 C3 C4 C5` with completed run IDs. Choose equivalent target, workload, SDK, runner and cache conditions. Keep full releases, incremental releases and check runs in separate comparisons. The script rejects retries, failed runs and incomplete job lists.

The report gives median and p95 seconds from creation to final qualification and completion. Runner, macOS, setup and publication time sum job or step durations, including overlapping work. Cache step counts describe visible steps only. Use the SDK and Pub hit indicators in job summaries to distinguish warm runs. Count actual deployments from the destination receipts and Worker versions.

Five successful legacy staging runs (`49117713517`, `48642780306`, `44455101496`, `44255412572`, `44006957482`) took a median of 13 min 11 s to qualify and 24 min 14 s to finish. Their p95 values were 18 min 52 s and 39 min 16 s respectively. These runs covered the two native apps. Report Admin separately when comparing a full three-app run.

## Backend input

Local production generation defaults to backend `main` and local staging generation to `staging`. Resolve once and detach at that SHA. A moving branch cannot change an existing checkout or generated client. The selected branch identifies the source tested, not necessarily the currently deployed backend.

Local preparation defaults to staging. `--ref <branch-or-commit>` is an explicit local override. `--backend-root <clean-checkout>` accepts an already resolved checkout. Release CI uses the reviewed Rust pin. Branch checks and PRs match the feature branch, with a fallback to dev. Deploy validation accepts an explicit override. Integrations verify the backend checkout still equals the prepared client's commit and has no tracked edits before starting services.

## Mobile commands

```sh
flutter pub get
# The workspace includes tooling/repo.
dart run edaya_repo:repo generate client staging --backend-root ../edaya_backend
flutter pub get --enforce-lockfile
dart run edaya_repo:repo check
dart run edaya_repo:repo ci verify
dart run edaya_repo:repo ci integration
```

Dart generates school and authentication contracts from the Rust repository’s `contracts/openapi.json` into ignored `packages/edaya_api_client/lib/src/generated`. Handwritten runtime code, generator and generator test fixtures remain tracked. Generated binding metadata is in `.generated/client-bindings.json`. A clean checkout must run preparation before application analysis, tests or builds. Bun is needed only when running backend integration services/tools.

The `api`, `guardian_v2`, `teacher_v2` and `admin` integration suites are mandatory. Their machine-event gate rejects empty/incomplete discovery, missing or duplicate scenarios, skips, runner errors, stale results and unmapped routes. JSON output is sanitized. Run `dart run edaya_repo:repo ci validate-integration` to validate existing results without executing suites.

## Android releases

Use `dart run edaya_repo:repo build staging` for both apps' signed APKs and AABs, or `build production` for both signed v2 AABs. Release paths are `apps/guardian` and `apps/teacher`; logical app keys remain `guardian` and `teacher`. CI uses Java 17 and Flutter 3.44.8. Environment secret `ANDROID_SIGNING_BUNDLE` contains the existing keystore/apps bundle with guardian and teacher aliases/passwords and each Firebase configuration. Local builds can use existing private signing files. Missing credentials, debug certificates, app ID mismatches or signature verification errors block output.

Signed builds use the pinned source and transferred generated client. APK verification uses apksigner/aapt; AAB verification uses jarsigner/keytool, with signing certificate provenance and SHA-256 artifact hashes in `.release/<app>/manifest.json` on CI. Approved manual releases publish their qualified AABs to the matching Play track. Restored private signing files are cleaned up after the build. Apple build and publishing jobs exchange the signed IPAs verified by finalization. [Google Play releases](google-play-releases.md) · [Apple releases](apple-releases.md)

Brand tokens, galleries, design review, keystore setup and SVG/native icon generation are Dart/Flutter commands under `generate` and `maintenance`. The asset generator runs through Flutter rendering; Node is no longer needed.

## Entrypoint migration inventory

| Previous entrypoints | Replacement or disposition |
| --- | --- |
| `generate-api-bindings.sh`, binding drift and mobile contract checks | Dart client acquisition/checks; ignored generated school/auth bindings |
| `integration-runner.py`, `staging-smoke.py`, their Python tests | `tooling/repo/lib/src/integration.dart`, `smoke.dart`, Dart tests |
| `brand-{tokens,check,gallery}.py`, Node `brand-assets.mjs` | Dart brand tools and Flutter SVG rendering |
| `build-staging-apks.sh`, `build-play-aab.sh`, APK signature/provenance scripts | Dart Android build/signature/artifact pipeline |
| `create-android-keystore.sh`, `dart-fix-package.sh`, `design-review.sh` | Explicit Dart maintenance commands |
| `ci_support.py`, shell service/lint launchers and workflow tests | Dart evidence/workflow tools, backend owned fixture and pinned actionlint |
| `release-contract.py`, committed generated binding snapshots | Removed; checksummed acquisition/release outputs |

Application analysis and tests run after client preparation. CI installs dependencies with `--enforce-lockfile` and checks the prepared lockfile again when recording each build. Android release builds let Flutter regenerate the plugin list in release mode so it excludes development-only plugins such as `integration_test`. Native Gradle/Flutter platform wrappers remain supported.

## Local migration rehearsal — 2026-10-11

A clean, isolated checkout acquired the tracked API definition from one immutable backend snapshot, generated the ignored Dart inputs, and passed application analysis, unit/widget tests and all integration suites: API **47/47**, guardian **43/43**, teacher **33/33**. The backend snapshot was local rehearsal source, not a claim about a deployed backend revision. The final tooling and retained generator also pass Dart analysis; all **18** tooling tests pass. Generator formatting changes were checked to preserve every generated-client checksum.

Both guardian and teacher staging APKs and production AABs were built locally with release signing. APK application identities, APK/AAB signatures, certificate fingerprints and output checksums were verified. Flutter asset rendering was exercised in a temporary output directory. No artifacts were published or submitted to stores.

The exact CI workspace setup command, `dart pub get --enforce-lockfile`, also passed with the pinned Flutter SDK. The evidence artifact retains sanitized machine-readable integration diagnostics as well as suite counts. GitHub-hosted qualification, artifact handoff and environment/signing-secret configuration were not established by this local rehearsal; configured environment approvals and protections still govern releases.

# Flutter CI

Edit CI in this folder. Each of the six scopes has a **Push**, **PR** and **Deploy** entry. The [unfiltered staging source check](triggers/staging-source.yml) runs separately for every staging PR, including documentation-only changes. The [workflow map](../../docs/reference/ci-setup.md) links the 18 entries and explains release eligibility. [Flutter cache maintenance](triggers/cache-warm.yml) is a separate scheduled and manual workflow on the default branch.

## Where to make changes

| Folder | Responsibility |
| --- | --- |
| [triggers](triggers/) | Push, PR, Deploy, permissions, concurrency and [path filters](triggers/paths.mjs) |
| [prepare](prepare/) | Revision selection, Flutter setup, API client, fingerprints and Rust fixtures |
| [checks](checks/) | Common and app analysis, unit tests and isolated Rust integration |
| [web](web/) | Five web builds, browser checks and Staff validation |
| [native](native/) | Store build numbers, signing, Android and iOS builds |
| [evidence](evidence/) | Stage artifacts, qualification and the final report |
| [publish](publish/) | Cloudflare, Google Play, TestFlight and App Review |

[entries.mjs](entries.mjs) selects jobs by scope and trigger. **Push** handles branches outside `main` and `staging` and runs checks only, including browser validation for Entry. **PR** adds the applicable integration and unsigned build jobs. **Deploy** handles pushes to `main` and `staging` plus manual runs. Staging Admin and Staff use **Publish merged staging web apps** after a successful dev PR. The staging job verifies the PR tree and reuses each browser-tested bundle. Other releases require manual dispatch. Common only validates.

The generator follows each local workflow call, including nested calls, to generate that entry’s reusable workflow path filters. Add a job only to entries that can run it. Reserve `if` for decisions that need the [diff](../scripts/gate.mjs), [release fingerprints](../../tooling/repo/lib/src/execution.dart), dispatch inputs or earlier job results. The [report](../scripts/report.mjs) checks the expected jobs and their outcomes for the current app, event and branch.

## From source to GitHub

| Editable file | Output |
| --- | --- |
| [web/staff-push.job.yml](web/staff-push.job.yml) | Separate diagnostics and three test groups for Staff Push and PR |
| [web/build.job.yml](web/build.job.yml) | Web build for each selected app |
| [web/staff-browser.job.yml](web/staff-browser.job.yml) | Independent browser check for Staff PRs |
| [checks/integration.workflow.yml](checks/integration.workflow.yml) | [Reusable workflow](../workflows/_integration.yml) |
| [web/checks.staff.action.yml](web/checks.staff.action.yml) | [Composite action](../actions/checks/staff/action.yml) |
| [triggers/cache-warm.yml](triggers/cache-warm.yml) | [Default-branch cache maintenance](../workflows/cache-warm.yml) |

[Shared Worker tooling](../../tooling/web/) contains the pinned Cloudflare CLI, local asset router and Playwright. Set `MOBILE_APP` and `TARGET` when running the web build locally. For example, `MOBILE_APP=entry TARGET=staging dart run tooling/repo/bin/workflow.dart build-web` creates `.release/entry/web` in a clean checkout. See the [Worker matrix](../../docs/reference/ci-setup.md#web-workers) for environment settings and release checks.

The generator assembles `*.job.yml` fragments into `<scope>-<trigger>.yml`. The [Push and PR preparation template](prepare/automatic.yml) runs the gate, prepares the client and computes the plan in one checkout. Staff skips the plan. PRs prepare the Rust fixture alongside other checks when required. Only integration jobs consume it. Deploy keeps separate preparation jobs.

In preparation workflows, the generator expands the `# include client steps` and `# include plan steps` markers from [client.steps.yml](prepare/client.steps.yml) and [plan.steps.yml](prepare/plan.steps.yml). Keep those step lists unconditional. Push and PR add gate conditions to each step. Deploy applies them at the job level. Native validation steps come from [Android](native/android.steps.yml) and [iOS](native/ios.steps.yml). The [native PR template](native/pr.yml) uses those steps without distribution credentials. Same-repository PRs can seed Gradle, macOS Flutter and Pub, and Swift dependencies. The [Swift cache saves](native/ios-cache.steps.yml) follow a successful native build and use the primary restore keys. The Deploy workflows retain their signing and publication controls. The generator copies other `*.workflow.yml` and `*.action.yml` files byte for byte into GitHub’s required layout. Dots in an action name separate directories. Edit the grouped source files and commit the corresponding outputs in `.github/workflows/` and `.github/actions/` together.

Admin, Teacher, Guardian and Entry PRs combine the [web build](web/build.steps.yml) and [browser checks](web/browser.steps.yml) on one runner. Deploy splits those steps across the build and verification workflows and transfers the staged bundle between them. Both paths produce separate `web_<app>` and `test_web` evidence.

Guardian and Teacher PRs [compile the existing CLI](prepare/native-checker.steps.yml) in preparation. The [final report](evidence/native_pr_report.workflow.yml) qualifies the prepared inputs and stage evidence on the same runner, then validates the actual qualification outcome along with the upstream job results. Keep this report unconditional so a failed prerequisite cannot turn into a skipped green run.

For a new job, put the job ID at column zero so the generator can include it in `__needs__` for qualification and reporting. For a new app prerequisite, map its ID to the plan flag in `prerequisites()` in [entries.mjs](entries.mjs). The generator fills `__prerequisites__` with the expected result of each dependency. Use `__app__`, `__platform__` and `__PLATFORM__` for names. The generator fills `__release__` and `__store_build__` where applicable. Push and PR entries stay read-only. Update the [report tests](../scripts/workflows.test.mjs) and [workflow tests](../../tooling/repo/test/pipeline_test.dart) when the expected jobs change.

## Regenerate and verify

Run from the repository root with Node 22 and the prepared Flutter workspace.

```sh
node .github/ci/entries.mjs
node .github/ci/entries.mjs --check
node --test .github/scripts/*.test.mjs
dart run edaya_repo:repo ci workflows
(cd tooling/repo && dart test test/pipeline_test.dart)
```

Automatic runs and the local linter check for missing, changed or obsolete outputs. Review and remove any retired output when renaming its source. The generator never deletes files. The SDK action and the three platform build workflows contribute to release fingerprints.

See [cache policy and fixture reuse](../../docs/reference/ci-setup.md#cache-policy-and-fixture-reuse) for the backend artifact contract, access requirements, cache keys and measurement commands.

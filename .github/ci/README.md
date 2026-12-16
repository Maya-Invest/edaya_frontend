# Flutter CI

Edit CI in this folder. Each of the five scopes has a **Push**, **PR** and **Deploy** entry. The [workflow map](../../docs/reference/ci-setup.md) links the 15 entries and explains release eligibility.

## Where to make changes

| Folder | Responsibility |
| --- | --- |
| [triggers](triggers/) | Push, PR, Deploy, permissions, concurrency and [path filters](triggers/paths.mjs) |
| [prepare](prepare/) | Revision selection, Flutter setup, API client, fingerprints and Rust fixtures |
| [checks](checks/) | Common and app analysis, unit tests and isolated Rust integration |
| [web](web/) | Admin web build, browser checks and Staff validation |
| [native](native/) | Store build numbers, signing, Android and iOS builds |
| [evidence](evidence/) | Stage artifacts, qualification and the final report |
| [publish](publish/) | Cloudflare, Google Play, TestFlight and App Review |

[entries.mjs](entries.mjs) orders the jobs. The [gate](../scripts/gate.mjs) selects work from a diff and the [planner](../../tooling/repo/lib/src/execution.dart) compares release fingerprints. The [report](../scripts/report.mjs) checks the completed jobs against that plan.

## From source to GitHub

| Editable file | Output |
| --- | --- |
| [web/staff.job.yml](web/staff.job.yml) | A job included in each Staff entry |
| [checks/integration.workflow.yml](checks/integration.workflow.yml) | [Reusable workflow](../workflows/_integration.yml) |
| [web/checks.staff.action.yml](web/checks.staff.action.yml) | [Composite action](../actions/checks/staff/action.yml) |

The generator assembles `*.job.yml` fragments into `<scope>-<trigger>.yml`. It copies `*.workflow.yml` and `*.action.yml` byte for byte into GitHub’s required layout. Dots in an action name separate directories. Edit the grouped source files and commit the corresponding outputs in `.github/workflows/` and `.github/actions/` together.

For a new job, put the job ID at column zero so the generator can include it in `__needs__` for qualification and reporting. Use `__app__`, `__platform__` and `__PLATFORM__` for names. The generator fills `__release__` and `__store_build__` where applicable. PR entries must stay read-only. Update the [report tests](../scripts/workflows.test.mjs) when the expected jobs change.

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

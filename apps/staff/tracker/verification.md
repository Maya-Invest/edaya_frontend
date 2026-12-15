# Staff migration verification

The [route tracker](README.md) covers every Svelte page in the source inventory. The [journeys](journeys.md) follow actions across routes. Each milestone has its own findings, proposed fixes, Flutter placement, implementation and comparison in [evidence](evidence/). The 442 source checks describe coverage. They are separate from the Flutter test count.

## Final local run on 15 December 2026

| Check | Observed result |
|---|---|
| Repository | `dart run melos run verify` passed, including 523 Staff tests, Staff static analysis and Levit diagnostics. |
| Inventory and dependencies | `bun apps/staff/tool/tracker.mjs --check` passed. Seven tracker tests passed with 5,163 assertions. |
| Rust API | `dart run edaya_repo:repo test rust api` passed all 46 registered API scenarios on an isolated local worker. Both repositories passed `git diff --check`. Rust formatting passed. |
| Staff Web | [Chromium smoke test](../tool/browser.mjs) passed against the updated Rust fixture. Verified school changes in both directions, directory search, profile links, browser Back, English and French, dark mode and reduced motion. The final run followed a fix for a Levit scope closing before the school picker finished its exit transition. |
| Release | Flutter Web release compilation and the [intercepted login test](../tool/release_browser.mjs) passed. The demo address redirected to sign-in. The fixture allowed registration. The test saw no demo entry or test-code control and sent no requests to production. |

The release compiler warned that the Cupertino icon font was absent. Staff uses the supplied Material and Syncfusion icons. The browser test blocked a Flutter engine request for a Roboto fallback and completed with bundled assets. The design package's standalone test also logged Material icon configuration warnings. Staff itself enables Material icons. No additional font dependency was installed.

## How to interpret the evidence

- The [tracker checks](guide.md) compare addresses with the Svelte checkout and validate dependencies in both directions. They also check the order of the five steps and require a result for each assigned scenario and modal action. A verified row records the reviewer's assessment.
- The route evidence identifies the screenshots, test cases, roles and data used. Local screenshots use synthetic records and are ignored by Git. Redirects and guarded pages are assessed by their destination, access rules and side effects.
- Browser checks used loopback Flutter, Svelte and Rust fixtures. Controller and widget tests used isolated transports for deterministic conflicts, retries and changes to protected records. SQLite tests exercised backend behavior separately. A verified journey can combine these methods. It does not imply every action ran against a live server.
- Production hosting, external delivery and deployment were outside this migration. See [Run the Staff app](../README.md#run-the-staff-app) to reproduce the local setup.

## Checks with limited live coverage

| Workflow | What the review established |
|---|---|
| [Invitations and setup](journeys.md#j02) | Local links, acceptance, setup and recovery were exercised against Rust. The production host was not used. |
| [Workspace changes](journeys.md#j03) | School switching ran against Rust. A two-year fixture covered year changes and loss of grants because the demo has one published year. |
| [Teachers](teachers-and-assignments.md) and [documents](journeys.md#j16) | Automatic approval review restricted access to a seeded teacher's quick-code form and issuance of a timetable document on a read-only fixture. The Rust demo also lacked a published teacher timetable. The synthetic document transport covered issuance, download and voiding. Successful live teacher PDF rendering remains unconfirmed. |
| [Attendance](journeys.md#j08) and [lesson records](journeys.md#j09) | Automatic approval review restricted a persistent official attendance write to the seeded class. Browser reads used Rust. Attendance submission, correction and retry used isolated records. |
| [Grades and reports](journeys.md#j10) | A synthetic pupil went through grading, correction, publication and revision in Flutter. SQLite tests covered persisted calculations, rollback and publication. No seeded pupil's grades were changed by this journey. |
| [Imports and timetable generation](journeys.md#j15) | A disposable Rust school exercised 14 import types, interruption recovery, row-level failures and two timetable generations. The second run retained 294 distinct lessons. |

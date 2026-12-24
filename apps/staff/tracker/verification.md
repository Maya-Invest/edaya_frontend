# Staff migration verification

The [route tracker](README.md) covers every Svelte page in the source inventory. The [journeys](journeys.md) follow actions across routes. Each milestone has its own findings, proposed fixes, Flutter placement, implementation and comparison in [evidence](evidence/). The 442 source checks describe coverage. They are separate from the Flutter test count.

## API routing on 23 December 2026

All 559 Staff unit and widget tests passed against the generated client for Rust `8913ef102438df6168ced87a20f172826a76e1db`. The [invitation tests](../test/invite_test.dart) send valid path and fragment tokens to the configured API regardless of old routing hints. Invalid fragments never reach the API. The [login tests](../test/login_test.dart) check both linking aliases. Shared tests cover pinned web deployments, stale local storage and unavailable SMS.

The [seeded browser suites](../tool/live/README.md) `admission` and `invitation` passed using a debug web build against isolated Rust workers. Admission used a real school creation token with conflicting historical hints on an account-linking URL. It reached setup and recovered after the successful provision response was dropped. The invitation run used a fresh fragment without hints and verified mandatory terms, authenticator enrollment and recovery acknowledgment.

The [source inventory](../tool/tracker.mjs) check and its tests still find drift at Svelte `88ec0c80548b2b07b89033591c0be725c280bb2c`. Two newer paths, `/account/school-ownership` and `/configuration/school-preferences`, need source review. Adding only those paths leaves an unmatched `/configuration/tools?task=import&taskStep=settings` catalog entry. No route milestone or comparison status changed.

## Staff Levit 0.2.0 refactor on 15 December 2026

The [implementation contract](../spec.md) now covers read cancellation, controller-owned resources, pagination, deferred builders and dialog removal. Staff used its existing Rust clients. The seeded checks used a debug Flutter Web build with test OTP enabled, a new disposable copy of the demo per suite and the same Rust contract as the generated clients (`9c376e0a27a33db32ea5ddebf6ecc95197480c73`).

### Verification results

- `dart run melos run verify` passed, including 529 Staff tests, static analysis, the Levit analyzer plugin and the Guardian and Teacher login API switcher tests. The [tracker](README.md) check and all 12 tracker tests passed.
- Flutter Web release compilation and the local sign-in smoke test passed. The pre-existing Cupertino icon font warning remains. The release check intercepts network calls and verifies that the demo URL redirects to normal sign-in.
- All 12 [seeded suites](../tool/live/replay.py) passed on the rebuilt app, with retries recorded below. The [route replay](../tool/live/routes.json) passed all 78 IDs in manifest order, in one uninterrupted run. These check destinations and rendered content. The design specimen needs no server request. A successful route check alone does not prove a write.

| Seeded suites | Observed outcome |
| --- | --- |
| `admission`, `invitation`, `workspace` | Recovered a provision request after the successful response was deliberately dropped. Completed mandatory terms, enrollment and recovery. Switched school years, reloaded, and checked dashboard, access, calendar and support flows. |
| `changes`, `families` | Created, updated and removed a chapter. Checked the permission change and its effect. Reviewed ten independent guardian responses, published feedback and resolved a conversation. |
| `pupils`, `recovery` | Completed intake, card retry, profile and relationship changes. The billing retry created 12 charges and skipped 19. The portrait review passed. |
| `teachers` | Confirmed assignment and availability, moved a lesson and checked both calendars, then verified the cancelled status. Downloaded teacher and class timetables. For the schooling certificate and convocation, the other student profile showed the same document number. Download and void succeeded, and the original profile showed the voided status. |
| `attendance`, `grading` | Verified a real 409 conflict and retry, approved corrections from other actors, reloaded the affected records and read four attendance, incident and logbook files. Confirmed both period and annual publication, revisions and PDF downloads. |
| `lists` | Replayed the two layout regressions below in the browser against Rust. |

For reproduction, follow the [live runner instructions](../tool/live/README.md). Admission timed out on one attempt. Chromium could not retrieve response bodies during attendance. The [attendance runner](../tool/live/attendance.mjs) now checks response completion and the expected HTTP status on every write. It reads returned IDs for new incidents and documents, and verifies saved changes independently. Two teacher runs stalled during navigation. The [teacher runner](../tool/live/teachers.mjs) now waits for the new page to commit before matching its requests and limits the wait for a response body. The successful replays used fresh fixtures.

### Regressions reproduced during the refactor

| Interaction | Observed result after the change |
| --- | --- |
| [Class list](../test/class_groups_test.dart) and [fee catalog](../test/fees_test.dart) | Before the fix the controller changed but the student count remained visible and fee 51 stayed hidden. Both assertions now pass after one frame. The new [lists replay](../tool/live/lists.mjs) hid and restored the count on R057, then displayed rows 51 and 52 on R078 using one Rust catalog request. Neither action needed a route change. |
| [Leaving student finances](../test/student_finances_test.dart) | A delayed summary used to reach a stale-student exception during disposal in the first refactor build. Cancellation now stops that read before the follow-up account statement. This timing case uses a controlled response. |
| [Read lifetime](../test/levit_reads_test.dart) | A superseded 401 left the newer data and admission alone. Closing the owner delivered cancellation and drained a transport error. After an append failure the observed offsets were 10, 10 and 20. Refresh discarded the late page. |
| [Profile ownership](../test/staff_test.dart) | Three open/close cycles created distinct profile scopes. Every profile and contact controller was disposed. The directory retained its original child scopes with zero pending initializations and one directory query before re-admission. |
| [Terms](../test/invite_test.dart) and [asset preview](../test/school_assets_test.dart) | A delayed French response could not replace English terms. A failed refresh did not authorize consent. A preview retried once, hid bytes when the workspace changed and released its controller. These tests control response order and failures in Flutter. |

The new list assertions supplement the [existing milestone checks](live.md). They do not change historical route statuses or turn simulated timing cases into backend evidence.

## Seeded workflow review on 15 December 2026

The first review counted a route as verified when all five migration steps had evidence. It accepted Flutter tests with simulated transport and separate SQLite checks for some actions. This missed differences between what Flutter sent and what Rust accepted or returned.

The first pass reopened 51 routes and the shared shell for 20 [seeded checks](live.md). The second pass reopened the other 92 routes and reviewed their source actions, modal checks, comparison notes and previous Rust results. Each now has a separate check. The tracker requires every assigned result before restoring a milestone.

| Second pass | Routes | Evidence |
|---|---:|---|
| [Page and redirect checks](../tool/live/routes.json) | 78 | Each case opens the route, checks the exact destination including filters, and waits for expected content. Previously demonstrated Rust writes are identified in the route evidence. |
| [Login and school setup](../tool/live/admission.mjs) | 5 | Root, sign-in, demo identity, legacy invitation claim and recovery of a committed provision request after losing its response. |
| [Class and staff changes](../tool/live/changes.mjs) | 4 | Persisted chapter creation, correction and deletion. Compared a class-specific permission preview to the old profile, saved it and inspected the affected staff member. |
| [Communications and feedback](../tool/live/communications.mjs) | 5 | Checked an announcement and a cross-account conversation. Ten independent guardians submitted scores and comments. Moderation showed anonymous comments. Publication and the teacher view exposed only approved content. |

All 78 page and redirect cases passed in one uninterrupted browser replay. The 14 remaining routes passed their focused checks on separate disposable schools. Earlier verified writes remain in the original evidence records. The 442 source scenarios also include design checks, fault injection and permission guards. Several source scenarios can share one end-to-end run. The design reference route has no school mutation. Production hosting and external delivery remain outside the test environment.

[Replay the suites](../tool/live/README.md) with disposable copies of the Rust demo. Each workflow records the browser action and the outcome observed from persisted records, another session, a reload or a downloaded file. The first review remains in the individual evidence records. For the current result, follow their `seededChecks` links in the generated tracker.

| Finding from live use | Change and check |
|---|---|
| [Teacher timetable](live.md#documents) | A school-scoped projection omitted the school ID. Flutter now checks the template, teacher and year and rejects explicit school mismatches. The teacher PDF reached ready, downloaded and recorded the void reason. |
| [Logbook](live.md#lesson) | The chapter write needed a class-specific subject ID. Validation returned a list. Flutter now uses both Rust contracts. The approved revision was visible in a new read. |
| [Grade corrections](live.md#grading) | Rust omitted grade changes from the shared staff queue. The queue now includes authorized grade requests before filtering and pagination. A separate reviewer approved the change and both pupil views showed 13. |
| [Publication](live.md#reports) | Flutter now submits the report ID under the key Rust expects and reads the publication flag from the period response. Term comments, weighted annual publication, revision and both PDF downloads succeeded. |

The invitation suite supplies local legal content to the Rust parser. Mail and invitations use local test delivery. No production host, external school or shared preview data is involved. Isolated Flutter checks remain useful for malformed responses, denied actions and timing failures. They cannot close an assigned seeded check.

## Checks after the fixes

- Workspace verification passed with 523 Staff tests, static analysis and Levit diagnostics.
- The release build and intercepted sign-in check passed. The existing Cupertino font warning remains. The sign-in check only verifies that demo controls stay out of the release build.
- The tracker inventory and all twelve tracker tests passed, including checks for missing results, broken milestone links and dependent journeys.
- The Rust API integration suite passed. The SQLite suite passed all 132 tests, including authorization, filtering and pagination of grade corrections.
- The long-running grading replay resumed after a verification session expired. The independent read now renews once on an expired token. The replay did not resubmit the saved marks.

## Original migration run on 15 December 2026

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
- Browser checks used loopback Flutter, Svelte and Rust fixtures. Controller and widget tests used isolated transports for deterministic conflicts, retries and changes to protected records. SQLite tests exercised backend behavior separately. These were the original review criteria. The seeded workflow review above adds the current acceptance requirements.
- Production hosting, external delivery and deployment were outside this migration. See [Run the Staff app](../README.md#run-the-staff-app) to reproduce the local setup.

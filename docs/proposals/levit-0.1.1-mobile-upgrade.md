# Levit 0.1.1 upgrade for Guardian and Teacher

12 December 2026 · Implementation based on `517b5cc` · Flutter 3.44.9 · Dart 3.12.2

**Both apps now use Levit 0.1.1.** The upgrade includes fixes for five regressions reproduced on both versions. A route change replaces the controller when the target record changes. Rebuilding the same route preserves the current selection and edits.

## Implementation on the mobile branch

The lockfile changes only the nine Levit packages. The analyzer plugin resolves separately. See the regression tests for [Guardian](../../apps/guardian/test/levit_route_regression_test.dart), [Teacher](../../apps/teacher/test/levit_route_regression_test.dart) and [shared messaging](../../packages/edaya_shared/test/levit_route_regression_test.dart).

- Guardian binds its [child client factory](../../apps/guardian/lib/features/context/child_workspace.dart) to the workspace revision, including when a child is reselected. The [child picker](../../apps/guardian/lib/features/context/child_picker.dart) gives each school a keyed controller so retries stay local. [Period reads and page appends](../../apps/guardian/lib/features/scolarite/period_results_controller.dart) have independent status values. A failed append preserves loaded marks unless access was denied. Subject, focused mark and session inputs also participate in scope replacement.
- Teacher captures the register and client before waiting for writes and verifies ownership after each step. [Session teardown](../../apps/teacher/lib/features/session/live_session_controller.dart) drains accepted local logbook saves. The class picker and [home registers](../../apps/teacher/lib/features/home/home_registers_controller.dart) own their asynchronous work. The register refreshes at school midnight and on resume. Agenda is lazy, and feedback loads share one task ID per controller.
- Both apps observe [conversation refresh and reply state](../../packages/edaya_shared/lib/src/features/messaging/conversation_widgets.dart) independently. Input and send stay disabled together until the reply completes. Sensitive authentication, messaging and pupil data are marked at construction. The inspection tests exercise local attachment with no relay, redaction and removal of closed route state.
- The [current mobile guidance](../../spec/levit/LLM.txt) covers route arguments, deferred reads, task identity, inspection and cleanup.

## Verification of the implementation

| Check | Result |
| --- | --- |
| `dart run melos run verify` with Flutter 3.44.9 and Ruby 3.3 | Passed. Includes workflow validation, three Levit plugin checks, 41 tooling tests, 472 workspace tests, both production-flag checks and 14 Apple release tests. |
| `dart run edaya_repo:repo ci integration guardian_v2` | 40 of 40 passed, including child isolation, school messaging and inbox detail. |
| `dart run edaya_repo:repo ci integration teacher_v2` | 35 of 35 passed, including attendance, daily submission, logbook and marks correction. |
| Offline demos on the iPhone 16 Pro simulator, iOS 18.5 | [Guardian](../../apps/guardian/integration_test/offline_demo_test.dart) and [Teacher](../../apps/teacher/integration_test/offline_demo_test.dart) both passed the open, save and exit flow. |
| Local inspection relay | Both demo roles connected to an isolated Levit MCP WebSocket relay. The relay received a public marker, excluded the private markers and disconnected on exit. The [workspace tests](../../packages/edaya_shared/test/levit_inspection_test.dart) use local monitoring without a relay. |

Both integration suites matched the verified mobile source fingerprint. The disposable backend was based on `eaedd052e7126802a6c8fae7aa1b1aad11de8200`. After connection resets during setup, the temporary copy uploaded profile photos one at a time instead of eight at once. The fixture data, application, assertions and test timeouts stayed unchanged. Each app ran against its own fresh local school.

The Android emulator had no installed system image. Android device validation and signed store builds remain release checks.

## Original investigation

The trial used temporary copies of revision `ec389fa`, the prepared API bindings and published packages. Both apps started on 0.1.0. All findings, proposed actions and test results below describe that baseline. See [implementation verification](#verification-of-the-implementation) for current results.

## Five reproduced gaps

The [Levit 0.1.1 Flutter guide](https://github.com/softilab/levit/blob/levit_flutter-v0.1.1/skills/levit/SKILL.md) starts with the lifetime of each piece of state. A Flutter route can remain mounted while its inputs change. [LScopedView](https://github.com/softilab/levit/blob/levit_flutter-v0.1.1/packages/core/levit_flutter_core/lib/src/scoped_view.dart) uses `args` to decide when to replace its child scope. Its automatic watcher sees synchronous reads in `buildView`. A later builder or a child widget needs its own observation boundary.

| Priority and surface | What the test established | Smallest change tested successfully |
| --- | --- | --- |
| 1 · Shared conversation | Navigating from thread A to B updated the widget ID, but the controller stayed on A. The reply action takes its destination from that controller. | Include `conversationId` in [ConversationPage](../../packages/edaya_shared/lib/src/features/messaging/conversation_widgets.dart#L251) scope arguments. Assert A closes, B is fetched and only B's subject is shown. |
| 1 · Teacher attendance | For the same class, changing `?date=2026-12-01` to `?date=2026-12-02` gave the page the new date while the controller still held December 1. The [router](../../apps/teacher/lib/app/router.dart#L187) keys the page by class alone. | Give [DailyAttendancePage](../../apps/teacher/lib/features/classes/daily_attendance_page.dart#L410) the arguments `[classId, initialDate]`. Check the draft ID and request date with pending writes before release. |
| 1 · Guardian results | Going from `/scolarite/notes?period=t1` to `?period=t2` on the same path changed the page input. The selected period remained `t1`. | Give [ResultsPage](../../apps/guardian/lib/features/scolarite/results_page.dart#L20) the arguments `[period]`. Leave the child workspace mounted. A rebuild with unchanged arguments must preserve a local dropdown choice. |
| 1 · Shared reply | While a fake reply was pending, `sending` was true but the text field was still editable. The success handler clears the field, so edits made during the wait could be lost. | Put a focused `LWatch` around the [reply composer](../../packages/edaya_shared/lib/src/features/messaging/conversation_widgets.dart#L388). Disable input and send together until completion. |
| 1 · Shared refresh | With an existing thread loaded, a delayed refresh followed by a 503 changed controller state without showing progress or the error. | Read `busy` and `error` synchronously in [buildView](../../packages/edaya_shared/lib/src/features/messaging/conversation_widgets.dart#L264), before `LayoutBuilder`. A focused watcher inside the deferred builder is another option. |

Guardian and Teacher tests used their app routers with local fixtures. Teacher used an offline client to isolate the register date. Messaging used the shared page in a small GoRouter harness with a fake transport. Both [Guardian](../../apps/guardian/lib/app/router.dart#L313) and [Teacher](../../apps/teacher/lib/app/router.dart#L364) construct that page. The tests establish stale state and missing rebuilds. They did not send a message to a real recipient or submit attendance for a real class.

The tested change follows this pattern for constructor inputs that determine ownership.

```dart
// Inside ConversationPage, which extends LScopedView<ConversationController>
@override
List<Object?> get args => [conversationId];
```

Use stable input values. Keep theme, presentation tabs and local edits out of the argument list unless changing them should discard the owner. Apply the same test to [subject grades](../../apps/guardian/lib/features/scolarite/subject_grades_page.dart#L11) with period, subject and focused mark, [Guardian session detail](../../apps/guardian/lib/features/calendar/session_detail_page.dart#L215) with session ID, and teacher record sheets. These were follow-up cases identified during the trial.

## Baseline at the trial revision

Both entry points initialize Flutter and Levit before mounting [DemoHost](../../packages/edaya_shared/lib/src/demo/demo_host.dart#L15). The mode owns the session, clients, push service and router. The authenticated shells use user identity as a scope argument. Guardian keys the child subtree by selection. Teacher shares calendar and other services across workspace pages and keys its [marks pane](../../apps/teacher/lib/features/evaluations/teacher_gradebook_page.dart#L193) by assignment and assessment. Preserve these boundaries.

[Mode replacement](../../packages/edaya_shared/lib/src/demo/demo_host.dart#L147) unmounts the old navigator and awaits lifecycle closure before switching storage. [WorkspaceContext](../../packages/edaya_shared/lib/src/access/workspace_context.dart#L6) invalidates pending work even after A → B → A. [Settings](../../packages/edaya_shared/lib/src/features/settings/app_settings_controller.dart#L96) uses ordered writes, cancellation checks and batched publication. These are good local examples to reuse.

| Source signal | Guardian | Teacher | Shared |
| --- | ---: | ---: | ---: |
| Direct `LevitController` subclasses | 26 | 25 | 17 |
| `LScopedView` subclasses | 30 | 33 | 9 |
| `ScopedEditorState` subclasses | 3 | 15 | 6 |
| `.asReadable` uses | 125 | 124 | 82 |
| `lxComputed(...)` calls | 0 | 0 | 1 |
| Direct `Levit.find*` calls or raw `showDialog` / `showModalBottomSheet` calls | 0 | 0 | 0 |

These are text counts across tracked Dart files under the three `lib/` trees, excluding localization directories, `.g.dart` files and comments. They include mock and older code. The routed home screens use [DashboardController](../../apps/guardian/lib/features/home/home_page.dart#L58) and [WorkspaceHome](../../apps/teacher/lib/features/home/home_page.dart#L7). Prioritize those paths over older home controllers.

## Architectural findings from the trial

The items below come from source review. They describe risks and improvements beyond the five reproduced cases.

### Guardian

1. **Keep workspace checks when fixing request headers.** [ChildWorkspace](../../apps/guardian/lib/features/context/child_workspace.dart#L65) shadows the [shared client factory](../../packages/edaya_shared/lib/src/access/school_client.dart#L65). It freezes school, actor and year but omits the shared revision check, guarded transport and demo document callback. Reuse a guarded factory bound to the child scope. Test delayed success and failure through child A → B → A, year changes and sign-out. Verify that documents still open for the active demo child.
2. **Move choice loading out of rendering.** [ChildPicker](../../apps/guardian/lib/features/context/child_picker.dart#L214) prunes a map and starts network reads via `putIfAbsent` in a watch callback. Give the picker a scoped controller with explicit load, retry and select actions. An owned `lxAsyncMap` keyed by account, school and actor fits independent school reads. Keep one failure isolated to its school. The picker must survive an intentional child switch.
3. **Make results and cancellation explicit.** [PeriodResultsController](../../apps/guardian/lib/features/scolarite/period_results_controller.dart#L22) coordinates nullable results, four flags and a generation. Use separate `LxStatus` values for the initial read and pagination. Keep the current page on a transient append failure, clear it on identity change or denied access, and preserve focused-mark merging and legacy fallback. [Fee detail](../../apps/guardian/lib/features/fees/fee_detail_controller.dart#L36) catches cancellation in a broad error branch. Check cancellation and identity before publishing failures as well as successes.

### Teacher

1. **Protect attendance and logbook writes through teardown.** [Lesson completion](../../apps/teacher/lib/features/session/live_session_controller.dart#L629) waits for drafts, replay and pending entries before acquiring its client. A workspace switch during those waits could change the client. Capture the operation's identity and client before the first wait and recheck after each external step. [Logbook edits](../../apps/teacher/lib/features/session/logbook_page.dart#L103) start unawaited persistence. The controller awaits its [write chain](../../apps/teacher/lib/features/session/live_session_controller.dart#L959) during load but does not explicitly await it during teardown. Drain pending local writes in `onBeforeClose`, delegate to the superclass and surface persistence failures. Preserve the existing attendance queue, version checks, outbox identity and idempotency keys. Never automatically repeat a non-idempotent write whose outcome is unknown.
2. **Give home and picker operations a controller.** [WorkspaceHome](../../apps/teacher/lib/features/home/workspace_home.dart#L58) schedules a midnight timer, mutates a cache key and starts register reads from its build path. [ClassContextPicker](../../apps/teacher/lib/app/workspace_navigation.dart#L244) coordinates profile and assignment changes in widget state. Move these workflows to scoped owners. Keep navigation and presentation in Flutter. Start the [calendar](../../apps/teacher/lib/features/calendar/calendar_page.dart#L131) on first demand via controller lifecycle or an explicit activation action. Preserve lazy loading so home retains its day-only preview.
3. **Make supersession work as intended.** [Family feedback](../../apps/teacher/lib/features/evaluations/family_feedback_controller.dart#L86) calls `runLatestOrNull('load:$generation', ...)`. Every generation has a different task ID. Its guards suppress stale publication, but the engine cannot supersede the previous load by ID. Use one stable key per owner, retain same-selection deduplication and guard late failures. Test rapid assignment changes and closing during a delayed request.

### Shared patterns

- **Separate UI state from workflow state.** [ScopedEditorState](../../packages/edaya_shared/lib/src/ui/scoped_editor.dart#L29) already owns a child scope and captures workspace validity. Keep focus, text editing, layout, gestures and drawing in Flutter. Move business operations into typed owners where the generic draft currently leaves them inside widgets. A blanket conversion of stateful widgets would also remove legitimate Flutter lifecycle code.
- **Compute meaningful projections.** Start with the [marks completion count](../../apps/teacher/lib/features/evaluations/live_marks_controller.dart#L438) and [Guardian calendar day lists](../../apps/guardian/lib/features/calendar/calendar_controller.dart#L123). Use `lxComputed` for repeated filtering and sorting, then observe only the affected rows or totals. Batch related publications. Keep simple getters and existing domain states such as empty, partial results and offline conflicts. Measure request counts and row rebuilds before expanding this work.
- **Test scope shutdown explicitly.** Retain real `LevitTestScope` registrations and awaited teardown. [Guardian paging tests](../../apps/guardian/test/period_results_paging_test.dart#L23) currently construct a controller and call initialization manually. Add lifecycle coverage without starting the load twice. In widget harnesses, unmount first and use `closeScopeLifecycleInTest` for a supplied lifecycle. Exercise slow teardown, return from background and failed cleanup.

## Original upgrade sequence and release checks

### 1. Upgrade dependencies in one review

The [Flutter kit](https://pub.dev/packages/levit_flutter/versions/0.1.1/changelog) pulls in the coordinated runtime. The [Dart core compatibility change](https://pub.dev/packages/levit_dart_core/versions/0.1.1/changelog) adds an optional `isSensitive` parameter to custom implementations of `lxComputed`, `lxAsyncComputed`, `lxStream` and `lxFuture`. No affected override or custom `LevitRef` implementation was found. No application Dart edits were needed to run the existing suite.

The [reactive changes](https://pub.dev/packages/levit_reactive/versions/0.1.1/changelog) include `lxVarNullable`, earlier application of diagnostic metadata and corrected initial observation of `LxMap.from`. The [scope changes](https://pub.dev/packages/levit_scope/versions/0.1.1/changelog) cover alias deletion notifications. Existing nullable `LxVar` declarations remain valid. The reviewed app code does not use `bindExisting` aliases.

| Files | Planned change |
| --- | --- |
| [Workspace manifest](../../pubspec.yaml#L17) | Move the exact `levit_mcp` pin from `0.1.0` to `0.1.1`. |
| [Guardian](../../apps/guardian/pubspec.yaml#L25) and [Teacher](../../apps/teacher/pubspec.yaml#L30) | Raise `levit_flutter` and dev dependency `levit_devtools` to `^0.1.1`. Current caret ranges already permit the patch. Raising the minimum documents the tested version. |
| [Shared](../../packages/edaya_shared/pubspec.yaml#L20) | Raise `levit_flutter`, `levit_monitor` and `levit_devtools` to `^0.1.1`. Leave auth and generated API packages independent of Levit. |
| [Analyzer](../../analysis_options.yaml#L12) | Raise the separately resolved `levit_lints` plugin to `^0.1.1`. Keep all [ten rules](https://pub.dev/packages/levit_lints/versions/0.1.1/changelog) and the [activation probe](../../tooling/repo/bin/levit_check.dart#L5). |
| [Lockfile](../../pubspec.lock) | Run `flutter pub get` from the mobile root. Expect changes to `levit_flutter`, `levit_devtools`, `levit_monitor`, `levit_mcp`, `levit_dart`, `levit_dart_core`, `levit_flutter_core`, `levit_reactive` and `levit_scope`. |
| [Mobile guide](../../spec/levit/AGENTS.md), [short](../../spec/levit/LLM-Short.txt) and [long](../../spec/levit/LLM.txt) examples, [README](../../README.md#L5), [editor rules](../../.cursor/rules/levit.mdc#L22) | Update version references, show route arguments and deferred reads, and reconcile old advice to enable auto-linking manually or avoid all `StatefulWidget` uses. Keep `LevitFlutter.ensureInitialized()` for Flutter resource adapters. |

Roll back the manifests, plugin configuration and lockfile together if the dependency change regresses either app. Keep behavior changes independently reviewable.

### 2. Fix the five cases and harden ownership

Land the failing tests with their fixes. Start with shared conversation identity and reply state, then Guardian period and Teacher date. Repeat navigation A → B → A, hold the first response until B loads and verify stale failures cannot replace B. Confirm that the same route input preserves drafts and that a new date cannot inherit the previous register's writes. Follow with the guarded Guardian client and the Teacher write-drain work before broader refactoring.

### 3. Use the new inspection features deliberately

[Inspection](../../packages/edaya_shared/lib/levit_inspection.dart#L11) already requires a debug demo and detaches before live sign-in. Preserve that restriction. No production telemetry exposure was demonstrated. The reviewed sources use no explicit sensitivity annotations. Apply construction-time `isSensitive: true` to [login identifiers, OTPs, enrollment secrets and recovery codes](../../packages/edaya_shared/lib/src/features/auth/login_controller.dart#L53), [message data](../../packages/edaya_shared/lib/src/features/messaging/conversation_controller.dart#L27), pupil results and marks. Use static diagnostic names and `LevitTaskMetadata(sensitive: true)` for private task identifiers. The [0.1.1 guidance](https://github.com/softilab/levit/blob/levit_flutter-v0.1.1/docs/using/ADVANCED.md#8-runtime-observability--diagnostics) distinguishes an attribution label from observed cleanup registration.

Extend the [inspection tests](../../packages/edaya_shared/test/levit_inspection_test.dart#L15) with synthetic markers. Confirm absence from initial events, history and snapshots, check attachment separately from relay readiness, and verify route cleanup and detachment on exit. A missing cleanup observation alone does not prove a leak.

## Original trial validation record

| Isolated run | Result |
| --- | --- |
| 0.1.1 resolution | Nine Levit entries changed. No other locked package changed. |
| `dart run edaya_repo:levit_check` | Passed for Guardian, Teacher and shared, including the expected probe diagnostic for each. |
| `dart run melos run test --no-select` on 0.1.1 | 459 passed. Guardian 80, Teacher 121, shared 212, API 15, auth 25, integration tooling 6. |
| Five additional tests on original app source | All five failed on both 0.1.0 and 0.1.1 with the same symptoms. The separate test-only patch adds `test/levit_route_regression_test.dart` to each of the three Flutter packages. |
| Trial fixes and new tests on 0.1.1 | 464 passed. The trial changed only the three scoped views and messaging observation points. Targeted analysis also reported existing brace-style informational diagnostics. |
| `dart run melos run verify` | Stopped in workflow validation. Pinned actionlint 1.7.12 rejected `queue: max` in [deploy_live.yml](../../.github/workflows/deploy_live.yml#L12) and [deploy_testing.yml](../../.github/workflows/deploy_testing.yml#L12). Both files were unchanged. Resolve the validator mismatch separately and preserve release ordering. |

The original trial excluded device journeys, live relay inspection and store builds. Release checks include the [isolated journeys](../reference/integration-testing.md) for `guardian_v2` and `teacher_v2`, the [Guardian](../../apps/guardian/integration_test/offline_demo_test.dart) and [Teacher](../../apps/teacher/integration_test/offline_demo_test.dart) offline demos, deep links, returning from background, changes of user and school, delayed replies, offline replay, unsaved marks and attendance.

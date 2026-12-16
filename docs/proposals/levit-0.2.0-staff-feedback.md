# Levit 0.2.0 feedback from the EDAYA Staff migration

**For the Levit maintainers · 15 December 2026 · Flutter Web application, Flutter widget and Dart tests**

We would keep Levit for Staff. The biggest benefit was being able to give a workspace, a feature, and an editor different lifetimes, each with a clear owner. We could replace a profile when its identity changed while preserving the directory underneath. This worked across [143 route milestones](../../apps/staff/tracker/README.md) without a Staff class directly extending `StatefulWidget`.

We overstated several limitations in our initial feedback. **Please fix two examples first.** One silently registers a controller under `void`. The other promises the wrong return type. The most useful API improvements for us would be a way to await overlay removal and a way to mark async map tasks sensitive. Both could preserve existing behavior by default. We found no evidence of a general failure of task cancellation or scope disposal.

[Proposed corrections and a stronger upstream test](levit-0.2.0/skill-examples.patch) · [Nine standalone observations](levit-0.2.0/staff-observations.patch) · [Reproduction instructions](#reproducing-the-review)

## Reassessment of the original requests

| Earlier request | Verdict for 0.2.0 | Recommended action |
| --- | --- | --- |
| Lifecycle-safe async publication | Substantial support exists. Staff publishes inside task callbacks. | Teach the guarded return pattern and the engine callbacks. Keep workspace checks in Staff. |
| Transition-aware dialog and sheet disposal | Confirmed convenience gap. Both helpers return before removal. | Document the two completion points and consider opt-in waiting. |
| A reactive resource with refresh, retry, retention and invalidation | Already covered for many reads. We missed `lxAsyncMap` and `lxAsyncComputed`. | Reuse existing types. Add a way to pass sensitive task metadata. |
| Deferred builder diagnostics | Staff controls the watch boundary. A targeted diagnostic is missing. | Show a deferred read in the skill. Consider a narrow analyzer hint. |
| Scope leak assertions | Teardown helpers, diagnostics and before/after comparison exist. | Provide lifetime-specific test matchers if useful. Avoid promising general leak detection. |
| Pagination | Page-by-page navigation is demonstrated. Automatic append and merge policy is absent. | Add an append example before designing another primitive. |
| Shorter controller registration | `LScopedView.put` exists. Staff deliberately uses subclasses. | Keep both styles. Prioritize diagnosing accidental `put<void>`. |
| AI, MCP and DevTools investigation | Ownership, task history, cancellations and lifecycle differences are available. | Document evidence limits. Consider optional tracing for rebuilds and task origins. |

## Fix the release examples first

### 1. A registration can succeed under the wrong type

The [widget testing recipe](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/skills/levit/references/testing_and_lints.md#L53-L87) uses the first form below. We supplied the omitted counter controller and a page using `LView<CounterController>`. The analyzer accepted it, then the page failed with “controller not found” on the first build.

```dart
// Observed registration key on Dart 3.12.2 is void.
configure: (scope) => scope.put(CounterController.new),

// Both alternatives register CounterController.
configure: (scope) => scope.put<CounterController>(CounterController.new),
configure: (scope) {
  scope.put(CounterController.new);
},
```

[LScope.configure](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/core/levit_flutter_core/lib/src/scope.dart#L25-L38) accepts a `void` callback. Dart can use that context to infer `void` for the generic call in an expression body. [LevitScope.put](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/core/levit_scope/lib/src/core.dart#L431-L476) builds its lookup key from the inferred type. We confirmed the key through `scope.describe().registrations.single.type`. Replacing the constructor tear-off with `() => CounterController()` alone produced the same failure.

The [onboarding guide](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/docs/using/ONBOARDING.md#L339-L354) and [route scope example](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/core/levit_flutter_core/lib/src/route_scope.dart#L175-L185) use the same pattern. The [nested scope test](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/core/levit_flutter_core/test/scope/scope_test.dart#L349-L361) could pass because it checked the child's counter without resolving the parent. The patch fixes the examples and makes that test look up the parent from the child.

**Suggested diagnostic.** When a resolved Levit registration infers `void` and the factory returns a controller, suggest an explicit type or a block body. Test both constructor forms, an intentional interface registration, a typed registration and unrelated methods named `put`. Check the resolved types before suggesting a fix. Staff's explicit `scope.put<C>` registrations already avoid this issue.

### 2. The async map example fails analysis

The [tasks skill](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/skills/levit/references/tasks_and_loops.md#L49-L71) gives `reload` a `Future<Product>` return type. With a minimal product and API stub Dart reports `return_of_invalid_type`. [The implementation](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/kits/levit_dart/lib/src/utilities/async_map.dart#L696-L736) and [the advanced guide](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/docs/using/ADVANCED.md#L203) agree on these signatures.

```dart
Future<Product> ensureLoaded(String id) => items.fetch(id);
Future<void> reload(String id) => items.refresh(id);
```

The corrected snippet passed analysis. The mounted counter test passed with the explicit registration. Please extend the [documentation contract tests](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/kits/levit_flutter/test/documentation_contract_test.dart) to run the skill snippets with minimal fixtures. The registration problem shows why a real lookup and a tap matter even after analysis succeeds.

## Two API improvements with reproductions

### 3. Let callers wait until an overlay has left the tree

Staff lets a user change school year in a dialog. Confirming the choice replaces the workspace scope. During the exit animation the dialog still needs the previous workspace. Our [school picker](../../apps/staff/lib/app_shell/widgets/school_picker.dart#L12-L25) captures `ModalRoute.of<T>(dialogContext)!.completed` inside the builder, awaits the choice, then awaits removal before applying it. The [Staff regression](../../apps/staff/test/staff_test.dart#L474-L523) checks the workspace identity on both sides of the animation.

We reproduced this independently for [both helpers](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/kits/levit_flutter/lib/src/overlays.dart#L35-L128) with default Material transitions.

| Point in the test | Returned value | Overlay content | Route `completed` |
| --- | --- | --- | --- |
| After choosing 7 and pumping once | 7 | Still mounted | Pending |
| After the transition settles | 7 | Gone | Complete |

Both overlays resolved the same controller as the launcher. [LScope.capture](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/core/levit_flutter_core/lib/src/scope.dart#L140-L159) explicitly borrows the scope. [LRouteScope](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/core/levit_flutter_core/lib/src/route_scope.dart#L161-L173) follows route identity and visibility. [LevitScopeLifecycleController](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/core/levit_flutter_core/lib/src/scope_lifecycle.dart#L204-L223) drains its own generation. Neither gives the launcher a completion signal for a separate overlay that borrowed its scope. The existing [launcher unmount test](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/kits/levit_flutter/test/overlays_and_lifecycle_mixins_test.dart#L46-L89) keeps the owning `LScope` mounted.

**Request.** Add the timing distinction to the [overlay recipe](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/skills/levit/references/scopes_and_di.md#L34-L41). Consider an optional `awaitRemoval: true` for both helpers, preserving today's default result timing. Complete with the original value or `null` after the actual route finishes. Cover back, barrier dismissal, sheet drag, zero-duration transitions, nested navigators and removal before the first build. Avoid fixed delays. An unrelated logout can still dispose the owner first. A waiting option should never keep an obsolete workspace alive.

### 4. Let an async map mark its tasks sensitive

The [monitoring skill](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/skills/levit/references/monitoring_setup.md#L60-L63) recommends `LevitTaskMetadata(sensitive: true)` for private operations. Staff uses [that policy](../../apps/staff/lib/services/staff_session.dart#L11) for direct reads. [The async map helper](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/kits/levit_dart/lib/src/utilities/async_map.dart#L958-L995) accepts policies and diagnostic naming, and [its entry state](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/kits/levit_dart/lib/src/utilities/async_map.dart#L94-L112) is sensitive. [Its engine submission](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/kits/levit_dart/lib/src/utilities/async_map.dart#L582-L599) has no task metadata argument from the caller.

We attached `LevitTaskTelemetry` to a local list using synthetic integers. Direct sensitive tasks emitted `taskSensitive: true`. Loads from a controller-owned map using the same engine omitted the flag. The [bridge](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/kits/levit_dart/lib/src/utilities/task_engine_models.dart#L755-L800) uses it to control task and owner identifiers. We tested metadata only. We saw no evidence of result payload disclosure.

**Request.** Allow an optional `LevitTaskMetadata` on the map and both owner helpers. Forward it to every producer submission, preserving current defaults. Test the initial fetch, refresh, retry and cancellation. Assert opaque identifiers when requested, and keep raw keys out of diagnostic labels. This would let us evaluate the map for private reads while maintaining our existing telemetry policy.

## What we would change in Staff

### 5. Separate finishing a task from publishing a result

Our [shared read controller](../../apps/staff/lib/common/controllers/read_controller.dart#L9-L55) uses `runLatestOrNull<void>` and writes view state inside the callback. Once a callback resumes from I/O, it can already have made a change before the engine handles its return. We verified that a superseded callback reached an unguarded statement while only its replacement passed `throwIfCancelled()`. In a separate test using `taskEngine.schedule` with `restart` and a loader that returned its result, only the replacement reached `onSuccess`.

| 0.2.0 API | Boundary it provides |
| --- | --- |
| [`runLatestOrNull`](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/kits/levit_dart/lib/src/mixins/tasks_mixin.dart#L175-L235) | Restarts keyed work and converts cancellation to `null`. A successful nullable result can be ambiguous. [`execution.outcome`](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/kits/levit_dart/lib/src/utilities/task_group.dart#L180-L231) distinguishes success, failure, cancellation and drop. |
| [`runGuardedAsync`](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/core/levit_dart_core/lib/src/controller.dart#L420-L451) | Suppresses a successful result after close. The probe confirmed a late error still reaches `onError` and propagates. |
| [`taskEngine.schedule` and `submit`](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/kits/levit_dart/lib/src/utilities/levit_task_engine.dart#L239-L338) | Already support `onSuccess`, `onError` and `onCancel`. The [engine checks cancellation](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/kits/levit_dart/lib/src/utilities/levit_task_engine.dart#L808-L855) before successful delivery. Exceptions in a success observer are isolated, so fallible business operations belong outside that callback. |
| [`LevitReactiveTasksMixin`](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/kits/levit_dart/lib/src/mixins/tasks_mixin.dart#L411-L445) | Exposes task status, activity and progress. Staff already uses it for [verification](../../apps/staff/lib/features/account_security/verification_controller.dart#L44-L85). |

We would return typed results from replaceable reads, forward [`task.cancelled`](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/kits/levit_dart/lib/src/utilities/task_engine_models.dart#L298-L325) to capable transports, and check cancellation after I/O and on expected transport failures. Our [shell](../../apps/staff/lib/app_shell/shell_data_controller.dart#L41-L69) already forwards the signal. The shared `read()` signature omits it. [Levit's catalog example](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/kits/levit_flutter/example/lib/catalog_sync.dart#L27-L82) shows the revision, debounce, cancellation and publication sequence. Please link it directly from the [task guidance](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/skills/levit/references/tasks_and_loops.md#L39-L47).

**What stays in Staff.** A user can be admitted twice to the same school. The [earlier response must be ignored](../../apps/staff/test/staff_test.dart#L265-L289) even when a controller still exists. Check current workspace, query revision and authorization before applying success, failure or pending-state changes. Preserve submission idempotency and recovery rules. A cancelled request cannot roll back an accepted server write.

**What we can simplify.** [`isClosed` already includes `isClosing`](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/core/levit_dart_core/lib/src/controller.dart#L78-L95). Checks of both on the same controller, as in [the shell](../../apps/staff/lib/app_shell/shell_data_controller.dart#L75-L83), are redundant. A check of an enclosing scope or another owner has a different meaning. We withdraw the earlier high-priority request for a general publication API.

### 6. Reuse query state and keep list policy explicit

[`lxAsyncComputed`](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/core/levit_reactive/lib/src/computed.dart#L846-L885) checks execution identity, closure and cancellation before publishing either a value or an error. For keyed loads, [`lxAsyncMap`](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/kits/levit_dart/lib/src/utilities/async_map.dart#L958-L995) owns its entries and can reuse the controller's task engine. It supports freshness, retry policy, bounded inactive retention, [invalidation and eviction](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/kits/levit_dart/lib/src/utilities/async_map.dart#L774-L820). The [entry status](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/kits/levit_dart/lib/src/utilities/async_map.dart#L372-L381) works directly with [`LStatusBuilder`](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/core/levit_flutter_core/lib/src/builder.dart#L212-L239) using the kit and its `utilities.dart` import.

The query probe fetched 7, joined two refresh requests, retained 7 through waiting and failure, and closed the entry on owner teardown. This covers much of our proposed `lxResource`. A same-key refresh joins pending work. A replaceable search may need restart semantics. Staff should first try the map on one read where retention is appropriate, with an owner bounded by the workspace. Never carry previous private rows into a different admission or permission set.

The [async catalog](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/examples/async_catalog/lib/catalog.dart#L76-L148) demonstrates search plus numbered pages, refresh and rollback. Staff [appends rows](../../apps/staff/lib/common/controllers/paged_records_controller.dart#L12-L63) and [rejects non-advancing pages](../../apps/staff/lib/common/directory/directory_controller.dart#L193-L234). Server offset and displayed row count diverge after deduplication. A [Staff widget test](../../apps/staff/test/staff_test.dart#L525-L581) changes the query while a continuation is pending.

**Request.** Add a second catalog example with append, duplicate IDs, a stale response after query change, a failed continuation that preserves rows, and retry at the same cursor. Keep key extraction, merge behavior and end-of-list rules configurable in the example. We would defer a generic pagination API until several applications share those choices.

### 7. Put the watch where the read happens

[Auto-watch wraps `buildView`](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/core/levit_flutter_core/lib/src/scoped_view.dart#L178-L202). [`LWatch` restores its tracking context](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/core/levit_flutter_core/lib/src/watch.dart#L218-L241) when that builder returns. In our test, two labels first read the same value inside a later `LayoutBuilder` callback. After incrementing and pumping once, the unwrapped label still showed 0. A sibling with a local `LWatch` showed 1. A later unrelated layout can mask this error.

Staff's [directory grid](../../apps/staff/lib/common/directory/directory_grid.dart#L27-L56) already reads values before returning `LayoutBuilder`. That works when the whole layout needs them. For a dynamic leaf, use an inner `LWatch` or an explicit builder at that leaf. We would review deferred reads individually. Counting builder sites cannot establish how many are stale.

**Request.** Extend the [reactive skill](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/skills/levit/references/reactive_state.md#L36-L54) with both fixes and a widget test that changes only the reactive source. The [ten registered lints](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/tools/levit_lints/lib/main.dart#L45-L57) include redundant outer watches and unscoped overlays. A useful additional hint could target a direct reactive read in a known deferred builder. Exclude nested watchers, event callbacks, captured values and intentional untracked reads.

### 8. Keep the explicit registration path

The [skill recommends `LScopedView.put`](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/skills/levit/SKILL.md#L51-L69). The [factory](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/core/levit_flutter_core/lib/src/scoped_view.dart#L97-L129) takes a zero-argument constructor and a widget builder. It suits a simple owner. Staff chose the subclass hook for parent injection, multiple registrations or aliases. The [shell](../../apps/staff/lib/app_shell/app_shell_page.dart#L52-L70) owns two controllers, the [directory](../../apps/staff/lib/common/directory/directory_page.dart#L13-L25) registers a concrete controller and a borrowed alias, and [profile identity](../../apps/staff/lib/common/profile/profile_panel.dart#L11-L22) is carried in `args`.

We would keep these patterns. A short comparison of `.put`, `configure` and `onConfigureScope` with parent lookup would help teams much more than another required base class.

## What the inspection tools already answer

### 9. Make lifetime expectations testable

The [Flutter testing kit](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/kits/levit_flutter/lib/levit_testing.dart#L30-L82) supports isolated ownership, unmount and awaited cleanup. [`LevitTestScope.track`, `settle` and `close`](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/core/levit_dart_core/lib/levit_testing.dart#L141-L193) expose tracked failures. [`scope.describe()`](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/core/levit_scope/lib/src/core.dart#L963-L1005) lists children, registrations, owned instances and pending initialization. The [monitor comparison](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/core/levit_monitor/lib/src/comparison.dart#L139-L179) and [DevTools comparison view](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/tools/levit_devtools/levit_devtools_extension/lib/src/views/comparison_view.dart#L19-L47) already cover the before/after workflow we requested.

**Suggested test recipe.** Open a profile, record its controller and the shared directory, close the profile, await cleanup, and repeat. Assert that each profile controller is disposed, the original directory is still alive, and its listener count returns to baseline where observable. A matcher could report the unexpected owner and pending work by ID. This would be more useful than a universal `assertNoLeaksSince`. Snapshot retention, late attachment and pruning limit what a comparison proves about memory.

### 10. Preserve the distinction between evidence and causality

The [MCP server](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/tools/levit_mcp/lib/src/mcp_tools.dart#L24-L50) and [investigation skill](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/skills/levit/references/monitoring_and_mcp.md#L30-L121) already cover most of the earlier AI tooling requests. The workflow we would use on Staff is below.

| Question | Evidence available now | Remaining uncertainty |
| --- | --- | --- |
| Who owns or observes this value? | `inspect_scope_tree`, `inspect_dependencies` and `inspect_reactive_graph`. Compare instance IDs and direct cleanup registration. | Attribution alone cannot establish who will dispose an indirectly owned value. |
| Which request was cancelled or retried? | `inspect_task_tree` followed by `inspect_task_execution` for that execution ID. Check attempt, outcome and cancellation reason. | Shared task names, truncated history or missing telemetry can hide the initiating interaction. |
| What survived navigation? | Pin a connected session, capture a baseline, navigate and await teardown, then `compare_snapshot`. Repeat and clear your own baseline. | Added and removed IDs can cancel out in totals. Retained records cannot prove a heap leak. |
| Why did a widget rebuild? | Compare `query_timeline` writes with subscriptions. [`LWatch` reports listener identity](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/core/levit_flutter_core/lib/src/watch.dart#L355-L366) and can [log labeled builds](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/core/levit_flutter_core/lib/src/watch.dart#L203-L209). | A write can be coalesced, and a parent can independently rebuild the child. |

**Optional future work.** In debug mode, distinguish a watch invalidation from an executed build. Let developers supply an opaque interaction ID for task submission. Show unknown causes explicitly, support multiple writes per frame, and avoid exposing payloads or private identifiers. We would prioritize the skill corrections and overlay and metadata options above this work.

## Reproducing the review

We inspected [the coordinated 0.2.0 release](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/skills/levit/SKILL.md), commit `befdd2dffa8b95da5694b165d8356f9366ec75ab`. All eleven package release tags resolve to it. The `lib/` trees of all nine [locked Levit packages](../../pubspec.lock#L839-L910) matched the corresponding release libraries byte for byte. We reviewed the [Levit skill and its references](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/skills/levit/SKILL.md#L12-L29), and checked Staff's [ownership rules](../../apps/staff/spec.md#L48-L68) against its Dart code.

**Staff evidence.** A literal scan of `apps/staff/lib` found 162 `extends LScopedView<` and 162 `onConfigureScope` occurrences, 27 `runLatestOrNull`, 42 `runJoin`, 125 `task.isCancelled` and 93 `isClosed`. The earlier count of 11 applies specifically to `scope?.isClosing`. There were 61 `isClosing` occurrences overall. We found no `lxAsyncMap`, `lxAsyncComputed`, `LStatusBuilder` or explicit `LWatch` usages there. These are adoption indicators. They do not measure bugs, performance or the number of checks that can be removed.

**Replay.** Use a disposable copy of the tagged Levit tree with Flutter 3.44.9 and Dart 3.12.2. Set `PATCH_DIR` to the absolute directory containing the two accompanying patches. The first patch covers examples and one upstream test. The second adds observations of this release, including behaviors future versions might deliberately change. They require no EDAYA code, user data, database or MCP connection.

```sh
# From the root of the disposable Levit checkout
git apply --check "$PATCH_DIR/skill-examples.patch" "$PATCH_DIR/staff-observations.patch"
git apply "$PATCH_DIR/skill-examples.patch" "$PATCH_DIR/staff-observations.patch"
(
  cd packages/core/levit_flutter_core &&
  flutter pub get &&
  flutter test --no-pub test/scope/scope_test.dart
)
(
  cd packages/kits/levit_flutter &&
  flutter pub get &&
  dart analyze test/staff_observations_test.dart &&
  flutter test --no-pub test/staff_observations_test.dart
)
```

| Checks run for this review | Result |
| --- | --- |
| Tagged Dart kit async map tests and selected task conflict, structured task, drain and instrumentation suites | 27 + 42 passed |
| Tagged Flutter kit request ordering, overlays, teardown helper and documentation tests | 15 passed |
| Tagged async catalog including the mounted workflow | 5 passed |
| Tagged MCP [investigation workflows](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/tools/levit_mcp/test/src/investigation_workflows_test.dart) and [tool queries](https://github.com/SoftiLab/levit/blob/befdd2dffa8b95da5694b165d8356f9366ec75ab/packages/tools/levit_mcp/test/src/mcp_tools_query_and_filtering_test.dart) using synthetic sessions | 18 passed |
| Scoped widget tests with the example patch applied | 18 passed |
| Companion observations against the published kit and the tagged source | Same 9 passed in each environment |
| [Staff session, directory and picker tests](../../apps/staff/test/staff_test.dart) using fixtures | 24 passed |

The original skill snippets failed in separate focused reproductions as described above. The corrected versions passed their respective checks. The [Staff inspector](../../apps/staff/lib/main_inspect.dart#L11-L39) runs only in a dedicated debug fixture. This review did not capture a live Staff MCP session, measure performance or heap reachability, or rerun the seeded Rust journeys. Backend contract and migration verification issues are outside these framework findings.

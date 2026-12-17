# Staff Flutter application structure

This is the implementation contract for `apps/staff`. Read it before adding a route, tab, editor or smart widget. The [Staff shell](../../docs/specs/staff-shell-spec.md) defines navigation and return behavior. The [Admin design pack](../admin/design/README.md) defines presentation. The [Levit guide](../../spec/levit/AGENTS.md) defines lifetime and testing rules. Use Levit 0.2.0 and only the Rust backend.

## Where code lives

| Location under `lib/` | Responsibility |
| --- | --- |
| [main.dart](lib/main.dart) | Initialize Flutter and Levit, select path URLs and mount the root scope. Keep monitoring in [main_inspect.dart](lib/main_inspect.dart). |
| [app_shell/](lib/app_shell/) | Compose the app, gate access and mount a workspace for the admitted account, actor, school, year and grants. Host navigation and the school picker. |
| [services/](lib/services/) | Session admission, settings, browser storage and Rust client construction. Keep auth transport and generated clients independent of Flutter DI. |
| [router/](lib/router/) | Own GoRouter, route parsing, redirects, query codecs, validated return addresses and browser history. |
| [common/](lib/common/) | Share models, controllers and widgets with the same behavior across features. The directory and profile components live here. Keep a single feature's helpers next to that feature. |
| [features/](lib/features/) | Group each page or independently managed tab with its controller, feature models and local widgets. |

Each feature directory contains `<feature>_page.dart` and `<feature>_controller.dart`. Use [Dashboard](lib/features/dashboard/) for a standalone page, [Students](lib/features/students/) for a directory and [Onboarding](lib/features/onboarding/) for a multistep flow. Register each workspace address in [WorkspaceNavigation](lib/router/workspace_navigation.dart). Enable a menu entry when its page is wired. Enforce grants on direct entry and again on the affected resource or action.

## Scope ownership

Every reactive value belongs to one controller. Every controller belongs to one Levit scope. The widget tree determines how long each scope lives.

```text
LScope staff
  SettingsController, StaffSession, StaffRouter
  AdmissionGate
    Anonymous → LoginPage
      StaffLoginController, OtpDeliveryState
    Public invitation → InviteController [address]
    Support → SupportController [account]
    Account security → AccountSecurityController [verified account]
    Onboarding → OnboardingController [verified account and setup]
      School, structure and staff form controllers [active step]
    Ready → AppShellPage [workspace instance]
      AppShellController, ShellDataController, StaffMenuController
      AccountProfilePage [account query]
        Profile, notification or security controller [active tab]
      SchoolPicker [while the dialog is open]
        SchoolPickerController
      Active feature page
        DashboardController or one directory controller
        DirectoryGrid → GridController
        ProfilePanel [kind, record ID] → ProfileController
          Contacts → ContactsController
```

- [configureStaff](lib/app_shell/staff_app.dart) registers root dependencies once. A sign-out or new admission removes the workspace. A new admission to the same school still creates a new workspace instance.
- The root resolves only after session restoration. Keep support, invitations and direct account recovery available outside a school. Empty memberships require invitation guidance. A creation invitation or an incomplete linked owner enters setup. Resolve each draft with the verified user ID. Preserve both identifiers on equivalent provision retries. Reconcile changed uncertain requests against Rust membership before replacing a command. The router owns the step URL and clamps it to reached progress.
- The workspace shares a single scoped supplement and validated staff profile across navigation, directories and account settings. Pause message checks while hidden. A change of effective grants invalidates the workspace. Keep account panels inset over their original route and guard unsaved edits before changing tabs or leaving the workspace.
- [AppShellController](lib/app_shell/app_shell_controller.dart) owns navigation decisions and the account's pin preference. An unopened, unauthorized or unknown destination cannot mount a feature controller or start its requests. The school picker previews a school and year. Apply triggers fresh admission and grant validation.
- [StaffMenuController](lib/app_shell/staff_menu_controller.dart) shares one workspace scope across the sidebar, icon rail and drawer. It owns the editing and focus handles, scroll position, local query and folded sections. Derive results from the shell’s currently authorized links and localized labels. Store only folded module names under the account’s browser preference. Clear search on navigation or drawer dismissal. Delegate opening a destination to the shell for current grant and class checks.
- A page owns its controller using `LScopedView<C>`. For a single zero-argument factory, `LScopedView<C>.put` is sufficient. Use `onConfigureScope` for parent injection, aliases or multiple controllers. In a callback returning `void`, write `scope.put<C>(() => ...)` or `scope.lazyPut<C>(() => ...)` with the registration type explicit. An expression-bodied callback can otherwise infer a `void` key. Resolve parents with `scope.find<T>()`. Borrow a parent with `LView<T>` or `context.levit.find<T>()`. A child never closes an ancestor's dependency.
- Give a smart widget its own scoped controller when it owns a request, input, subscription or independently resettable interaction. Put its identity inputs in `args`. A simple label, row or button can use the parent view's values and callbacks. Use `showLevitDialog` or `showLevitModalBottomSheet` for scope inheritance.
- Keep independent tabs in separate child scopes. Put shared state in their nearest common parent. Preserve a tab's scope only while the route contract requires its state to survive.
- Build every Staff view with Levit widgets. Do not introduce `StatefulWidget`, `StatefulBuilder`, `setState`, widget-owned notifiers, standalone reactive globals or a second state framework. Flutter and design pack controls remain rendering dependencies.

## Separate behavior from rendering

Controllers decide what is available and what happens next. They own validation, permissions, data projection, async work, query changes, selection, focus, timers and action outcomes. Use private `LxVar` or Levit collections, read-only getters or `LxReadable`, `lxComputed` for derived values and `LxStatus` for loading, success and failure. Expose actions instead of setters on public mutable cells. Use stable wrappers. Mark personal data, URLs, private projections and task metadata sensitive.

Views render values and forward gestures to actions. Keep layout, accessible labels, localization, theming and dialog presentation in the view. Never issue a request, write state, resolve access, construct a return URL or register a listener in a build method. Read reactive values synchronously in `buildView`. Capture values before a deferred builder or use a focused `LWatch` inside it. Use the Admin pack for layout, grids, search, typography and status. Show each fact once as labelled text. Use bounded dialogs for short tasks and routes for long workflows.

### Watch and dialog boundaries

- Keep record headers, portraits and tab controls mounted while a panel changes. Scope a draft to its record and editing mode. The [assessment book](lib/features/assessments/assessments_controller.dart) belongs to the class and effective term, and the detail belongs to its assessment. A bare link can still require a lookup in an earlier term.
- Observe route projections where they render. The [shell](lib/app_shell/app_shell_controller.dart) chooses the authorized page. Individual menu entries observe their own selection and count. In a register or grade sheet, read each student's draft inside that row and observe totals and save eligibility separately.
- A view's automatic watch ends when `buildView` returns. Read the [fee list limit](lib/features/fees/fees_page.dart) and [class column visibility and counts](lib/features/class_groups/class_groups_page.dart) before creating the `LayoutBuilder`. For independently changing content, watch the read inside the deferred builder. Event callbacks can read the current controller when invoked.
- Use [result](lib/common/widgets/read_result.dart) for a standard page read. Its `LStatusBuilder` observes the read-only status. Its success branch uses a local `LWatch` for additional state used by the content, such as an editor selection. Avoid an extra watch around the entire view.
- A scoped dialog borrows its launcher's scope. If acting on the answer can replace that owner, await [showStaffDialog](lib/common/widgets/scoped_dialog.dart). It waits for the route to leave the tree after pop, including a dismissed dialog. Recheck workspace and grant before applying the answer. Sign-out may have independently closed the owner. Never guess the transition duration with a timer.

The [directory page](lib/common/directory/directory_page.dart) registers the concrete feature controller once. `bindExisting` gives shared children a non-owning `DirectoryController` alias. The [toolbar](lib/common/directory/directory_toolbar.dart) passes its controller's editing field to `DeskSearchField`. The [grid controller](lib/common/directory/grid_controller.dart) owns the Syncfusion adapter. It updates rows from a reactive snapshot without retaining a build context. The [profile panel](lib/common/profile/profile_panel.dart) replaces its child scope when the kind or ID changes.

Bind each [directory](lib/common/directory/directory_controller.dart) to the class it opened with. Compare effective request fields before loading. View mode, card density, overlays and selection leave the request unchanged. Keep a fitting table in place during selection. Use `refresh()` to revalidate the same authorized records and loaded pages. Use `invalidate()` after a mutation that may remove or change records. Changing the query, workspace or access must clear incompatible data. See the [navigation regression tests](test/navigation_continuity_test.dart).

Follow the [Staff header contract](../../docs/specs/staff-shell-spec.md#2-collections). The shell owns the main title. Every collection uses [DeskCollectionToolbar](../../packages/edaya_web_design/lib/collection_toolbar.dart), including related collections inside profiles and class tabs. Supply only supported slots. Live search has no submit icon. Offer at most one secondary control, using a select, DeskQuickFilter toggle or anchored DeskFilterMenu labelled Filter. Show icon reset for non-default filters and preserve search. On the right group one insight, at most one primary action and a three-dot menu for remaining page and collection commands. Keep all filters outside this menu. Scope query, permissions, state and commands to the feature controller. For related lists, supply a section heading only when the surrounding tab does not identify the collection. A scoped controller owns any expansion state and provides both `expanded` and `onToggle`. Keep record, selection and form actions local to their targets.

## Choosing a read in Levit 0.2.0

| Situation | Controller contract |
| --- | --- |
| Replaceable private query | Extend [ReadController<T>](lib/common/controllers/read_controller.dart). Implement `Future<T> read(LevitTaskContext task)`. Return a non-null, validated result. The controller owns the sensitive loading, error and success state, including retry and session restoration. |
| A separate replaceable read in a custom controller | Use [latestRead](lib/common/controllers/latest_read.dart) with a stable operation name. It uses `runLatestOrNull` and sensitive task metadata. Here `null` means cancellation. Model a valid empty result explicitly. See the [school picker](lib/app_shell/widgets/school_picker_controller.dart). |
| One derived, read-only resource | Use a controller-owned `lxAsyncComputed` for a [school asset preview](lib/features/school_profile/assets/school_assets_controller.dart). Scope by asset identity, mark bytes sensitive, gate display on the current workspace and use explicit refresh for retry. |
| Public data keyed by locale | The [invitation controller](lib/features/invite/invite_controller.dart) uses `lxAsyncMap` for public terms, retaining at most two inactive entries. Start refresh in the controller and clear consent on a language or terms change. Only current `LxSuccess` can authorize acceptance. Retained data during a refresh or failure cannot authorize it. |
| Append to a visible list | Extend [PagedReadController](lib/common/controllers/paged_records_controller.dart). Implement `fetchPage`, `nextOffset`, `mergePage` and `canAppend`. Use `PagedRecordsController` for record pages and `DirectoryController` for directories. |

Never use a token, address, record ID or query text as a task or scope label. Levit 0.2.0's async map does not forward caller-supplied sensitive task metadata. Keep private records, claims, factors and acceptance state out of it.

Forward `task.cancelled` as `abortTrigger` to a supporting Rust client method, including `runQueryWithAbort`. For other transports, check `task.throwIfCancelled()` after waiting and before a subsequent request, writing to a draft or applying another effect. A transport may still finish or fail after cancellation. Keep replaceable result publication outside the task callback. Recheck the request revision, controller lifetime, enclosing scope, admission and applicable permissions before publishing. A second admission to the same school is a different workspace.

The first page and its continuation have distinct task IDs. Refresh cancels a pending append. Accept a continuation only while its original page is still current. Keep the previous rows and cursor on failure. Retry from the server offset even if duplicate removal changed the rendered count. Reject a non-advancing directory page. Publish merged rows and continuation status together with `Levit.batch`.

## Routes, tasks and disposal

1. Treat the route as the source for committed filters, sort, view and inspected identity. A directory owns its uncommitted search text and paging state. Typing replaces history after 250 ms. Enter and clearing apply immediately. Only a different normalized list query reloads the list. Opening a profile cancels pending search. Opening a linked guardian preserves the student directory, query and scroll position.
2. Check account, actor, school, year and grants before mounting private content. Use the workspace's bound Rust client. Validate returned identities. In 0.2.0 `isClosed` includes controller shutdown in progress. An enclosing scope or another owner can start closing separately, so retain those checks where relevant.
3. Start workers in `onInit` and call `super.onInit()`. Use `LxWorker.onChangeDistinct` when equal projections must not repeat work. Use `LevitTimeMixin` for polling and expiry. Use a named `debounce` for one pending retry, `startInterval` for ticks and `cancelTimer` when work ends early. Use `own` for focus, text, platform adapters and other disposable resources. Provide a disposer for unsupported types. Auto-linking covers reactives created during controller construction or initialization. Use owner helpers or `own` for late fields.
4. Let scopes dispose their registrations. Await superclass cleanup in lifecycle overrides. Never invoke another controller's lifecycle hooks or await disposal of a scope from a task that scope must drain. Use `runJoin` for identical submissions and `runQueued` for ordered writes. Preserve idempotency keys and never automatically repeat a non-idempotent write.

## Adding a feature

Start with the route and grant, then create the controller and page together. This is the registration pattern used by the dashboard.

```dart
class DashboardPage extends LScopedView<DashboardController> {
  const DashboardPage({super.key});

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<DashboardController>(
      () => DashboardController(scope.find<AppShellController>()),
    );
  }

  // Implement buildView with the shared page frame and controller actions.
}
```

For another directory, extend `DirectoryController` and implement `Future<DirectoryData> fetch(Json input, LevitTaskContext task)` with the generated Rust query. Extend `DirectoryPage<YourController>` and implement `createController`. Register the destination, its grant and its page in the shell. Keep exceptional behavior local to the feature.

### Verification

Test controllers in `LevitTestScope`. Track pending operations and await teardown. Cover [supersession, cancellation during disposal and retry at the original cursor](test/levit_reads_test.dart). In widget tests change only the reactive source and pump one frame. Check the rendered result before any navigation or resize. Exercise denied deep links, keyboard dismissal, dialog exit and repeated profile open/close. Check that the child is disposed and its borrowed parent survives. Unmount the tree and await `closeScopeLifecycleInTest` for widget-owned scopes.

Run [the Staff tests](README.md#run-the-staff-app) and `dart run melos run verify`. Rebuild Flutter Web and [replay the affected suites against isolated Rust demos](tool/live/README.md). Record page and redirect probes separately from persisted workflows and simulated failures in the [verification record](tracker/verification.md). Run both native offline mode-switch tests when changing shared ownership.

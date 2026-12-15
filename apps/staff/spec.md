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
      AppShellController, ShellDataController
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
- A page owns its controller using `LScopedView<C>`. Register it inside `scope.put<C>(() => ...)` or `scope.lazyPut<C>(() => ...)`. Inject parent dependencies with `scope.find<T>()`. Borrow a parent with `LView<T>` or `context.levit.find<T>()`. A child never closes an ancestor's dependency.
- Give a smart widget its own scoped controller when it owns a request, input, subscription or independently resettable interaction. Put its identity inputs in `args`. A simple label, row or button can use the parent view's values and callbacks. Use `showLevitDialog` or `showLevitModalBottomSheet` for scope inheritance.
- Keep independent tabs in separate child scopes. Put shared state in their nearest common parent. Preserve a tab's scope only while the route contract requires its state to survive.
- Build every Staff view with Levit widgets. Do not introduce `StatefulWidget`, `StatefulBuilder`, `setState`, widget-owned notifiers, standalone reactive globals or a second state framework. Flutter and design pack controls remain rendering dependencies.

## Separate behavior from rendering

Controllers decide what is available and what happens next. They own validation, permissions, data projection, async work, query changes, selection, focus, timers and action outcomes. Use private `LxVar` or Levit collections, read-only getters or `LxReadable`, `lxComputed` for derived values and `LxStatus` for loading, success and failure. Expose actions instead of setters on public mutable cells. Use stable wrappers. Mark personal data, URLs, private projections and task metadata sensitive.

Views render values and forward gestures to actions. Keep layout, accessible labels, localization, theming and dialog presentation in the view. Never issue a request, write state, resolve access, construct a return URL or register a listener in a build method. Read reactive values synchronously in `buildView`. Capture values before a deferred builder or use a focused `LWatch` inside it. Use the Admin pack for layout, grids, search, typography and status. Show each fact once as labelled text. Use bounded dialogs for short tasks and routes for long workflows.

The [directory page](lib/common/directory/directory_page.dart) registers the concrete feature controller once. `bindExisting` gives shared children a non-owning `DirectoryController` alias. The [toolbar](lib/common/directory/directory_toolbar.dart) passes its controller's editing field to `DeskSearchField`. The [grid controller](lib/common/directory/grid_controller.dart) owns the Syncfusion adapter. It updates rows from a reactive snapshot without retaining a build context. The [profile panel](lib/common/profile/profile_panel.dart) replaces its child scope when the kind or ID changes.

## Routes, tasks and disposal

1. Treat the route as the source for committed filters, sort, view and inspected identity. A directory owns its uncommitted search text and paging state. Typing replaces history after 250 ms. Enter and clearing apply immediately. Only a different normalized list query reloads the list. Opening a profile cancels pending search. Opening a linked guardian preserves the student directory, query and scroll position.
2. Check account, actor, school, year and grants before mounting private content. Use the workspace's bound Rust client. Validate returned identities. Ignore late successes and failures after scope closure, a newer request or a different workspace. Use `runLatestOrNull` for replaceable reads. Deduplicate continuations, reject stale pages and keep the last loaded rows on continuation failure.
3. Start workers in `onInit` and call `super.onInit()`. Use `LxWorker.onChangeDistinct` when equal projections must not repeat work. Use `LevitTimeMixin` for managed timing. Use `own` for focus, text, platform adapters and other disposable resources. Provide a disposer for unsupported types. Auto-linking covers reactives created during controller construction or initialization. Use owner helpers or `own` for late fields.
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

For another directory, extend `DirectoryController` and implement `fetch` with the generated Rust query. Extend `DirectoryPage<YourController>` and implement `createController`. Register the destination, its grant and its page in the shell. Keep exceptional behavior local to the feature.

Test controllers in `LevitTestScope` and await teardown. For widget tests unmount the tree and await `closeScopeLifecycleInTest`. Cover denied deep links, late responses, query changes, keyboard dismissal, owner replacement, and return without duplicate requests. Run [the Staff tests and isolated browser journey](README.md#run-the-staff-app) and `dart run melos run verify`. Run affected Rust journeys and both native offline mode-switch tests when changing shared ownership.

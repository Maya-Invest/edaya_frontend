import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';

import '../design/components/sheet_body.dart';
import 'class_picker.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'workspace_browser_history_stub.dart'
    if (dart.library.js_interop) 'workspace_browser_history_web.dart'
    as browser_history;

/// A mode owns its outstanding editor results and route guards. The weak
/// router association also supports isolated GoRouter widget harnesses.
class WorkspaceNavigation extends LevitController {
  static final _routers = Expando<WorkspaceNavigation>();
  static WorkspaceNavigation of(GoRouter router) =>
      _routers[router] ??= WorkspaceNavigation();
  void bind(GoRouter router) => _routers[router] = this;

  final exits = <LocalKey, bool Function()>{};
  final editors = <String, WorkspaceEditorRequest>{};
  Future<bool> Function()? change;
  int sequence = 0;

  @override
  Future<void> onBeforeClose() async {
    for (final request in editors.values) {
      if (!request.result.isCompleted) request.result.complete(null);
    }
    editors.clear();
    exits.clear();
    change = null;
    await super.onBeforeClose();
  }
}

Future<bool> prepareWorkspaceChange(BuildContext context) async =>
    await WorkspaceNavigation.of(GoRouter.of(context)).change?.call() ?? true;

/// Query-only browser history changes keep the same route, so onExit does not run.
Future<OnEnterResult> workspaceCanEnter(
  BuildContext context,
  GoRouterState current,
  GoRouterState next,
  GoRouter router,
) async {
  if (current.uri.path == '/evaluations' &&
      next.uri.path == '/evaluations' &&
      current.uri.queryParameters['assessment'] !=
          next.uri.queryParameters['assessment'] &&
      !(await WorkspaceNavigation.of(router).change?.call() ?? true)) {
    return const Block.stop();
  }
  return const Allow();
}

Future<bool> workspaceCanExit(BuildContext context, GoRouterState state) async {
  if (state.uri.path == '/evaluations' &&
      !await prepareWorkspaceChange(context)) {
    return false;
  }
  if (!context.mounted) return false;
  final key = state.matchedLocation.endsWith('/editor')
      ? _editorRequest(context, state)?.key
      : null;
  return WorkspaceNavigation.of(
        GoRouter.of(context),
      ).exits[key ?? state.pageKey]?.call() ??
      true;
}

/// Browser history changes must consult the same PopScopes as Fermer/Retour.
class WorkspaceExitGuard extends StatefulWidget {
  const WorkspaceExitGuard({super.key, required this.child});
  final Widget child;

  @override
  State<WorkspaceExitGuard> createState() => _WorkspaceExitGuardState();
}

class _WorkspaceExitGuardState extends State<WorkspaceExitGuard> {
  Map<LocalKey, bool Function()>? guards;
  LocalKey? pageKey;

  bool allowExit() {
    final route = ModalRoute.of(context);
    if (route?.popDisposition != RoutePopDisposition.doNotPop) return true;
    route!.onPopInvokedWithResult(false, null);
    return false;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final router = GoRouter.maybeOf(context);
    final settings = ModalRoute.of(context)?.settings;
    if (router != null && settings is Page && settings.key != null) {
      guards = WorkspaceNavigation.of(router).exits;
      pageKey = settings.key;
      guards![pageKey!] = allowExit;
    }
  }

  @override
  void dispose() {
    if (guards?[pageKey] == allowExit) guards?.remove(pageKey);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

Future<bool> _readyToPop(BuildContext context) async {
  final route = ModalRoute.of(context);
  if (route?.animation?.status != AnimationStatus.forward) return true;
  final ready = Completer<void>();
  void settled(AnimationStatus status) {
    if (status == AnimationStatus.completed ||
        status == AnimationStatus.dismissed) {
      route!.animation!.removeStatusListener(settled);
      ready.complete();
    }
  }

  route!.animation!.addStatusListener(settled);
  await ready.future;
  return context.mounted && route.isCurrent;
}

Future<void> backFromWorkspace(
  BuildContext context, {
  String fallback = '/home',
}) async {
  if (!await _readyToPop(context) || !context.mounted) return;
  if (!await prepareWorkspaceChange(context) || !context.mounted) return;
  final router = GoRouter.of(context);
  if (!router.canPop()) {
    Router.neglect(context, () => router.go(fallback));
    return;
  }
  final pushed =
      router.routerDelegate.currentConfiguration.lastOrNull
          is ImperativeRouteMatch;
  Router.neglect(context, () => router.pop());
  if (pushed && browser_history.canGoBack) unawaited(browser_history.goBack());
}

Future<void> closeWorkspaceSheet<T>(BuildContext context, [T? result]) async {
  final route = ModalRoute.of(context);
  final navigator = Navigator.of(context);
  if (!await _readyToPop(context) || !context.mounted) return;
  if (route == null || route.popDisposition != RoutePopDisposition.pop) {
    await navigator.maybePop(result);
    return;
  }
  final router = GoRouter.maybeOf(context);
  final routed = route.settings is Page && router != null;
  final pushed =
      routed &&
      router.routerDelegate.currentConfiguration.lastOrNull
          is ImperativeRouteMatch;
  if (routed) {
    final before = router.routerDelegate.currentConfiguration;
    Router.neglect(context, () => navigator.pop(result));
    // The router drops the sheet a moment later, with anything opened above
    // it meanwhile. Whoever waits for the close can then open the next page.
    for (
      var frame = 0;
      frame < 10 &&
          identical(before, router.routerDelegate.currentConfiguration);
      frame++
    ) {
      await WidgetsBinding.instance.endOfFrame;
    }
  } else {
    navigator.pop(result);
  }
  if (pushed && browser_history.canGoBack) {
    await browser_history.goBack();
    await WidgetsBinding.instance.endOfFrame;
  }
}

Future<void> chooseContext(BuildContext context) async {
  if (!await prepareWorkspaceChange(context) || !context.mounted) return;
  final uri = GoRouterState.of(context).uri;
  return context.push<void>(
    uri.replace(path: '${uri.path}/context').toString(),
  );
}

/// Full pages own their picker/editor routes so browser Back closes the sheet.
GoRoute workspaceRoute({
  required String path,
  required GoRouterWidgetBuilder builder,
  List<RouteBase> routes = const [],
}) => GoRoute(
  path: path,
  builder: (context, state) =>
      WorkspaceExitGuard(child: builder(context, state)),
  onExit: workspaceCanExit,
  routes: [
    GoRoute(
      path: 'context',
      onExit: workspaceCanExit,
      pageBuilder: (_, state) => RecordSheetPage(
        key: state.pageKey,
        title: systemL10n().classAndSubject,
        child: const ClassContextPicker(),
      ),
    ),
    GoRoute(
      path: 'editor',
      onExit: workspaceCanExit,
      // Transient editors return to their owning page after a hard reload.
      redirect: (context, state) => _editorRequest(context, state) != null
          ? null
          : state.uri
                .replace(
                  path: state.uri.path.substring(
                    0,
                    state.uri.path.lastIndexOf('/'),
                  ),
                  queryParameters: {...state.uri.queryParameters}
                    ..remove('edit'),
                )
                .toString(),
      pageBuilder: (context, state) {
        final request = _editorRequest(context, state);
        if (request == null) {
          return NoTransitionPage<void>(
            key: state.pageKey,
            child: const SizedBox.shrink(),
          );
        }
        return RecordSheetPage(
          key: request.key,
          title: request.title,
          wide: request.wide,
          fitContent: request.fitContent,
          child: request.child,
        );
      },
    ),
    ...routes,
  ],
);

class WorkspaceEditorRequest {
  WorkspaceEditorRequest({
    required this.title,
    required this.child,
    required this.key,
    this.wide = false,
    this.fitContent = false,
  });
  final bool wide, fitContent;
  final String title;
  final Widget child;
  final LocalKey key;
  final result = Completer<Object?>();
  Route<dynamic>? route;
  Object? selected;
  void bind(Route<dynamic>? current) {
    if (current == null || current == route) return;
    route = current;
    current.popped.then((value) {
      if (route == current && !result.isCompleted) {
        result.complete(selected ?? value);
      }
    });
  }
}

// Router refreshes can reconstruct a pushed match without its non-serializable
// extra. Keep only open editors, in their owning router and browser tab.
WorkspaceEditorRequest? _editorRequest(
  BuildContext context,
  GoRouterState state,
) => state.extra is WorkspaceEditorRequest
    ? state.extra! as WorkspaceEditorRequest
    : WorkspaceNavigation.of(
        GoRouter.of(context),
      ).editors[state.uri.queryParameters['edit']];

Future<T?> showWorkspaceEditor<T>({
  required BuildContext context,
  required String title,
  Uri? ownerUri,
  bool wide = false,
  bool fitContent = false,
  required Widget Function(BuildContext, ValueChanged<T?>) builder,
}) {
  final host = context.findAncestorStateOfType<_WorkspaceSheetState>();
  if (host != null)
    return host.edit(context, title, builder, fitContent: fitContent);
  if (GoRouter.maybeOf(context) case final router?) {
    final uri = ownerUri ?? GoRouterState.of(context).uri;
    final navigation = WorkspaceNavigation.of(router);
    final token = '${++navigation.sequence}';
    final entries = navigation.editors;
    late final WorkspaceEditorRequest request;
    request = WorkspaceEditorRequest(
      wide: wide,
      fitContent: fitContent,
      key: ValueKey('workspace-editor-$token'),
      title: title,
      child: LScope.capture(
        context,
        child: Builder(
          builder: (inner) {
            request.bind(ModalRoute.of(inner));
            return builder(inner, (value) {
              request.selected = value;
              closeWorkspaceSheet(inner, value);
            });
          },
        ),
      ),
    );
    entries[token] = request;
    unawaited(
      router
          .push<T>(
            uri
                .replace(
                  path: '${uri.path}/editor',
                  queryParameters: {...uri.queryParameters, 'edit': token},
                )
                .toString(),
            extra: request,
          )
          .then(
            (value) {
              if (request.route == null && !request.result.isCompleted) {
                request.result.complete(value);
              }
            },
            onError: (Object error, StackTrace stack) {
              if (!request.result.isCompleted) {
                request.result.completeError(error, stack);
              }
            },
          ),
    );
    return request.result.future
        .then((value) => value as T?)
        .whenComplete(() => entries.remove(token));
  }
  return showLevitModalBottomSheet<T>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    constraints: BoxConstraints(maxWidth: wide ? 960 : 640),
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
      ),
      child: MediaQuery.removeViewInsets(
        context: sheetContext,
        removeBottom: true,
        child: LScope.capture(
          context,
          child: WorkspaceSheet(
            fitContent: fitContent,
            title: title,
            child: Builder(
              builder: (inner) =>
                  builder(inner, (value) => Navigator.pop(sheetContext, value)),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<bool> confirmWorkspaceDiscard(BuildContext context) {
  final host = context.findAncestorStateOfType<_WorkspaceSheetState>();
  if (host != null) return host.confirmDiscard(context);
  return showWorkspaceEditor<bool>(
    context: context,
    title: context.tr.guardianDiscardChanges,
    fitContent: true,
    builder: (context, finish) => _discardChoices(context, finish),
  ).then((value) => value == true);
}

Widget _discardChoices(BuildContext context, ValueChanged<bool?> finish) =>
    SheetBody(
      children: [
        FilledButton(
          onPressed: () => finish(false),
          child: Text(context.tr.gradebookContinue),
        ),
        const SizedBox(height: 8),
        TextButton(
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
          ),
          onPressed: () => finish(true),
          child: Text(context.tr.gradebookDiscard),
        ),
      ],
    );

class WorkspaceSheet extends StatefulWidget {
  const WorkspaceSheet({
    super.key,
    required this.title,
    required this.child,
    this.fitContent = false,
  });
  final bool fitContent;
  final String title;
  final Widget child;

  @override
  State<WorkspaceSheet> createState() => _WorkspaceSheetState();
}

class _WorkspaceSheetState extends State<WorkspaceSheet>
    with WidgetsBindingObserver {
  Size? viewport;
  FocusNode? editingOnResize;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    viewport = View.of(context).physicalSize;
  }

  @override
  void didChangeMetrics() {
    final size = View.of(context).physicalSize;
    if (viewport == size) return;
    viewport = size;
    final focus = FocusManager.instance.primaryFocus;
    final field = focus?.context;
    if (field != null &&
        field.findAncestorStateOfType<_WorkspaceSheetState>() == this &&
        field.findAncestorStateOfType<EditableTextState>() != null) {
      editingOnResize = focus;
    }
    final original = editingOnResize;
    if (original == null) return;
    // Wrapping can move the caret below the viewport. Bring it back before
    // Chrome removes the offscreen text input from its accessibility tree.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || editingOnResize != original) return;
      editingOnResize = null;
      final field = original.context;
      if (field == null ||
          !field.mounted ||
          ModalRoute.of(field)?.isCurrent != true) {
        return;
      }
      final current = FocusManager.instance.primaryFocus;
      if (current != original &&
          current is! FocusScopeNode &&
          current != null) {
        return;
      }
      final editor = field.findAncestorStateOfType<EditableTextState>();
      if (editor == null) return;
      final scrollBox = Scrollable.maybeOf(
        editor.context,
        axis: Axis.vertical,
      )?.context.findRenderObject();
      final fieldBox = editor.renderEditable;
      if (scrollBox is RenderBox && scrollBox.hasSize && fieldBox.hasSize) {
        final top =
            fieldBox.localToGlobal(Offset.zero).dy -
            scrollBox.localToGlobal(Offset.zero).dy;
        if (top < 0 || top + fieldBox.size.height > scrollBox.size.height) {
          Scrollable.ensureVisible(editor.context, alignment: .45);
        }
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!editor.mounted ||
            !mounted ||
            ModalRoute.of(editor.context)?.isCurrent != true) {
          return;
        }
        final active = FocusManager.instance.primaryFocus;
        if (active != null && active != original && active is! FocusScopeNode) {
          return;
        }
        original.requestFocus();
        editor.requestKeyboard();
      });
      WidgetsBinding.instance.scheduleFrame();
    });
  }

  final _editors =
      <({Widget child, String title, VoidCallback cancel, bool fitContent})>[];
  bool _disposed = false;
  Future<bool>? _discardConfirmation;

  Future<bool> confirmDiscard(BuildContext context) {
    return _discardConfirmation ??=
        edit<bool>(
              context,
              context.tr.guardianDiscardChanges,
              (context, finish) => _discardChoices(context, finish),
              fitContent: true,
            )
            .then((value) => value == true)
            .whenComplete(() => _discardConfirmation = null);
  }

  Future<T?> edit<T>(
    BuildContext source,
    String title,
    Widget Function(BuildContext, ValueChanged<T?>) builder, {
    bool fitContent = false,
  }) {
    final result = Completer<T?>();
    late final ({
      Widget child,
      String title,
      VoidCallback cancel,
      bool fitContent,
    })
    entry;
    void finish(T? value) {
      if (!result.isCompleted) result.complete(value);
      if (_disposed) return;
      final index = _editors.indexOf(entry);
      if (index < 0) return;
      setState(() {
        for (final later in _editors.skip(index + 1)) {
          later.cancel();
        }
        _editors.removeRange(index, _editors.length);
      });
    }

    entry = (
      fitContent: fitContent,
      title: title,
      cancel: () {
        if (!result.isCompleted) result.complete(null);
      },
      child: LScope.capture(
        source,
        child: Builder(builder: (context) => builder(context, finish)),
      ),
    );
    setState(() => _editors.add(entry));
    return result.future;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _disposed = true;
    for (final entry in _editors) {
      entry.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final compact = _editors.lastOrNull?.fitContent ?? widget.fitContent;
    final body = Column(
      mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
      children: [
        // The close button is the accessible way out; the handle only shows
        // that the sheet can be pulled down.
        ExcludeSemantics(
          child: Container(
            width: 32,
            height: 4,
            margin: const EdgeInsets.only(top: 10, bottom: 2),
            decoration: BoxDecoration(
              color: Theme.of(
                context,
              ).colorScheme.outline.withValues(alpha: .5),
              borderRadius: BorderRadius.circular(MobileCorner.bar),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    _editors.lastOrNull?.title ?? widget.title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ),
              IconButton(
                tooltip: context.tr.closeAction,
                onPressed: () => closeWorkspaceSheet(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        Flexible(
          fit: compact ? FlexFit.loose : FlexFit.tight,
          child: Stack(
            fit: compact ? StackFit.loose : StackFit.expand,
            children: [
              Offstage(offstage: _editors.isNotEmpty, child: widget.child),
              for (final entry in _editors)
                Offstage(
                  key: ObjectKey(entry.child),
                  offstage: entry != _editors.last,
                  child: entry.child,
                ),
            ],
          ),
        ),
      ],
    );
    // One structure for both heights: a short question over a tall form must
    // not rebuild the form, which would lose what was typed.
    return SafeArea(
      top: false,
      bottom: compact,
      child: FractionallySizedBox(
        heightFactor: compact ? null : .92,
        child: body,
      ),
    );
  }
}

Future<DateTime?> showWorkspaceDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
}) => showWorkspaceEditor<DateTime>(
  context: context,
  title: context.tr.chooseDate,
  fitContent: true,
  builder: (context, finish) => SingleChildScrollView(
    child: CalendarDatePicker(
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      onDateChanged: finish,
    ),
  ),
);

class RecordSheetPage extends Page<Object?> {
  const RecordSheetPage({
    required super.key,
    required this.title,
    required this.child,
    this.wide = false,
    this.fitContent = false,
  });
  final bool wide, fitContent;
  final String title;
  final Widget child;
  @override
  Route<Object?> createRoute(
    BuildContext context,
  ) => ModalBottomSheetRoute<Object?>(
    settings: this,
    backgroundColor: Colors.transparent,
    constraints: BoxConstraints(maxWidth: wide ? 792 : 672),
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) {
      final page = ModalRoute.of(context)!.settings as RecordSheetPage;
      return WorkspaceExitGuard(
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: MediaQuery.sizeOf(context).width >= 600 ? 16 : 0,
          ),
          child: Material(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(MobileCorner.sheet),
            ),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(context).bottom,
              ),
              // The sheet already reserves the keyboard space for its editors.
              child: MediaQuery.removeViewInsets(
                context: context,
                removeBottom: true,
                child: WorkspaceSheet(
                  title: page.title,
                  child: page.child,
                  fitContent: page.fitContent,
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

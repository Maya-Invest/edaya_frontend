import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../access/workspace_context.dart';

/// Owns a single form snapshot. Publish dependent field edits together so
/// validation never sees a partially changed draft.
class EditorController<D> extends LevitController with LevitTasksMixin {
  EditorController(D initial, {bool Function()? current})
    : _current = current,
      _draft = LxVar(initial, isSensitive: true);
  final bool Function()? _current;
  bool get isCurrent =>
      !isClosed && scope?.isClosing != true && (_current?.call() ?? true);
  final LxVar<D> _draft;
  LxReadable<D> get draft => _draft.asReadable;

  void replace(D next) {
    if (isCurrent) _draft.value = next;
  }

  void edit(void Function(D) change) {
    if (isCurrent) _draft.mutate(change);
  }
}

/// Keeps Flutter lifecycle objects in State and the draft in an owned child
/// scope. Parent teardown also waits for a closing editor.
abstract class ScopedEditorState<W extends StatefulWidget, D> extends State<W> {
  late final LevitScope _scope;
  late final EditorController<D> editor;
  D get draft => editor.draft.value;
  bool get boundToSelection => true;

  D createDraft();
  Widget buildEditor(BuildContext context);

  @override
  void initState() {
    super.initState();
    final parent = LScope.of(context) ?? Levit.currentScope;
    final current = boundToSelection
        ? parent.findOrNull<WorkspaceContext>()?.capture()
        : null;
    _scope = parent.createScope(
      '${widget.runtimeType}-${identityHashCode(this)}',
    );
    editor = _scope.put<EditorController<D>>(
      () => EditorController(createDraft(), current: current),
    );
  }

  @override
  Widget build(BuildContext context) => LWatch(() {
    editor.draft.value;
    return buildEditor(context);
  });

  @override
  void dispose() {
    unawaited(
      _scope.dispose().catchError((Object error, StackTrace stack) {
        FlutterError.reportError(
          FlutterErrorDetails(exception: error, stack: stack),
        );
      }),
    );
    super.dispose();
  }
}

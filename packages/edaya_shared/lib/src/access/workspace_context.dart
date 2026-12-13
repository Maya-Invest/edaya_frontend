import 'package:flutter/widgets.dart';
import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:levit_flutter/levit_flutter.dart';

/// An in-flight request belongs to one uninterrupted workspace selection.
/// A revision also rejects late responses after switching A -> B -> A.
class WorkspaceContext extends LevitController {
  WorkspaceContext(this.selection);
  final Object Function() selection;
  late final _identity = lxComputed(selection, isSensitive: true);
  final _revision = LxVar(0);
  LxReadable<int> get revision => _revision.asReadable;

  @override
  void onInit() {
    super.onInit();
    _identity.addListener(_invalidate);
  }

  void _invalidate() => _revision.updateValue((n) => n + 1);

  bool Function() capture() {
    final revision = _revision.value;
    final identity = _identity.value;
    return () =>
        !isClosed &&
        scope?.isClosing != true &&
        revision == _revision.value &&
        identity == _identity.value;
  }
}

/// Never reinterpret a failed or completed request under a new identity.
class StaleWorkspace extends StateError {
  StaleWorkspace() : super('The workspace changed during the request.');
}

class WorkspaceTransport implements api.Transport {
  WorkspaceTransport(this.delegate, this.current);
  final api.Transport delegate;
  final bool Function() current;

  @override
  Future<T> request<T>(
    String method,
    String path, {
    api.TransportRequestOptions? options,
  }) async {
    if (!current()) throw StaleWorkspace();
    try {
      return await delegate.request<T>(method, path, options: options);
    } finally {
      if (!current()) throw StaleWorkspace();
    }
  }
}

/// Editors stay bound to the context in which the route was opened.
mixin WorkspaceBound on LevitController {
  bool Function()? _validWorkspace;

  @override
  void didAttachToScope(LevitScope scope, {String? key}) {
    super.didAttachToScope(scope, key: key);
    _validWorkspace = scope.findOrNull<WorkspaceContext>()?.capture();
  }

  bool get workspaceExpired =>
      isClosed || scope?.isClosing == true || _validWorkspace?.call() == false;
}

/// Recreate context-bound editors if bootstrap or a picker changes ownership.
class WorkspacePage extends StatelessWidget {
  const WorkspacePage({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final workspace = context.levit.findOrNull<WorkspaceContext>();
    if (workspace == null) return child;
    return LWatch(
      () => KeyedSubtree(key: ValueKey(workspace.revision.value), child: child),
    );
  }
}

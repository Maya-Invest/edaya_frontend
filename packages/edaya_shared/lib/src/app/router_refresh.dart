import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

/// A Levit revision with a borrowing adapter for Flutter Listenable consumers.
abstract class RevisionController extends LevitController
    implements Listenable {
  late final _revision = own(LxVar(0));
  LxReadable<int> get revision => _revision.asReadable;
  late final _changes = own(_revision.asValueListenable());

  void refresh() {
    if (!isClosed) _revision.updateValue((value) => value + 1);
  }

  @override
  void addListener(VoidCallback listener) => _changes.addListener(listener);
  @override
  void removeListener(VoidCallback listener) =>
      _changes.removeListener(listener);
}

/// The router is released before the adapter it listens to.
class EdayaRouterRefresh extends RevisionController {
  GoRouter attach(GoRouter router) => own(router, dispose: (r) => r.dispose());
}

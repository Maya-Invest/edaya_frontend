import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';

class _ResultController<T> extends LevitController {
  _ResultController(Future<T> read) {
    result = lxFuture(read, isSensitive: true).asReadable;
  }
  late final LxReadable<LxStatus<T>> result;
}

/// Replacing the read starts with a fresh status. A previous account's
/// successful snapshot must never be rendered while its replacement loads.
class ScopedResult<T> extends StatelessWidget {
  const ScopedResult({super.key, required this.future, required this.builder});
  final Future<T> future;
  final Widget Function(BuildContext, LxStatus<T>) builder;

  @override
  Widget build(BuildContext context) => LScopedView<_ResultController<T>>.put(
    () => _ResultController<T>(future),
    key: ObjectKey(future),
    builder: (context, controller) => builder(context, controller.result.value),
  );
}

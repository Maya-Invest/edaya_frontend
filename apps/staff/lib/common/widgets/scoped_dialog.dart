import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

/// Use when acting on the result can unmount the scope borrowed by the dialog.
/// Flutter delivers the pop result while the exit animation is still running.
Future<T?> showStaffDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) async {
  Future<T?>? removed;
  final result = await showLevitDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    builder: (inner) {
      removed ??= ModalRoute.of<T>(inner)?.completed;
      return builder(inner);
    },
  );
  await removed;
  return result;
}

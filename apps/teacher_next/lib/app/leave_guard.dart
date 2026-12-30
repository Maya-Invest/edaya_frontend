import 'package:flutter/material.dart';

import 'workspace_navigation.dart';

/// Asks before leaving something typed but not saved.
class LeaveGuard extends StatefulWidget {
  const LeaveGuard({
    super.key,
    required this.dirty,
    this.busy = false,
    required this.child,
  });

  final bool dirty;

  /// While saving, leaving waits.
  final bool busy;
  final Widget child;

  @override
  State<LeaveGuard> createState() => _LeaveGuardState();
}

class _LeaveGuardState extends State<LeaveGuard> {
  bool _asking = false, _leaving = false;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _leaving || (!widget.dirty && !widget.busy),
    onPopInvokedWithResult: (popped, _) async {
      if (popped || widget.busy || _asking) return;
      _asking = true;
      final discard = await confirmWorkspaceDiscard(context);
      _asking = false;
      if (!discard || !mounted) return;
      setState(() => _leaving = true);
      await WidgetsBinding.instance.endOfFrame;
      if (context.mounted && ModalRoute.of(context)?.isCurrent == true) {
        await closeWorkspaceSheet(context);
      }
    },
    child: widget.child,
  );
}

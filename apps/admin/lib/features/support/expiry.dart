import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../../core/models.dart';

/// Rebuild the visible grants at their next deadline. Recheck wall time when a
/// hidden tab returns, since browser timers may have been suspended. Neither
/// operation fetches school data or records a support read.
class GrantExpiry extends StatefulWidget {
  const GrantExpiry({super.key, required this.grants, required this.builder});

  final List<Grant> grants;
  final WidgetBuilder builder;

  @override
  State<GrantExpiry> createState() => _GrantExpiryState();
}

class _GrantExpiryState extends State<GrantExpiry> with WidgetsBindingObserver {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _schedule();
  }

  @override
  void didUpdateWidget(GrantExpiry oldWidget) {
    super.didUpdateWidget(oldWidget);
    _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    final now = clock.now();
    DateTime? next;
    for (final grant in widget.grants) {
      if (grant.status != 'approved' && grant.status != 'requested') continue;
      final deadline = grant.deadline;
      if (deadline.isAfter(now) && (next == null || deadline.isBefore(next))) next = deadline;
    }
    if (next == null) return;
    // Timers truncate sub-millisecond delays. Round up to avoid an early firing.
    final millis = (next.difference(now).inMicroseconds + 999) ~/ 1000;
    _timer = Timer(Duration(milliseconds: millis), _recheck);
  }

  void _recheck() => setState(_schedule);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed || state == AppLifecycleState.inactive) _recheck();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

import 'package:levit_flutter/levit_flutter.dart';

import 'session.dart';

/// Work waiting for someone, shared by the navigation and the overview.
class Attention extends LevitController {
  Attention(this.session);
  final Session session;

  bool get allowed => session.canAny(const ['OPERATIONS_READ', 'SUPPORT_READ', 'SCHOOL_READ']);

  late final counts = lxAsyncComputed<Json>(() async {
    if (!allowed) return const {};
    return await session.api.getAttention({}) as Json;
  }, emitWaitingOnRecompute: true);

  int? of(String key) => (counts().lastValue?[key] as num?)?.toInt();
  void refresh() => counts.refresh();
}

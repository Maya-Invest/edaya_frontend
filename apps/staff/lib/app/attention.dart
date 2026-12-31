import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';

import '../core/session.dart';
import '../core/workspace.dart';
import '../features/talk/inbox.dart' show unreadMail;
import 'places.dart';

/// What waits for this person, shown beside the navigation. A count that
/// cannot be read stays silent rather than claiming zero.
class Attention extends LevitController with LevitTasksMixin, LevitTimeMixin {
  Attention(this.session);
  final Session session;

  late final _counts = own(LxVar<Map<Place, int>>(const {}));
  int of(Place place) => _counts()[place] ?? 0;

  @override
  void onInit() {
    super.onInit();
    // Follows the open school, and anything that answers or decides.
    own(
      LxWorker(
        lxComputed(() => (session.work, session.watch(const ['inbox', 'messages', 'corrections']))),
        (_) => unawaited(refresh()),
      ),
    );
    unawaited(refresh());
    startInterval('attention', const Duration(minutes: 2), (_) => unawaited(refresh()));
  }

  Future<void> refresh() async {
    final work = session.work;
    if (work == null) {
      _counts.value = const {};
      return;
    }
    await runLatestOrNull<void>('counts', (task) async {
      Future<(Place, int)?> count(Place place, Future<int> Function(Workspace work) read) async {
        if (!place.opens(work.can)) return null;
        try {
          return (place, await read(work));
        } catch (_) {
          return null;
        }
      }

      int number(Map<String, dynamic> data, [String key = 'count']) =>
          (data[key] as num?)?.toInt() ?? 0;
      final found = await Future.wait([
        count(
          Place.inbox,
          (w) async => number(await w.client.messageDeliveries.count(unreadMail(w))),
        ),
        count(
          Place.messages,
          (w) async => number(await w.client.runGetQuery('/core/inbox/unresolved-count', const {})),
        ),
        count(
          Place.corrections,
          (w) async => number(
            await w.client.runQuery('list-teacher-corrections', const {
              'status': 'pending',
              'offset': 0,
              'limit': 1,
            }),
            'total',
          ),
        ),
      ]);
      if (task.isCancelled || !identical(session.work, work)) return;
      _counts.value = {for (final entry in found.nonNulls) entry.$1: entry.$2};
    }, metadata: privateTask);
  }
}

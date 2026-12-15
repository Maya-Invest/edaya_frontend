import 'dart:async';
import 'dart:convert';

import 'package:edaya_staff/app_shell/staff_app.dart';
import 'package:edaya_staff/common/controllers/paged_records_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/notification_log/notification_log_controller.dart';
import 'package:edaya_staff/features/notification_log/notification_log_page.dart';
import 'package:edaya_staff/features/notification_log/log_query.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/router/history_address.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';

import 'staff_test.dart' show Fixture;

const path = '/configuration/notification-log';
const _id = 'delivery:notification%3Arecord%2F1:abc/xyz? +#à';
const _list = '/core/queries/list-notification-deliveries';
const _detail = '/core/queries/get-notification-delivery-inspection';
const _stamp = '2026-09-04T14:00:00Z';

Json _row(String id) => {
  'id': id,
  'schoolId': 'one',
  'title': 'Attendance',
  'createdAt': _stamp,
  'recipientKind': 'guardian',
  'channels': [
    {'confirmation': 'accepted_only', 'channel': 'email'},
  ],
};
Json _inspection(String id) => {
  'delivery': _row(id),
  'contactsMasked': true,
  'snapshot': {
    'language': 'en',
    'content': {
      'email': {'subject': 'Notice', 'body': '<p>Same body</p>'},
      'push': {'title': 'Notice', 'body': 'Same body'},
      'sms': {'body': 'Same body'},
    },
    'whatsapp': {
      'parameters': {'label': 'Sample'},
    },
  },
  'channels': [
    {
      'channel': 'email',
      'method': 'email',
      'destination': 's•••@example.test',
      'confirmation': 'failed',
      'failureCode': 'PROVIDER_RECEIPT_FAILED',
      'attempts': [
        {
          'createdAt': _stamp,
          'status': 'sent',
          'method': 'email',
          'providerMessageId': 'first-message',
          'receipts': [
            {'status': 'failed', 'occurredAt': _stamp},
          ],
        },
      ],
    },
  ],
};

class _Harness {
  _Harness(this.tester);
  final WidgetTester tester;
  final f = Fixture();
  final lifecycle = LevitScopeLifecycleController();
  final pages = <Json>[];
  final inspections = <String>[];
  late StaffRouter router;
  bool failNext = false;
  Completer<void>? pending;
  Future<void> open({
    bool allowed = true,
    String? id,
    bool narrow = false,
  }) async {
    if (allowed) f.extraGrants.add('NOTIFICATION_LOG_READ');
    if (narrow) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 800);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(() {
        tester.view.resetDevicePixelRatio();
        tester.view.resetPhysicalSize();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });
    }
    f.responses[_list] = (request) async {
      final Json q = jsonDecode(request.body);
      pages.add(q);
      if (q['offset'] == 0) {
        return {
          'items': [_row(_id)],
          'nextOffset': 50,
        };
      }
      await pending?.future;
      if (failNext) {
        return {
          'items': [
            {..._row('other'), 'schoolId': 'wrong'},
          ],
        };
      }
      return {
        'items': [_row(_id), _row('two'), _row('two')],
      };
    };
    f.responses[_detail] = (request) async {
      final String key = jsonDecode(request.body)['deliveryId'];
      inspections.add(key);
      if (key == 'invalid') return _inspection('wrong');
      if (key == 'expired') {
        return {
          'delivery': _row(key),
          'channels': [],
          'detail': 'summary_only',
        };
      }
      return _inspection(key);
    };
    await tester.pumpWidget(
      LScope(
        lifecycle: lifecycle,
        configure: (scope) {
          configureStaff(
            scope,
            createAuth: f.auth,
            initialLocation: LogQuery.record(
              Uri.parse('$path?ref=a&ref=b&channel=email'),
              id,
            ).toString(),
          );
          router = scope.find<StaffRouter>();
        },
        child: const StaffApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  NotificationLogController get log => tester
      .element(
        find
            .descendant(
              of: find.byType(NotificationLogPage),
              matching: find.byType(SingleChildScrollView),
            )
            .first,
      )
      .levit
      .find<NotificationLogController>();
  Future<void> close() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await closeScopeLifecycleInTest(
      lifecycle,
      pump: tester.pump,
      runAsync: tester.runAsync,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();
  test(
    'filter codec bounds a whole local day, validates keys and preserves opaque IDs',
    () {
      final u = Uri.parse(
        '$path?from=2026-03-08&to=2026-03-08&event=announcement.published&channel=push&source=%20abc%20&recipient=staff&outcome=accepted_only',
      );
      final q = LogQuery(u);
      expect(q.count, 6);
      expect(q.request(100), {
        'from': DateTime(2026, 3, 8).toUtc().toIso8601String(),
        'to': DateTime(2026, 3, 8, 23, 59, 59, 999).toUtc().toIso8601String(),
        'eventKey': 'announcement.published',
        'channel': 'push',
        'sourceKey': 'abc',
        'recipientKind': 'staff',
        'outcome': 'accepted_only',
        'offset': 100,
        'limit': 50,
      });
      expect(
        LogQuery(
          Uri.parse('$path?from=2026-02-29&channel=fax&recipient=attacker'),
        ).values,
        isEmpty,
      );
      final opened = Uri.parse(LogQuery.record(u, _id).toString());
      expect(opened.pathSegments.last, _id);
      // The engine rebuilds queryParametersAll before it decodes the route.
      final reported = Uri.decodeComponent(
        opened.replace(queryParameters: opened.queryParametersAll).toString(),
      );
      expect(historyAddress(reported, opened), opened.toString());
      expect(historyAddress('/dashboard', opened), '/dashboard');
      expect(historyAddress(opened.toString(), opened), opened.toString());
      expect(LogQuery.record(opened, null), u);
    },
  );
  testWidgets('unauthorized direct entry issues no reads', (tester) async {
    final h = _Harness(tester);
    await h.open(allowed: false, id: _id);
    expect(h.pages, isEmpty);
    expect(h.inspections, isEmpty);
    await h.close();
  });
  testWidgets(
    'masked inspection preserves escaped id, groups content, exposes receipts and returns to exact list',
    (tester) async {
      final h = _Harness(tester);
      await h.open();
      final c = h.log;
      c.open(_id);
      await tester.pumpAndSettle();
      expect(h.inspections, [_id]);
      final appTitle = tester.widget<Text>(
        find.byKey(const ValueKey('staff-page-title')),
      );
      expect(
        appTitle.data,
        anyOf('Notification history', 'Historique des notifications'),
      );
      expect(find.text('Same body'), findsOneWidget);
      expect(find.text('s•••@example.test'), findsOneWidget);
      final header = find.textContaining(RegExp(r'^(Attempts|Tentatives)$'));
      await tester.ensureVisible(header);
      await tester.tap(header);
      await tester.pumpAndSettle();
      expect(find.text('first-message'), findsNothing);
      await tester.tap(header);
      await tester.pumpAndSettle();
      expect(h.inspections, [_id]);
      expect(find.text('first-message'), findsOneWidget);
      c.open(null);
      await tester.pumpAndSettle();
      expect(h.pages, hasLength(1));
      expect(h.router.address.queryParametersAll['ref'], ['a', 'b']);
      expect(h.log, same(c));
      await h.close();
    },
  );
  testWidgets(
    'continuations retain rows after failure and retry without duplicates',
    (tester) async {
      final h = _Harness(tester);
      await h.open();
      final c = h.log;
      h.failNext = true;
      unawaited(c.loadMore());
      await tester.pumpAndSettle();
      expect(c.more, Continuation.failed);
      expect(c.data!.items, hasLength(1));
      h.failNext = false;
      unawaited(c.loadMore());
      unawaited(c.loadMore());
      await tester.pumpAndSettle();
      expect(c.data!.items, hasLength(2));
      expect(h.pages.map((q) => q['offset']), [0, 50, 50]);
      await h.close();
    },
  );
  testWidgets(
    'late pages cannot append to changed filters and reset keeps search',
    (tester) async {
      final h = _Harness(tester);
      await h.open();
      final c = h.log;
      h.pending = Completer();
      unawaited(c.loadMore());
      await tester.pump();
      c.source.text = 'key';
      c.search('key');
      await tester.pumpAndSettle();
      h.pending!.complete();
      await tester.pumpAndSettle();
      expect(c.data!.items, hasLength(1));
      c.reset();
      await tester.pumpAndSettle();
      expect(h.pages.last, {'sourceKey': 'key', 'offset': 0, 'limit': 50});
      await h.close();
    },
  );
  testWidgets(
    'narrow filters and expired detail fit enlarged text, wrong response hidden',
    (tester) async {
      final h = _Harness(tester);
      await h.open(narrow: true);
      final c = h.log;
      c.toggle(LogTools.filters);
      await tester.pumpAndSettle();
      c.dates['from']!.text = '2026-04-31';
      c.setDates();
      await tester.pumpAndSettle();
      expect(c.invalid('from'), isTrue);
      c.open('expired');
      await tester.pumpAndSettle();
      expect(find.textContaining('expir'), findsWidgets);
      c.open('invalid');
      await tester.pumpAndSettle();
      expect(find.text('Same body'), findsNothing);
      expect(tester.takeException(), isNull);
      await h.close();
    },
  );
}

import 'dart:async';
import 'dart:convert';
import 'package:edaya_staff/app_shell/staff_app.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/personal_inbox/inbox_records.dart';
import 'package:edaya_staff/features/personal_inbox/personal_inbox_controller.dart';
import 'package:edaya_staff/features/personal_inbox/personal_inbox_page.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'staff_test.dart' show Fixture;

const _messages = '/core/entities/message-deliveries';
const _mark = '/core/commands/mark-delivery-read';
const _stamp = '2026-10-05T08:10:00Z';
Json _item(String id) => {
  'id': id,
  'schoolId': 'one',
  'recipientId': 'a',
  'recipientKind': 'staff',
  'subjectId': 'u',
  'status': 'sent',
  'title': 'A notice $id',
  'body': 'Read this carefully.',
  'sentAt': _stamp,
  'announcementId': 'letter',
};

class _Screen {
  _Screen(this.tester);
  final WidgetTester tester;
  final f = Fixture();
  final lifecycle = LevitScopeLifecycleController();
  final pages = <Json>[];
  final counts = <Json>[];
  final marks = <String>[];
  late StaffRouter router;
  Completer<void>? pending;
  bool invalid = false;
  bool read = false;
  Future<void> open(
    String suffix, {
    bool allowed = true,
    bool narrow = false,
  }) async {
    if (allowed) f.extraGrants.add('PERSONAL_COMMUNICATIONS_READ');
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
    f.responses['$_messages/list'] = (req) async {
      final Json q = jsonDecode(req.body);
      pages.add(q);
      if (read && q['status'] == 'sent') return [];
      return [_item('first')];
    };
    f.responses['$_messages/count'] = (req) async {
      counts.add(jsonDecode(req.body));
      return {'count': read ? 0 : 1};
    };
    f.responses['$_messages/bad'] = (_) async => {
      ..._item('bad'),
      'recipientId': 'someone-else',
    };
    f.responses['$_messages/outside'] = (_) async => _item('outside');
    f.responses['/core/entities/announcements/list'] = (_) async => [
      {'id': 'letter', 'schoolId': 'one', 'createdBy': 'author'},
    ];
    f.responses['/core/entities/staff-members/list'] = (_) async => [
      {
        'id': 'author',
        'schoolId': 'one',
        'firstName': 'Sam',
        'lastName': 'Author',
      },
    ];
    f.responses[_mark] = (req) async {
      final String id = jsonDecode(req.body)['deliveryId'];
      marks.add(id);
      await pending?.future;
      read = !invalid;
      return {
        ..._item(id),
        'subjectId': invalid ? 'other' : 'u',
        'status': 'read',
        'readAt': _stamp,
      };
    };
    await tester.pumpWidget(
      LScope(
        lifecycle: lifecycle,
        configure: (scope) {
          configureStaff(
            scope,
            createAuth: f.auth,
            initialLocation: '/account/inbox$suffix',
          );
          router = scope.find<StaffRouter>();
        },
        child: const StaffApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  PersonalInboxController get inbox => tester
      .element(
        find
            .descendant(
              of: find.byType(PersonalInboxPage),
              matching: find.byType(SingleChildScrollView),
            )
            .first,
      )
      .levit
      .find<PersonalInboxController>();
  InboxMessageController get message => tester
      .element(find.text('Read this carefully.').first)
      .levit
      .find<InboxMessageController>();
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
    'filter codec limits search by code point and rejects unknown facets',
    () {
      final filters = filtersFrom(
        Uri(
          path: '/account/inbox',
          queryParameters: {
            'status': 'failed',
            'type': 'other',
            'search': '😀' * 201,
          },
        ),
      );
      expect(filters.search.runes, hasLength(200));
      expect(filters.status, isNull);
      expect(filters.type, isNull);
    },
  );
  testWidgets(
    'list and count share a recipient and search, scope, status and type',
    (tester) async {
      final s = _Screen(tester);
      await s.open('?search=100%25_&type=announcement&status=unread&offset=25');
      final q = Map.of(s.pages.single);
      expect(q.remove(r'$limit'), 25);
      expect(q.remove(r'$offset'), 0);
      expect(q.remove(r'$orderBy'), hasLength(3));
      expect(q, s.counts.single);
      expect(q['subjectId'], 'u');
      expect(q['recipientId'], 'a');
      expect(q['recipientKind'], 'staff');
      expect(q['status'], 'sent');
      expect(q['announcementId'], {r'$exists': true});
      expect(jsonEncode(q), contains('100%_'));
      expect(jsonEncode(q), contains('conversation.message'));
      expect(find.textContaining('Sam Author'), findsOneWidget);
      s.inbox.reset();
      await tester.pumpAndSettle();
      expect(s.router.address.queryParameters, {'search': '100%_'});
      await s.close();
    },
  );
  testWidgets(
    'opening never marks and two read gestures join one verified update',
    (tester) async {
      final s = _Screen(tester);
      await s.open('?status=unread&ref=1&ref=2');
      s.inbox.open('first');
      await tester.pumpAndSettle();
      expect(s.marks, isEmpty);
      expect(s.f.paths, isNot(contains('$_messages/first')));
      final c = s.message;
      s.pending = Completer();
      final action = c.markRead();
      await c.markRead();
      c.back();
      expect(s.router.address.path, '/account/inbox/first');
      s.pending!.complete();
      await action;
      await tester.pumpAndSettle();
      expect(s.marks, ['first']);
      expect(c.unread, isFalse);
      expect(s.inbox.data!.items, isEmpty);
      c.back();
      await tester.pumpAndSettle();
      expect(s.router.address.queryParametersAll['ref'], ['1', '2']);
      await s.close();
    },
  );
  testWidgets(
    'direct outside-page lookup blocks ungranted reads and fits large text',
    (tester) async {
      final s = _Screen(tester);
      await s.open('/outside', allowed: false, narrow: true);
      expect(find.text('A notice outside'), findsOneWidget);
      await s.message.markRead();
      expect(s.marks, isEmpty);
      s.message.back();
      await tester.pumpAndSettle();
      s.inbox.toggleColumns();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await s.close();
    },
  );
  testWidgets('another recipient never reaches the view', (tester) async {
    final s = _Screen(tester);
    await s.open('/bad');
    expect(s.f.paths, contains('$_messages/bad'));
    expect(find.text('A notice bad'), findsNothing);
    expect(find.text('Read this carefully.'), findsNothing);
    expect(s.marks, isEmpty);
    await s.close();
  });
  testWidgets('a mismatched write is not presented as read', (tester) async {
    final s = _Screen(tester)..invalid = true;
    await s.open('/outside');
    final c = s.message;
    await c.markRead();
    await tester.pumpAndSettle();
    expect(c.failed, isTrue);
    expect(c.unread, isTrue);
    expect(s.pages, hasLength(1));
    await s.close();
  });
}

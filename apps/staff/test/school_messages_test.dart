import 'dart:convert';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/staff_app.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/school_messages/school_messages_controller.dart';
import 'package:edaya_staff/features/school_messages/conversation_controller.dart';
import 'package:edaya_staff/features/school_messages/school_messages_page.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'staff_test.dart' show Fixture;

const _when = '2026-09-04T14:00:00Z';

class _Page {
  _Page(this.tester);
  final WidgetTester tester;
  final f = Fixture();
  final lifecycle = LevitScopeLifecycleController();
  late StaffRouter router;
  bool review = false, unread = true, wrong = false, failMore = false;
  int version = 4;
  final marks = <Json>[], writes = <Json>[], queries = <Json>[];
  int? failure;
  Json item(String id) => {
    'id': id,
    'schoolId': 'one',
    'destination': review ? 'teacher' : 'school',
    'status': 'awaiting_school',
    'subject': 'Subject $id',
    'lastMessage': 'Hello',
    'guardianName': 'Guardian',
    'updatedAt': _when,
    'version': version,
    'unread': unread,
    'lastSequence': 10,
    'allowedActions': {'reply': true, 'resolve': true},
  };
  Json message(int n) => {
    'id': 'message$n',
    'sequence': n,
    'schoolId': wrong ? 'elsewhere' : 'one',
    'conversationId': 'a',
    'authorKind': 'guardian',
    'authorName': 'Family',
    'body': 'Message $n',
    'createdAt': _when,
  };
  Future<void> open(
    String path, {
    bool manage = true,
    bool narrow = false,
  }) async {
    if (manage) {
      f.extraGrants.addAll([
        'SCHOOL_MESSAGES_READ',
        'SCHOOL_MESSAGES_REPLY',
        'TEACHER_MESSAGES_REVIEW',
      ]);
    }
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
    f.responses['/core/inbox/unresolved-count'] = (_) async => {'count': 1};
    f.responses['/core/queries/list-conversations'] = (req) async {
      final Json input = jsonDecode(req.body);
      queries.add(input);
      final more = input['offset'] != 0;
      if (more && failMore) throw ApiError(503, {});
      return {
        'items': more
            ? [item('a'), item('b')]
            : [
                item('a'),
                if (review)
                  for (var i = 1; i < 25; i++) item('thread$i'),
              ],
        'total': review ? 27 : 1,
        'unreadCount': unread ? 1 : 0,
      };
    };
    f.responses['/core/queries/get-conversation'] = (req) async {
      final older = jsonDecode(req.body)['beforeSequence'] != null;
      return {
        'conversation': item('a'),
        'messages': older ? [message(6), message(7)] : [message(7), message(8)],
        'hasMore': !older,
      };
    };
    f.responses['/core/commands/mark-conversation-read'] = (req) async {
      marks.add(jsonDecode(req.body));
      unread = false;
      return {'ok': true};
    };
    for (final kind in ['resolve', 'reply']) {
      f.responses['/core/commands/$kind-conversation'] = (req) async {
        writes.add(jsonDecode(req.body));
        if (failure != null) {
          if (failure == 409) version++;
          throw ApiError(failure!, {});
        }
        version++;
        return {'ok': true};
      };
    }
    await tester.pumpWidget(
      LScope(
        lifecycle: lifecycle,
        configure: (scope) {
          configureStaff(
            scope,
            createAuth: f.auth,
            initialLocation: '/school/messages$path',
          );
          router = scope.find<StaffRouter>();
        },
        child: const StaffApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  SchoolMessagesController get page => tester
      .element(
        find
            .descendant(
              of: find.byType(SchoolMessagesPage),
              matching: find.byType(SingleChildScrollView),
            )
            .first,
      )
      .levit
      .find<SchoolMessagesController>();
  ConversationController get thread => tester
      .element(
        find
            .descendant(
              of: find.byType(ConversationPageView),
              matching: find.byType(SingleChildScrollView),
            )
            .first,
      )
      .levit
      .find<ConversationController>();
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
  testWidgets('no school or review grant issues no reads', (tester) async {
    final s = _Page(tester);
    await s.open('/a?modal=reply', manage: false);
    expect(s.queries, isEmpty);
    expect(s.marks, isEmpty);
    await s.close();
  });
  testWidgets(
    'list preserves view alias, query, failed continuation and offset across duplicates',
    (tester) async {
      final s = _Page(tester)..review = true;
      await s.open(
        '?view=teacher&search=autumn&order=oldest_awaiting&status=awaiting_school&ref=x&ref=y',
        narrow: true,
      );
      expect(tester.takeException(), isNull);
      expect(s.queries.single, {
        'offset': 0,
        'limit': 25,
        'destination': 'teacher',
        'status': 'awaiting_school',
        'order': 'oldest_awaiting',
        'search': 'autumn',
      });
      s.failMore = true;
      await s.page.more();
      expect(s.page.failed, isTrue);
      s.failMore = false;
      await s.page.more();
      expect(s.page.data!.offset, 27);
      expect(s.page.data!.items, hasLength(26));
      s.page.apply(reset: true);
      await tester.pumpAndSettle();
      expect(s.router.address.queryParametersAll, {
        'ref': ['x', 'y'],
      });
      await s.close();
    },
  );
  testWidgets(
    'teacher review blocks deep linked replying, independent of action hints',
    (tester) async {
      final s = _Page(tester)..review = true;
      await s.open('/a?modal=reply');
      expect(s.thread.canReply, isFalse);
      expect(s.thread.canResolve, isFalse);
      await s.thread.resolve();
      expect(s.writes, isEmpty);
      await s.close();
    },
  );
  testWidgets('read stops at displayed sequence and older pages deduplicate', (
    tester,
  ) async {
    final s = _Page(tester);
    await s.open('/a', narrow: true);
    expect(tester.takeException(), isNull);
    expect(s.marks.single['throughSequence'], 8);
    await s.thread.older();
    expect(s.thread.data!.messages.map((m) => m['sequence']), [6, 7, 8]);
    expect(s.thread.data!.more, isFalse);
    expect(s.marks, hasLength(1));
    await s.close();
  });
  testWidgets('mixed school data never renders or marks read', (tester) async {
    final s = _Page(tester)..wrong = true;
    await s.open('/a');
    expect(s.marks, isEmpty);
    expect(s.thread.denied, isTrue);
    await s.close();
  });
  testWidgets(
    'conflict blocks reply, preserves draft and updates revision only after review',
    (tester) async {
      final s = _Page(tester);
      await s.open('/a?modal=reply&ref=z');
      await tester.enterText(find.byType(TextField), 'Reply');
      await tester.pumpAndSettle();
      s.failure = 409;
      await s.thread.send();
      await tester.pumpAndSettle();
      expect(s.thread.issue, ConversationIssue.review);
      expect(s.thread.canSend, isFalse);
      expect(s.thread.draft.text, 'Reply');
      s.thread.closeReply();
      await tester.pumpAndSettle();
      s.thread.begin();
      await tester.pumpAndSettle();
      s.failure = 503;
      await s.thread.send();
      s.failure = null;
      await s.thread.send();
      await tester.pumpAndSettle();
      expect(s.writes.map((w) => w['expectedVersion']), [4, 5, 5]);
      expect(s.writes[1]['requestId'], s.writes.last['requestId']);
      expect(s.writes.first['requestId'], isNot(s.writes.last['requestId']));
      expect(s.thread.draft.text, isEmpty);
      expect(s.router.address.queryParameters, {'ref': 'z'});
      await s.thread.resolve();
      await tester.pumpAndSettle();
      expect(s.writes.last['expectedVersion'], 6);
      expect(s.writes.last.containsKey('body'), isFalse);
      await s.close();
    },
  );
}

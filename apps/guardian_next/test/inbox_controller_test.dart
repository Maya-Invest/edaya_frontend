import '../../../tooling/flutter_integration/levit_fixtures.dart';
import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_guardian_next/features/auth/session_storage.dart';
import 'package:edaya_guardian_next/features/context/academic_year_controller.dart';
import 'package:edaya_guardian_next/features/context/student_context_controller.dart';
import 'package:edaya_guardian_next/features/inbox/inbox_controller.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Session implements AppSessionController {
  @override
  final user = LxVar<AuthUser?>(
    const AuthUser(id: 'person', email: 'person@example.test'),
  );
  @override
  final grants = LxVar<api.EffectiveGrantsResponse?>(profile('guardian-a'));
  @override
  String? get schoolIdHeader => grants.value?.schoolId;
  @override
  String? get actorIdHeader => grants.value?.actorId;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

api.EffectiveGrantsResponse profile(
  String id, {
  String kind = 'guardian',
  String school = 'school',
}) => api.EffectiveGrantsResponse(
  kind: kind,
  actorId: id,
  schoolId: school,
  assuranceLevel: 'verified',
  grants: const [],
);

class _Transport implements api.Transport {
  final queries = <Object?>[];
  final pending = <Completer<List<Map<String, dynamic>>>>[];
  @override
  Future<T> request<T>(
    String method,
    String path, {
    api.TransportRequestOptions? options,
  }) async {
    if (path.contains('/core/guardian/feedback/campaigns'))
      return {'items': <Map<String, dynamic>>[]} as T;
    if (method == 'GET') throw api.ApiError(404, 'Legacy fixture');
    if (path.endsWith('/list-guardian-family-feedback-campaigns'))
      return <Map<String, dynamic>>[] as T;
    if (path.endsWith('/list-conversations')) {
      return <String, dynamic>{
            'items': [],
            'total': 0,
            'unreadCount': 0,
            'offset': 0,
            'limit': 1,
          }
          as T;
    }
    queries.add(options?.body);
    final response = Completer<List<Map<String, dynamic>>>();
    pending.add(response);
    return await response.future as T;
  }
}

Map<String, dynamic> delivery(String id) => {
  'id': id,
  'subjectId': 'person',
  'status': 'sent',
  'title': 'Message',
  'body': 'Private body',
};

Future<void> until(bool Function() ready) async {
  for (var i = 0; i < 100; i++) {
    if (ready()) return;
    await Future<void>.delayed(const Duration(milliseconds: 1));
  }
  fail('Inbox operation did not finish');
}

StudentContextController _studentsFor(_Session session, _Transport transport) {
  SharedPreferences.setMockInitialValues({});
  final storage = SessionStorage();
  return StudentContextController(
    sessionStorage: storage,
    session: session,
    academicYear: AcademicYearController(
      sessionStorage: storage,
      session: session,
      schoolClient: () => api.createSchoolClient(transport),
    ),
    schoolClient: () => api.createSchoolClient(transport),
  );
}

void main() {
  test(
    'personal inbox sends the selected guardian and school with the login',
    () async {
      final session = _Session();
      final transport = _Transport();
      final controllerScope = LevitTestScope();
      final controller = controllerScope.put(
        () => InboxController(
          session: session,
          schoolClient: () => api.createSchoolClient(transport),
          studentContext: _studentsFor(session, transport),
        ),
      );
      addTearDown(controllerScope.dispose);

      await until(() => transport.pending.length == 1);
      expect(transport.queries.single, {
        'subjectId': 'person',
        'recipientKind': 'guardian',
        'recipientId': 'guardian-a',
        'schoolId': 'school',
        r'$limit': 100,
        r'$offset': 0,
      });
      transport.pending.single.complete([delivery('a')]);
      await until(() => controller.deliveries.value.isNotEmpty);
      expect(controller.deliveries.value.single.id, 'a');
    },
  );

  test(
    'inbox loads later pages without losing recipient scope or recent messages',
    () async {
      final session = _Session();
      final transport = _Transport();
      final controllerScope = LevitTestScope();
      final controller = controllerScope.put(
        () => InboxController(
          session: session,
          schoolClient: () => api.createSchoolClient(transport),
          studentContext: _studentsFor(session, transport),
        ),
      );
      addTearDown(controllerScope.dispose);

      await until(() => transport.pending.length == 1);
      transport.pending[0].complete(
        List.generate(100, (i) => delivery('older-$i')),
      );
      await until(() => transport.pending.length == 2);
      expect(transport.queries[1], {
        'subjectId': 'person',
        'recipientKind': 'guardian',
        'recipientId': 'guardian-a',
        'schoolId': 'school',
        r'$limit': 100,
        r'$offset': 100,
      });
      transport.pending[1].complete([
        {
          ...delivery('recent'),
          'sentAt': DateTime.now().toUtc().toIso8601String(),
        },
      ]);
      await until(() => controller.deliveries.value.length == 101);
      expect(controller.deliveries.value.first.id, 'recent');
    },
  );

  test(
    'late responses cannot repopulate a switched profile or signed-out inbox',
    () async {
      final session = _Session();
      final transport = _Transport();
      final controllerScope = LevitTestScope();
      final controller = controllerScope.put(
        () => InboxController(
          session: session,
          schoolClient: () => api.createSchoolClient(transport),
          studentContext: _studentsFor(session, transport),
        ),
      );
      addTearDown(controllerScope.dispose);

      await until(() => transport.pending.length == 1);
      session.grants.fixture = profile('guardian-b');
      await until(() => transport.pending.length == 2);
      transport.pending[1].complete([delivery('b')]);
      await until(() => controller.deliveries.value.isNotEmpty);
      transport.pending[0].complete([delivery('a')]);
      await until(() => !controller.isBusy.value);
      expect(controller.deliveries.value.map((row) => row.id), ['b']);
      final beforeSignOut = transport.pending.length;
      final third = controller.loadInbox();
      await until(() => transport.pending.length > beforeSignOut);
      session.user.fixture = null;
      await until(() => controller.deliveries.value.isEmpty);
      transport.pending.last.complete([delivery('b')]);
      await third;
      expect(controller.deliveries.value, isEmpty);
    },
  );

  test('another profile kind cannot issue a guardian inbox request', () async {
    final session = _Session()
      ..grants.fixture = profile('staff', kind: 'staff');
    final transport = _Transport();
    final controllerScope = LevitTestScope();
    final controller = controllerScope.put(
      () => InboxController(
        session: session,
        schoolClient: () => api.createSchoolClient(transport),
        studentContext: _studentsFor(session, transport),
      ),
    );
    addTearDown(controllerScope.dispose);

    await controller.loadInbox();
    expect(transport.queries, isEmpty);
    expect(controller.deliveries.value, isEmpty);
  });
}

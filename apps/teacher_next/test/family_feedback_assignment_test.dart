import '../../../tooling/flutter_integration/levit_fixtures.dart';
import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_teacher_next/features/context/teacher_assignment_catalog.dart'
    show TeacherAssignmentCatalog;
import 'package:edaya_teacher_next/features/context/teacher_context_controller.dart';
import 'package:edaya_teacher_next/features/evaluations/family_feedback_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/testing.dart';

class _Session extends Fake implements AppSessionController {
  @override
  final user = LxVar<AuthUser?>(
    const AuthUser(id: 'login', email: 'demo@example.test'),
  );
  @override
  final grants = LxVar<api.EffectiveGrantsResponse?>(
    api.EffectiveGrantsResponse(
      kind: 'teacher',
      actorId: 'actor',
      schoolId: 'school',
      assuranceLevel: 'verified',
      grants: const [],
    ),
  );
}

class _Assignments extends Fake implements TeacherContextController {
  @override
  final activeAssignmentId = LxVar<String?>('first');
  @override
  final assignments = LxVar<List<TeacherAssignmentOption>>(const []);
  String get selected => activeAssignmentId.value!;

  @override
  TeacherAssignmentOption get activeAssignment => TeacherAssignmentOption(
    id: selected,
    classGroupId: 'group',
    classSubjectId: selected,
    classLabel: 'Class',
    subjectLabel: selected,
    isHomeroom: false,
  );
  @override
  TeacherAssignmentCatalog? get catalog => null;
}

class _Client extends Fake implements api.SchoolClient {
  @override
  api.SchoolClient cancelledBy(Future<void> cancelled) => this;
  final requests = <String, Completer<Map<String, dynamic>>>{};
  @override
  Future<Map<String, dynamic>> runGetQuery(
    String path,
    Map<String, dynamic> payload, {
    Future<void>? abortTrigger,
  }) {
    final request = Completer<Map<String, dynamic>>();
    requests[payload['classSubjectId'] as String] = request;
    return request.future;
  }

  void finish(String id) => requests[id]!.complete({
    'items': [
      {
        'targetId': id,
        'classGroupId': 'group',
        'classSubjectId': id,
        'campaignTitle': 'Campaign',
        'className': 'Class',
        'subjectName': id,
      },
    ],
  });
}

void main() {
  test(
    'closing feedback ignores a late failure and drains the request',
    () async {
      final scope = LevitTestScope();
      final client = _Client();
      final c = scope.put(
        () => LiveFamilyFeedbackController(
          session: _Session(),
          schoolClient: () => client,
          teacherContext: _Assignments(),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      final message = c.errorMessage;
      expect(message.value, isEmpty);
      final closing = scope.dispose();
      await Future<void>.delayed(Duration.zero);
      client.requests['first']!.completeError(StateError('late failure'));
      await closing;
      expect(c.isClosed, isTrue);
      expect(message.value, isEmpty);
    },
  );
  test(
    'a slower feedback summary from the previous assignment stays hidden',
    () async {
      final client = _Client(), assignments = _Assignments();
      final controllerScope = LevitTestScope();
      final controller = controllerScope.put(
        () => LiveFamilyFeedbackController(
          session: _Session(),
          schoolClient: () => client,
          teacherContext: assignments,
        ),
      );
      addTearDown(controllerScope.dispose);

      final old = controller.load();
      expect(identical(old, controller.load()), isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(client.requests.keys, ['first']);
      assignments.activeAssignmentId.fixture = 'second';
      final newer = controller.load();
      await Future<void>.delayed(Duration.zero);
      expect(controller.status.value, DataStatus.loading);
      client.finish('second');
      await newer;
      expect(controller.status.value, DataStatus.ready);
      client.finish('first');
      await old;
      expect(controller.results.value.map((r) => r.targetId), ['second']);
      final failed = controller.load();
      await Future<void>.delayed(Duration.zero);
      expect(controller.status.value, DataStatus.loading);
      client.requests['second']!.completeError(StateError('Offline'));
      await failed;
      expect(controller.status.value, DataStatus.error);
      final retry = controller.load();
      await Future<void>.delayed(Duration.zero);
      expect(controller.status.value, DataStatus.loading);
      client.requests['second']!.complete({'items': []});
      await retry;
      expect(controller.status.value, DataStatus.empty);
    },
  );
}

import 'dart:async';
import 'package:levit_flutter/testing.dart';
import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_teacher_next/features/classes/daily_attendance_page.dart';
import 'package:flutter_test/flutter_test.dart';

class _Client extends Fake implements api.SchoolClient {
  @override
  api.SchoolClient cancelledBy(Future<void> cancelled) => this;
  final writes = <Map<String, dynamic>>[];
  bool submitted = false;
  bool offline = false;
  int reads = 0;
  Completer<void>? blocked;
  @override
  Future<Map<String, dynamic>> runQuery(
    String name,
    Map<String, dynamic> input,
  ) async {
    reads++;
    if (blocked != null) await blocked!.future;
    return {
      'version': 2,
      'submitted': submitted,
      'students': [
        {'id': 'a', 'firstName': 'Ada', 'lastName': 'L'},
        {'id': 'b', 'firstName': 'Grace', 'lastName': 'H'},
      ],
      'entries': submitted
          ? [
              {'studentId': 'a', 'status': 'absent'},
              {'studentId': 'b', 'status': 'present'},
            ]
          : [],
      'records': submitted
          ? [
              {
                'id': 'record-a',
                'studentId': 'a',
                'status': 'absent',
                'workflowVersion': 5,
              },
            ]
          : [],
    };
  }

  @override
  Future<Map<String, dynamic>> runCommand(
    String name,
    Map<String, dynamic> input,
  ) async {
    writes.add({'command': name, ...input});
    if (offline) throw TimeoutException('offline');
    return {'version': 3};
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'finishing cannot submit after a workspace round trip during the version read',
    () async {
      final scope = LevitTestScope();
      final selection = LxVar('a');
      addTearDown(selection.dispose);
      addTearDown(scope.dispose);
      scope.put(() => WorkspaceContext(() => selection.value));
      final client = _Client();
      final c = scope.put(
        () => DailyAttendanceController(
          classId: 'class',
          client: () => client,
          outbox: InMemoryTeacherOutboxStore(),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      await c.markRemainingPresent();
      await c.draftWrites.settled;
      final previous = client.reads;
      client.blocked = Completer<void>();
      final finishing = c.finish();
      await Future<void>.delayed(Duration.zero);
      expect(client.reads, greaterThan(previous));
      selection.value = 'b';
      selection.value = 'a';
      client.blocked!.complete();
      await finishing;
      expect(
        client.writes.where(
          (w) => w['command'] == AttendanceCallCommands.submit,
        ),
        isEmpty,
      );
    },
  );

  test(
    'finishing requires a full roster and marking remaining students preserves an absence',
    () async {
      final client = _Client();
      final controller = DailyAttendanceController(
        classId: 'class',
        client: () => client,
        outbox: InMemoryTeacherOutboxStore(),
      );
      await controller.load();
      await controller.finish();
      expect(client.writes, isEmpty);
      await controller.setStatus('a', 'absent');
      await controller.markRemainingPresent();
      expect(controller.rows.value.first['status'], 'absent');
      expect(controller.rows.value.last['status'], 'present');
      expect(
        client.writes.every(
          (w) => w['command'] == AttendanceCallCommands.saveDraft,
        ),
        isTrue,
      );
    },
  );
  test(
    'offline correction uses cached official version and never overlays the official record',
    () async {
      final client = _Client()..submitted = true;
      final store = InMemoryTeacherOutboxStore();
      final controller = DailyAttendanceController(
        classId: 'class',
        client: () => client,
        outbox: store,
      );
      await controller.load();
      client.offline = true;
      final reads = client.reads;
      await controller.setStatus(
        'a',
        'present',
        reason: 'Original register checked',
        teacherExplanation: 'Entry error',
      );
      expect(client.reads, reads);
      expect(client.writes.single['expectedVersion'], 5);
      expect(controller.rows.value.first['status'], 'absent');
      final queued = (await store.listPending()).single;
      expect(queued.state, TeacherOutboxState.pending);
      expect(queued.payload['command'], 'request-teacher-correction');
    },
  );
}

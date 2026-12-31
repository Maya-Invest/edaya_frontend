import '../../../tooling/flutter_integration/levit_fixtures.dart';
import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_teacher_next/features/context/academic_year_controller.dart';
import 'package:edaya_teacher_next/features/context/teacher_context_controller.dart';
import 'package:edaya_teacher_next/features/evaluations/live_evaluations_controller.dart';
import 'package:edaya_teacher_next/features/evaluations/live_marks_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_flutter.dart';

class _Year implements AcademicYearController {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Teacher implements TeacherContextController {
  @override
  final LxVar<Set<String>> taughtClassSubjectIds = LxVar<Set<String>>({
    'subject',
  });
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Transport implements api.Transport {
  final started = Completer<void>();
  final response = Completer<List<dynamic>>();
  int writes = 0;
  @override
  Future<T> request<T>(
    String method,
    String path, {
    api.TransportRequestOptions? options,
  }) async {
    writes++;
    started.complete();
    return await response.future as T;
  }
}

class _Store extends InMemoryTeacherOutboxStore {
  final started = Completer<void>();
  final pending = Completer<List<TeacherOutboxEntry>>();
  final bool defer;
  _Store(this.defer);
  @override
  Future<List<TeacherOutboxEntry>> listPending() async {
    if (defer) {
      started.complete();
      return pending.future;
    }
    return super.listPending();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final deferStore in [true, false]) {
    for (final failure in [false, true]) {
      test(
        'closing a mark save during ${deferStore ? 'outbox read' : 'API write'} ignores late ${failure ? 'failure' : 'response'}',
        () async {
          final transport = _Transport();
          final teacher = _Teacher();
          final year = _Year();
          final evaluations = LiveEvaluationsController(
            teacherContext: teacher,
            academicYear: year,
            schoolClient: () => api.createSchoolClient(transport),
          );
          final store = _Store(deferStore);
          var contexts = 0;
          final marks = LiveMarksController(
            evaluationId: 'evaluation',
            evaluations: evaluations,
            schoolClient: () => api.createSchoolClient(transport),
            outboxStore: store,
            outboxContext: () {
              contexts++;
              return null;
            },
          );
          marks.evaluation.fixture = const LiveEvaluationSummary(
            id: 'evaluation',
            title: 'Quiz',
            classGroupId: 'class',
            classSubjectId: 'subject',
            periodId: 'period',
            classLabel: 'Class',
            subjectLabel: 'Maths',
            gradedCount: 0,
            totalStudents: 2,
          );
          marks.students.fixture = const [
            LiveMarkRow(studentId: 'first', fullName: 'First', initials: 'F'),
            LiveMarkRow(studentId: 'second', fullName: 'Second', initials: 'S'),
          ];
          marks.editMark('first', const MarkDraft(text: '12'));
          marks.editMark('second', const MarkDraft(text: '14'));
          final completion = expectLater(marks.saveDraft(), completes);
          await (deferStore ? store.started.future : transport.started.future);
          final closing = marks.onClose();
          addTearDown(() => closing);
          if (deferStore) {
            if (failure) {
              store.pending.completeError(StateError('late outbox error'));
            } else {
              store.pending.complete([]);
            }
          } else {
            if (failure) {
              transport.response.completeError(StateError('late API error'));
            } else {
              transport.response.complete([]);
            }
          }
          await completion;
          expect(
            contexts,
            1,
            reason: 'A closed gradebook must not be consulted again',
          );
          expect(transport.writes, deferStore ? 0 : 1);
          await teacher.taughtClassSubjectIds.dispose();
        },
      );
    }
  }
}

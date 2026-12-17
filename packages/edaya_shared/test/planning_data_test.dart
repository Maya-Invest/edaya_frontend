import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_shared/src/api/planning_data.dart';
import 'package:flutter_test/flutter_test.dart';

class QueuedTransport implements Transport {
  QueuedTransport(this.responses);

  final List<Object?> responses;
  final paths = <String>[];
  final bodies = <Object?>[];

  @override
  Future<T> request<T>(
    String method,
    String path, {
    TransportRequestOptions? options,
  }) async {
    paths.add(path);
    bodies.add(options?.body);
    final next = responses.removeAt(0);
    if (next is Exception) {
      throw next;
    }
    return next as T;
  }
}

void main() {
  test(
    'teacher timetable uses one scoped query and preserves assessment anchors',
    () async {
      final transport = QueuedTransport([
        {
          'events': [
            {
              'id': 'exam-1',
              'kind': 'assessment',
              'classGroupId': 'class-1',
              'classSubjectId': 'subject-1',
              'title': 'Quiz',
              'subjectLabel': 'Mathematics',
              'startsAt': '2026-02-01T09:00:00Z',
              'endsAt': '2026-02-01T10:00:00Z',
            },
          ],
        },
      ]);
      final events = await fetchTeacherTimetableOccurrences(
        createSchoolClient(transport),
        'teacher-1',
        range: const PlanningDateRange(
          startDate: '2026-02-01',
          endDate: '2026-02-07',
        ),
      );
      expect(transport.paths, hasLength(1));
      expect(transport.paths.single, contains('get-teacher-timetable'));
      expect((transport.bodies.single as Map)['teacherId'], 'teacher-1');
      expect(events.single.subjectLabel, 'Mathematics');
      expect(events.single.attendanceAnchorPayload, {'assessmentId': 'exam-1'});
    },
  );

  test(
    'fetchClassTimetableOccurrences uses timetable query presentation fields',
    () async {
      final transport = QueuedTransport([
        {
          'events': [
            {
              'kind': 'lesson',
              'id': 'ls-1',
              'lessonSessionId': 'ls-1',
              'classGroupId': 'cg-1',
              'classSubjectId': 'cs-1',
              'startsAt': '2026-01-15T08:00:00.000Z',
              'endsAt': '2026-01-15T09:00:00.000Z',
              'title': 'Math',
              'subjectLabel': 'Mathematics',
              'teacherName': 'Ada Lovelace',
            },
          ],
        },
        [
          {'id': 'ls-1', 'classSubjectId': 'cs-1', 'status': 'pending'},
        ],
      ]);
      final client = createSchoolClient(transport);

      final occurrences = await fetchClassTimetableOccurrences(
        client,
        'cg-1',
        range: const PlanningDateRange(
          startDate: '2026-01-01',
          endDate: '2026-01-31',
        ),
        enrichStaffWorkspace: false,
      );

      expect(occurrences, hasLength(1));
      expect(occurrences.first.subjectLabel, 'Mathematics');
      expect(occurrences.first.teacherName, 'Ada Lovelace');
      expect(transport.responses, isEmpty);
    },
  );

  test('retired activity rows are ignored alongside assessments', () async {
    final transport = QueuedTransport([
      {
        'events': [
          for (final kind in ['activity', 'assessment'])
            {
              'kind': kind,
              'id': kind,
              'classGroupId': 'cg-1',
              'startsAt': '2026-01-15T10:00:00Z',
              'endsAt': '2026-01-15T11:00:00Z',
              'title': kind,
            },
        ],
      },
    ]);
    final occurrences = await fetchClassTimetableOccurrences(
      createSchoolClient(transport),
      'cg-1',
      enrichStaffWorkspace: false,
    );
    expect(occurrences.map((o) => o.kind), ['assessment']);
    expect(transport.responses, isEmpty);
  });
  test(
    'fetchClassTimetableOccurrences returns empty when loaders miss',
    () async {
      final transport = QueuedTransport([
        ApiError(404, const {}),
        ApiError(404, const {}),
        ApiError(404, const {}),
      ]);
      final client = createSchoolClient(transport);

      final occurrences = await fetchClassTimetableOccurrences(
        client,
        'cg-1',
        range: const PlanningDateRange(
          startDate: '2026-01-01',
          endDate: '2026-01-31',
        ),
      );

      expect(occurrences, isEmpty);
    },
  );
}

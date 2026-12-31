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
    'teacher timetable uses one scoped query and keeps assessments',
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
      expect(events.single.kind, 'assessment');
      expect(events.single.id, 'exam-1');
    },
  );
}

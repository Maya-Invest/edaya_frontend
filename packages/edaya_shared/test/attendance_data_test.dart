import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_shared/src/api/attendance_data.dart';
import 'package:flutter_test/flutter_test.dart';

class _QueuedAttendanceTransport implements Transport {
  _QueuedAttendanceTransport(this.responses);

  final List<Object?> responses;
  final bodies = <Object?>[];

  @override
  Future<T> request<T>(
    String method,
    String path, {
    TransportRequestOptions? options,
  }) async {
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
    'listAttendanceForOccurrence reads a lesson through its sheet',
    () async {
      final transport = _QueuedAttendanceTransport([
        const <Map<String, dynamic>>[],
      ]);
      final client = createSchoolClient(transport);

      final rows = await listAttendanceForOccurrence(
        client.attendance,
        kind: 'lesson',
        occurrenceId: 'sch-ci-6a-math-wed:2026-07-07',
      );

      expect(rows, isEmpty);
      expect(
        transport.bodies.single,
        containsPair('sheetId', {
          r'$in': ['lesson:sch-ci-6a-math-wed:2026-07-07'],
        }),
      );
      // Assessments have no attendance; nothing is read.
      expect(
        await listAttendanceForOccurrence(
          client.attendance,
          kind: 'assessment',
          occurrenceId: 'exam',
        ),
        isEmpty,
      );
      expect(transport.bodies, hasLength(1));
    },
  );
}

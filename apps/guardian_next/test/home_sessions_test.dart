import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:edaya_guardian_next/features/home/dashboard_controller.dart';
import 'package:flutter_test/flutter_test.dart';

class _HomeRequests implements Transport {
  final timetable = <Completer<Map<String, dynamic>>>[];
  final cards = <Completer<Map<String, dynamic>>>[];
  final days = <String?>[];
  final combined = <Completer<Map<String, dynamic>>>[];
  final cancellations = <Future<void>>[];

  @override
  Future<T> request<T>(
    String method,
    String path, {
    TransportRequestOptions? options,
  }) async {
    final reply = Completer<Map<String, dynamic>>();
    if (path.endsWith('/get-guardian-home')) {
      combined.add(reply);
      days.add((options!.body as Map)['day'] as String);
      cancellations.add(options.abortTrigger!);
    } else if (path.contains('/guardian/home/highlights')) {
      cards.add(reply);
      days.add(Uri.parse(path).queryParameters['day']);
    } else if (path.endsWith('/get-student-timetable')) {
      timetable.add(reply);
    } else {
      throw StateError(path);
    }
    return await reply.future as T;
  }
}

void main() {
  tz.initializeTimeZones();
  DashboardController controller(_HomeRequests reads) => DashboardController(
    client: createSchoolClient(reads),
    studentId: 'student',
    yearId: 'year',

    timeZone: 'America/Toronto',
  );
  final highlights = {
    'cards': {'balance': 42},
    'attendance': {'one': 'late'},
    'unavailable': ['progress'],
  };
  final schedule = {
    'events': [
      {
        'id': 'one',
        'kind': 'lesson',
        'classGroupId': 'class',
        'title': 'Math',
        'startsAt': '2026-11-12T14:00:00Z',
        'endsAt': '2026-11-12T15:00:00Z',
      },
    ],
  };
  tearDown(() => SchoolClock.sample = null);

  testWidgets(
    'one home read preserves partial errors and aborts hidden generations',
    (tester) async {
      SchoolClock.sample = DateTime.utc(2026, 11, 12, 14, 30);
      final reads = _HomeRequests();
      final home = DashboardController(
        client: createSchoolClient(reads),
        studentId: 'student',
        yearId: 'year',

        useWorkspaceQuery: true,
      );
      home.setVisible(true);
      expect(reads.days, ['2026-11-12']);
      expect(reads.cards, isEmpty);
      expect(reads.timetable, isEmpty);
      reads.combined.single.complete({...schedule, 'highlights': highlights});
      await tester.pump();
      expect(home.sessions.value!.single.id, 'one');
      expect(home.errors.value, {'progress'});
      unawaited(home.refresh());
      reads.combined.last.complete({'events': null, 'highlights': highlights});
      await tester.pump();
      expect(home.errors.value, {'sessions', 'progress'});
      expect(home.highlights.value['balance'], 42);
      unawaited(home.refresh());
      home.setVisible(false);
      await reads.cancellations.last;
      reads.combined.last.complete({...schedule, 'highlights': highlights});
      await tester.pump();
      expect(home.sessions.value, isNull);
    },
  );
  testWidgets(
    'timetable appears while cards load and a partial denial preserves it',
    (tester) async {
      SchoolClock.sample = DateTime.utc(2026, 11, 12, 14, 30);
      final reads = _HomeRequests(), home = controller(reads);
      home.setVisible(true);
      reads.timetable.single.complete(schedule);
      await tester.pump();
      expect(home.sessions.value!.single.id, 'one');
      expect(home.highlights.value, isEmpty);
      reads.cards.single.complete(highlights);
      await tester.pump();
      expect(home.errors.value, {'progress'});
      expect(home.attendance.value, {'one': 'late'});
      expect(home.sessions.value!.single.id, 'one');
      home.setVisible(false);
    },
  );

  testWidgets(
    'late responses cannot restore a revoked child or a hidden dashboard',
    (tester) async {
      final reads = _HomeRequests(), home = controller(reads);
      home.setVisible(true);
      reads.cards.first.completeError(ApiError(403, 'Guardian access changed'));
      await tester.pump();
      reads.timetable.first.complete(schedule);
      await tester.pump();
      expect(home.sessions.value, isNull);
      expect(home.errors.value, contains('sessions'));
      home.setVisible(false);
      home.setVisible(true);
      reads.cards.last.complete(highlights);
      await tester.pump();
      expect(home.highlights.value['balance'], 42);
      home.setVisible(false);
      reads.timetable.last.complete(schedule);
      await tester.pump();
      expect(home.sessions.value, isNull);
    },
  );

  testWidgets(
    'school midnight refreshes both sections with the new local date',
    (tester) async {
      SchoolClock.sample = DateTime.utc(2026, 11, 13, 4, 59, 59);
      final reads = _HomeRequests(), home = controller(reads);
      home.setVisible(true);
      reads.timetable.first.complete({'events': []});
      await tester.pump();
      expect(reads.days, ['2026-11-12']);
      SchoolClock.sample = DateTime.utc(2026, 11, 13, 5);
      await tester.pump(const Duration(seconds: 2));
      expect(reads.days, ['2026-11-12', '2026-11-13']);
      reads.cards.first.complete(highlights);
      reads.cards.last.complete({
        'cards': {},
        'attendance': {},
        'unavailable': [],
      });
      reads.timetable.last.complete({'events': []});
      await tester.pump();
      expect(home.attendance.value, isEmpty);
      expect(home.highlights.value, isEmpty);
      home.setVisible(false);
    },
  );
}

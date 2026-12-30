import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_guardian_next/features/home/home_figures_controller.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:timezone/data/latest.dart' as tz;

/// Answers each read from [replies]; an [ApiError] is thrown and a function
/// is given what was asked.
class _Replies implements Transport {
  final replies = <String, Object>{};
  final asked = <String, List<Object?>>{};

  @override
  Future<T> request<T>(
    String method,
    String path, {
    TransportRequestOptions? options,
  }) async {
    for (final MapEntry(key: name, value: reply) in replies.entries) {
      if (!path.contains(name)) continue;
      (asked[name] ??= []).add(options?.body ?? path);
      if (reply is ApiError) throw reply;
      if (reply is Object Function(String)) {
        return reply('$path ${options?.body}') as T;
      }
      return reply as T;
    }
    throw StateError(path);
  }
}

void main() {
  late _Replies api;
  late LevitScope scope;
  late HomeFiguresController home;

  setUpAll(tz.initializeTimeZones);
  setUp(() {
    SchoolClock.sample = DateTime.utc(2026, 11, 10, 23, 30);
    api = _Replies()
      ..replies.addAll({
        'guardian/fees/summary': {
          'outstanding': 59000,
          'expected': 114000,
          'paid': 55000,
          'overdueCount': 1,
          'currency': 'XOF',
        },
        'academic-periods': <dynamic>[
          {
            'id': 't2',
            'name': 'Trimestre 2',
            'startDate': '2027-01-04',
            'endDate': '2027-03-26',
          },
          {
            'id': 't1',
            'name': 'Trimestre 1',
            'startDate': '2026-09-14',
            'endDate': '2026-12-18',
          },
        ],
        'guardian/results/overview': {
          'average': 14,
          'state': 'provisional',
          'grading': null,
        },
        'get-student-timetable': {
          'events': [
            for (final (id, status, start) in [
              ('late', null, '2026-11-12T10:00:00Z'),
              ('cancelled', 'cancelled', '2026-11-12T08:00:00Z'),
              ('first', null, '2026-11-12T09:00:00Z'),
            ])
              {
                'id': id,
                'kind': 'lesson',
                'classGroupId': 'class',
                'title': id,
                'status': status,
                'startsAt': start,
                'endsAt': start.replaceFirst(':00:00', ':55:00'),
              },
          ],
        },
      });
    scope = LevitScope.root('figures');
    scope.put<HomeFiguresController>(
      () => HomeFiguresController(
        client: createSchoolClient(api),
        studentId: 'child',
        yearId: 'year',
        timeZone: 'Africa/Lagos',
      ),
    );
    home = scope.find<HomeFiguresController>();
  });
  tearDown(() async {
    SchoolClock.sample = null;
    await scope.dispose();
  });

  test('money, the current period and the coming week are read', () async {
    await home.load();
    expect(home.money.value?.outstanding, 59000);
    expect(home.money.value?.overdue, 1);
    expect(home.result.value?.period, 'Trimestre 1');
    expect(home.result.value?.average, 14);
    expect(home.result.value?.published, isFalse);
    expect(home.ahead.value.map((s) => s.id), ['first', 'late']);
  });

  test('a period without a result yet leaves the last one in view', () async {
    SchoolClock.sample = DateTime.utc(2027, 1, 11, 9);
    api.replies['guardian/results/overview'] = (String asked) =>
        asked.contains('t1')
        ? {'average': 12.5, 'state': 'published', 'grading': null}
        : {'average': null, 'state': 'provisional', 'grading': null};
    await home.load();
    expect(home.result.value?.periodId, 't1');
    expect(home.result.value?.average, 12.5);
    expect(home.result.value?.published, isTrue);
  });

  test('the coming week starts tomorrow on the school’s clock', () async {
    await home.load();
    // 23:30 UTC on the 10th is already the 11th in Lagos.
    final asked = '${api.asked['get-student-timetable']!.single}';
    expect(asked, contains('2026-11-12'));
    expect(asked, isNot(contains('2026-11-11')));
  });

  test('a refused read leaves only its own tile without a figure', () async {
    await home.load();
    api.replies['guardian/fees/summary'] = ApiError(403, 'refused');
    await home.load();
    expect(home.money.value, isNull);
    expect(home.result.value?.average, 14);
    expect(home.ahead.value, hasLength(2));
  });

  test('reads asked while one is running are not sent twice', () async {
    await Future.wait([home.load(), home.load()]);
    expect(api.asked['guardian/fees/summary'], hasLength(1));
  });
}

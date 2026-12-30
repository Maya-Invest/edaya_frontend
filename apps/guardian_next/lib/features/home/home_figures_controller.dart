import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/school_time.dart';
import '../calendar/models/calendar_session.dart';
import '../scolarite/period_results_controller.dart';

typedef HomeMoney = ({
  int outstanding,
  int expected,
  int paid,
  int overdue,
  String currency,
});

typedef HomeResult = ({
  double? average,
  Map<String, dynamic>? grading,
  bool published,
  String period,
  String periodId,
});

/// The figures behind the Home tiles that the highlights do not carry. Each is
/// read on its own, so a slow or refused one leaves only its tile without
/// a figure.
class HomeFiguresController extends LevitController {
  HomeFiguresController({
    required this.client,
    required this.studentId,
    required this.yearId,
    this.timeZone = 'UTC',
  });

  final SchoolClient client;
  final String studentId, yearId, timeZone;

  final _money = LxVar<HomeMoney?>(null, isSensitive: true);
  late final money = _money.asReadable;
  final _result = LxVar<HomeResult?>(null, isSensitive: true);
  late final result = _result.asReadable;
  final _ahead = LxVar<List<CalendarSession>>(const [], isSensitive: true);

  /// Lessons and assessments of the coming week, today excluded.
  late final ahead = _ahead.asReadable;

  Future<void>? _pending;

  Future<void> load() => _pending ??= Future.wait([
    _read(_readMoney, () => _money.value = null),
    _read(_readResult, () => _result.value = null),
    _read(_readAhead, () => _ahead.value = const []),
  ]).whenComplete(() => _pending = null);

  Future<void> _read(
    Future<void> Function() read,
    void Function() clear,
  ) async {
    try {
      await read().timeout(const Duration(seconds: 30));
    } on Object {
      // The tile falls back to what the highlights say.
      if (!isClosed) clear();
    }
  }

  Future<void> _readMoney() async {
    final data = await client.getGuardianFeesSummary({
      'studentId': studentId,
      'academicYearId': yearId,
    });
    if (isClosed) return;
    _money.value = (
      outstanding: data['outstanding'] as int,
      expected: data['expected'] as int,
      paid: data['paid'] as int,
      overdue: data['overdueCount'] as int,
      currency: data['currency'] as String,
    );
  }

  Future<void> _readResult() async {
    final periods = await client.academicPeriods.listAll({
      'academicYearId': yearId,
    });
    if (isClosed) return;
    periods.sort(byStartDate);
    final current = currentPeriod(periods, SchoolClock.of(scope).read());
    if (current == null) return;
    HomeResult? latest;
    // Early in a period there is nothing yet: the last result still counts.
    for (final period
        in periods.take(periods.indexOf(current) + 1).toList().reversed) {
      final id = period['id'] as String;
      final data = await readPeriodOverview(client, studentId, id);
      if (isClosed) return;
      final HomeResult result = (
        average: (data['average'] as num?)?.toDouble(),
        grading: (data['grading'] as Map?)?.cast<String, dynamic>(),
        published: data['state'] == 'published',
        period: period['name'] as String,
        periodId: id,
      );
      latest ??= result;
      if (result.average != null || result.published) {
        latest = result;
        break;
      }
    }
    _result.value = latest;
  }

  Future<void> _readAhead() async {
    final now = atSchool(SchoolClock.of(scope).read(), timeZone);
    String key(int days) => DateTime.utc(
      now.year,
      now.month,
      now.day + days,
    ).toIso8601String().substring(0, 10);
    final rows = await fetchStudentTimetableOccurrences(
      client,
      studentId,
      range: PlanningDateRange(startDate: key(1), endDate: key(7)),
    );
    if (isClosed) return;
    _ahead.value =
        [
            for (final row in rows)
              CalendarSession.fromOccurrence(row, timeZone: timeZone),
          ].where((s) => !s.cancelled).toList()
          ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  }
}

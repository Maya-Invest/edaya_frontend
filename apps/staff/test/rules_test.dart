import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app/places.dart';
import 'package:edaya_staff/core/csv.dart';
import 'package:edaya_staff/core/errors.dart';
import 'package:edaya_staff/core/json.dart' hide matches;
import 'package:edaya_staff/core/nav.dart';
import 'package:edaya_staff/core/school_today.dart';
import 'package:edaya_staff/features/onboarding/school/school_calendar.dart';
import 'package:edaya_staff/features/tools/import_text.dart';
import 'package:flutter_test/flutter_test.dart';

String en(String en, String fr) => en;
String fr(String en, String fr) => fr;

void main() {
  test('every old address of the Svelte app opens its new page', () {
    const moved = {
      '/': '/dashboard',
      '/classes/c1/subjects/s1?q=a#week': '/classes/c1/teaching/s1?q=a#week',
      '/configuration/tools/teacher-assignments?teacher=t1':
          '/school/teachers?view=assignments&teacher=t1',
      '/configuration/structure': '/configuration/structure/details',
      '/configuration/grade-levels': '/configuration/structure/details',
      '/configuration/grade-levels/l1': '/configuration/structure/details?id=l1',
      '/configuration/classes': '/configuration/structure/classes',
      '/configuration/classes/c1/assignments': '/configuration/structure/classes/c1/assignments',
      '/configuration/report-cards': '/configuration/structure/subjects',
      '/configuration/report-cards/m1?gradeLevel=l1':
          '/configuration/structure/subjects?gradeLevel=l1&level=l1',
      '/configuration/structure/details/report-cards/x': '/configuration/structure/subjects',
      '/configuration/subjects': '/configuration/structure/subjects',
      '/configuration/subjects/s1/progression': '/configuration/structure/subjects/s1/progression',
      '/configuration/structure/subjects/level/l1': '/configuration/structure/subjects?level=l1',
      '/configuration/structure/subjects/s1/logbook':
          '/configuration/structure/subjects/s1/progression',
      '/configuration/other': '/configuration',
      '/configuration/other/grade-scales?q=a': '/configuration/grade-scales?q=a',
      '/configuration/staff?q=aka': '/school/staff?q=aka',
      '/configuration/staff/p1': '/school/staff/p1',
      '/configuration/roles': '/school/staff',
      '/configuration/roles/p1': '/school/staff/p1/permissions',
      '/school/staff/p1/assignments': '/school/staff/p1/permissions',
      '/school/administration': '/configuration/school-preferences',
      '/school/teacher-assignments?teacher=t1': '/school/teachers?view=assignments&teacher=t1',
      '/configuration/tools/teacher-assignments': '/school/teachers?view=assignments',
      '/configuration/tools': '/configuration',
      '/configuration/tools?task=import': '/configuration/tools/imports',
      '/configuration/tools?task=import&taskStep=history':
          '/configuration/tools/imports?view=history',
      '/configuration/tools/finance-checks/x1': '/finance/checks/x1',
      '/school/marks-review': '/school/corrections?workflow=grades',
      '/school/corrections?correction=x1': '/school/corrections/x1',
      '/finance': '/finance/billing',
      '/finance/reconciliation': '/finance/checks',
      '/classes/c1/homework': '/classes/c1/evaluations?kind=homework',
      '/classes/c1/subjects/s1?q=a': '/classes/c1/teaching/s1?q=a',
      '/classes/c1': '/classes/c1/students',
    };
    final wrong = [
      for (final MapEntry(:key, :value) in moved.entries)
        if (legacyRedirect(Uri.parse(key)) case final to when to != value) '$key → $to, not $value',
    ];
    expect(wrong, isEmpty, reason: wrong.join('\n'));
  });

  test('a new address never moves', () {
    for (final path in [
      for (final place in Place.values) place.path,
      for (final setup in Setup.values) setup.path,
      for (final tab in ClassTab.values) '/classes/c1/${tab.path}',
    ]) {
      expect(legacyRedirect(Uri.parse(path)), isNull, reason: path);
    }
  });

  test('coming back after sign-in stays inside the application', () {
    expect(safeReturn('/classes/c1?periodId=t1'), '/classes/c1?periodId=t1');
    for (final bad in [
      null,
      'https://elsewhere.test',
      '//elsewhere.test',
      r'/\elsewhere.test',
      '/%2f%2felsewhere.test',
      '/login?returnTo=/login',
      '/problem?returnTo=/problem',
      '/onboarding?returnTo=/onboarding',
      '/a\nb',
    ]) {
      expect(safeReturn(bad), '/', reason: '$bad');
    }
  });

  test('a spreadsheet never runs what someone typed', () {
    expect(
      csvText([
        ['=1+1', '+225 07', '@x', '-cmd', '-12', 'a,b', 'say "hi"', null, 12],
      ]),
      '\'=1+1,\'+225 07,\'@x,\'-cmd,-12,"a,b","say ""hi""",,12',
    );
  });

  test('side-by-side reads report the real reason', () async {
    Object? caught;
    try {
      await (
        Future.value(1),
        Future<int>.error(ApiError(403, const {'code': 'forbidden'})),
        Future.value(3),
      ).wait;
    } catch (error) {
      caught = error;
    }
    expect(caught, isA<ParallelWaitError<Object?, Object?>>());
    expect(forbidden(caught!), isTrue);
    expect(describeRead(caught, en), 'You do not have access to this information.');
    expect(missing(caught), isFalse);
    expect(refused(caught), isTrue);
  });

  test('a lost answer never claims failure or success', () {
    final lost = TimeoutException('x');
    expect(describeError(lost, en), contains('may or may not be saved'));
    expect(describeError(lost, fr), contains('incertain'));
    expect(refused(lost), isFalse);
    expect(refused(ApiError(503, null)), isFalse);
  });

  test('a day belongs to the school, not to this computer', () {
    final late = DateTime.utc(2026, 12, 10, 23, 30);
    expect(schoolDay('Africa/Abidjan', at: late), '2026-12-10');
    expect(schoolDay('Africa/Douala', at: late), '2026-12-11');
    for (final zone in ['Dakar', 'Lome', 'Ouagadougou', 'Bamako', 'Kinshasa', 'Conakry']) {
      expect(schoolDay('Africa/$zone', at: DateTime.utc(2026, 12, 10, 12)), '2026-12-10');
    }
    expect(schoolDay('America/Montreal', at: late.add(const Duration(hours: 3))), '2026-12-10');
    expect(() => schoolDay('Nowhere/Town', at: late), throwsA(anything));
  });

  test('missing lists can be sorted', () {
    final empty = <String, dynamic>{};
    expect(empty.list('x')..sort((a, b) => 0), isEmpty);
    expect(empty.strings('x')..sort(), isEmpty);
  });

  test('a school set up in the holidays starts with the coming year', () {
    String start(int month, int day) =>
        SchoolCalendar.defaults(DateTime.utc(2026, month, day)).academicYearStart;
    expect(start(7, 3), '2025-09-01');
    expect(start(7, 4), '2026-09-01');
    expect(start(8, 24), '2026-09-01');
    expect(start(12, 31), '2026-09-01');
    expect(start(1, 5), '2025-09-01');
  });

  test('one is never written as several', () {
    expect(sideEffect('studentsEnrolled', 1, en), '1 student enrolled');
    expect(sideEffect('studentsEnrolled', 2, fr), '2 élèves inscrits');
    expect(sideEffect('unknown', 2, en), isNull);
  });
}

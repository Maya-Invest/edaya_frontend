import 'support/feature_fields.dart';
import 'dart:convert';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/attendance/daily_attendance_controller.dart';
import 'package:edaya_staff/features/attendance/register_controller.dart';
import 'package:edaya_staff/features/attendance/student_attendance_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'incidents_test.dart' show IncidentFixture;

const path = '/classes/class/attendance',
    day = '2026-09-17',
    sheet = 'daily:class:$day';

class AttendanceFixture extends IncidentFixture {
  bool daily = true, submitted = false, failSecond = false;
  int version = 2;
  final attendanceWrites = <Json>[];
  Map<String, String> statuses = {'s': 'absent'};
  Json get group => {
    'id': 'class',
    'schoolId': 'one',
    'academicYearId': 'y',
    'name': 'A',
    'attendanceMode': daily ? 'daily' : 'session',
  };
  Json record(String id) => {
    'id': 'mark-$id',
    'schoolId': 'one',
    'sheetId': sheet,
    'studentId': id,
    'status': statuses[id],
    'workflowVersion': 7,
    'justificationStatus': 'pending',
  };
  AttendanceFixture() {
    extraGrants.addAll([
      'ATTENDANCE_READ',
      'ATTENDANCE_RECORD',
      'ATTENDANCE_VALIDATE',
    ]);
    responses['/core/queries/get-staff-shell-supplement'] = (_) async => {
      'classes': [group],
      'counts': {'schoolId': 'one', 'studentCount': 2},
    };
    responses['/core/entities/class-groups/class'] = (_) async => group;
    responses['/core/queries/get-student-profile'] = (_) async => {
      'profile': {
        'student': {
          'id': 's',
          'firstName': 'Aline',
          'schoolId': 'one',
          'status': 'active',
        },
        'classId': 'class',
      },
    };
    responses['/core/students/history/attendance'] = (request) async {
      final more = request.url.queryParameters['cursor'] == 'older';
      return {
        'present': 0,
        'absent': 1,
        'late': 1,
        'items': [
          {
            'id': more ? 'old' : 'new',
            'date': day,
            'eventKind': 'daily',
            'status': more ? 'absent' : 'late',
          },
        ],
        'nextCursor': more ? null : 'older',
      };
    };
    responses['/core/queries/get-class-attendance-overview'] = (_) async => {
      'studentCount': 2,
      'days': [
        {
          'id': sheet,
          'date': '${day}T00:00:00.000Z',
          'recordedCount': statuses.length,
        },
      ],
    };
    responses['/core/queries/get-attendance-call'] = (r) async {
      final occurrence = jsonDecode(r.body)['occurrence'];
      return {
        'key': 'daily:class:${occurrence['date']}',
        'submitted': submitted,
        'version': version,
        'students': [
          {'id': 's', 'firstName': 'Aline'},
          {'id': 'b', 'firstName': 'Bernard'},
        ],
        'entries': [
          for (final e in statuses.entries)
            {'studentId': e.key, 'status': e.value, 'notes': 'School'},
        ],
        'records': [
          if (submitted)
            for (final id in statuses.keys) record(id),
        ],
      };
    };
    responses['/core/entities/attendance-records/mark-s'] = (_) async =>
        record('s');
    for (final op in [
      'submit-attendance',
      'save-attendance-draft',
      'correct-attendance-mark',
      'review-attendance-justification',
    ]) {
      responses['/core/commands/$op'] = (r) async {
        final Json body = jsonDecode(r.body);
        attendanceWrites.add({...body, 'op': op});
        if (op == 'correct-attendance-mark') {
          final id = body['recordId'].toString().split('-').last;
          if (id == 'b' && failSecond) throw StateError('offline');
          statuses[id] = body['status'];
        } else if (body['entries'] != null) {
          submitted = op == 'submit-attendance';
          statuses = {
            for (final e in rows(body['entries'])) e['studentId']: e['status'],
          };
          version++;
        }
        return {};
      };
    }
  }
}

RegisterController register(WidgetTester t) =>
    t.element(foreground(find.text('Aline'))).levit.find<RegisterController>();
void main() {
  for (final base in ['/school', '/classes/class']) {
    testWidgets('student attendance history and daily declaration in $base', (
      t,
    ) async {
      final f = AttendanceFixture();
      await f.open(
        t,
        '$base/students/s/attendance?modal=add-absence',
        phone: true,
      );
      final c = t
          .element(find.widgetWithText(FilledButton, 'Enregistrer'))
          .levit
          .find<StudentAttendanceController>();
      c.date.text = '31/02/2026';
      await c.save('fr');
      expect(c.error, 'date');
      c.date.text = '17/09/2026';
      c.change('late');
      await c.save('fr');
      await t.pumpAndSettle();
      expect(f.attendanceWrites.single['occurrence'], {
        'kind': 'daily',
        'classGroupId': 'class',
        'date': day,
      });
      expect(f.attendanceWrites.single['entries'].single['status'], 'late');
      final page = t
          .element(find.text('Afficher la suite'))
          .levit
          .find<StudentAttendanceController>();
      await page.loadMore();
      await t.pumpAndSettle();
      expect(page.items.length, 2);
      expect(page.more, false);
      expect(t.takeException(), isNull);
      await f.close(t);
    });
  }
  testWidgets('session mode student link cannot open a daily form', (t) async {
    final f = AttendanceFixture()..daily = false;
    await f.open(t, '/school/students/s/attendance?modal=add-absence');
    expect(find.text('Enregistrer'), findsNothing);
    expect(find.text('L’appel se fait par séance.'), findsOneWidget);
    await f.close(t);
  });
  testWidgets('daily list filters, date, read-only mode and PDF', (t) async {
    final f = AttendanceFixture()..daily = false;
    await f.open(t, '$path?completion=partial', phone: true);
    final c = t
        .element(find.text('17/09/2026'))
        .levit
        .find<DailyAttendanceController>();
    expect(c.canCreate, false);
    c.filter('marked');
    await t.pumpAndSettle();
    expect(c.matching, isEmpty);
    c.filter('all');
    await t.pumpAndSettle();
    await c.export(c.days.single, 'fr');
    expect(f.commands['request-document-issuance']!['sourceId'], 'class:$day');
    c.open(c.days.single);
    await t.pumpAndSettle();
    expect(register(t).canRecord, false);
    expect(t.takeException(), isNull);
    await f.close(t);
  });
  testWidgets(
    'legacy new roll call validates dates and blocks an existing call',
    (t) async {
      final f = AttendanceFixture();
      await f.open(t, '$path?task=create-roll-call');
      final c = register(t);
      expect(c.creating, true);
      c.date.text = '2026-02-30';
      c.updateDate('en');
      expect(c.error, 'date');
      c.date.text = day;
      c.updateDate('en');
      await t.pumpAndSettle();
      c.present();
      f.submitted = true;
      await c.save('en');
      expect(c.error, 'conflict');
      expect(f.attendanceWrites, isEmpty);
      await f.close(t);
    },
  );
  testWidgets(
    'single draft edit preserves existing notes, complete roster submits',
    (t) async {
      final f = AttendanceFixture();
      await f.open(
        t,
        '$path/$sheet?modal=record-attendance&modalTarget=s',
        phone: true,
      );
      final c = register(t);
      expect(c.editing('s'), true);
      c.mark('s', 'late');
      await c.save('fr');
      await t.pumpAndSettle();
      expect(f.attendanceWrites.first['op'], 'save-attendance-draft');
      expect(f.attendanceWrites.first['entries'].first['notes'], 'School');
      final second = register(t);
      second.present();
      await second.save('fr');
      await t.pumpAndSettle();
      expect(f.attendanceWrites.last['op'], 'submit-attendance');
      expect(f.statuses, {'s': 'late', 'b': 'present'});
      expect(t.takeException(), isNull);
      await f.close(t);
    },
  );
  testWidgets('failed correction stays in the affected pupil editor', (
    t,
  ) async {
    final f = AttendanceFixture()
      ..submitted = true
      ..failSecond = true
      ..statuses = {'s': 'absent', 'b': 'late'};
    await f.open(t, '$path/$sheet?modal=record-attendance&modalTarget=b');
    await t.tap(foreground(find.text('Présent')));
    await t.pumpAndSettle();
    await t.tap(foreground(find.text('Enregistrer')));
    await t.pumpAndSettle();
    final message = find.text('Échec de l’enregistrement. Réessayez.');
    expect(foreground(message), findsOneWidget);
    expect(message, findsOneWidget);
    await t.tap(foreground(find.text('Fermer')));
    await t.pumpAndSettle();
    await t.tap(find.text('Modifier').first);
    await t.pumpAndSettle();
    expect(foreground(find.text('Aline')), findsOneWidget);
    expect(message, findsNothing);
    await f.close(t);
  });
  testWidgets(
    'corrections retry only failed official marks with original request ID',
    (t) async {
      final f = AttendanceFixture()
        ..submitted = true
        ..failSecond = true
        ..statuses = {'s': 'absent', 'b': 'late'};
      await f.open(t, '$path/$sheet');
      final c = register(t);
      c.mark('s', 'present');
      c.mark('b', 'present');
      await c.save('en');
      expect(c.error, 'failed');
      f.failSecond = false;
      await c.save('en');
      await t.pumpAndSettle();
      expect(f.attendanceWrites.map((m) => m['recordId']), [
        'mark-s',
        'mark-b',
        'mark-b',
      ]);
      expect(
        f.attendanceWrites[1]['requestId'],
        f.attendanceWrites[2]['requestId'],
      );
      expect(f.attendanceWrites.last['expectedVersion'], 7);
      await f.close(t);
    },
  );
  testWidgets('justification review validates reason and sends daily anchor', (
    t,
  ) async {
    final f = AttendanceFixture()
      ..submitted = true
      ..statuses = {'s': 'absent', 'b': 'late'};
    await f.open(t, '$path/$sheet?modal=attendance-review&modalTarget=mark-s');
    final c = t
        .element(find.widgetWithText(FilledButton, 'Valider'))
        .levit
        .find<AttendanceReviewController>();
    await c.save();
    expect(f.attendanceWrites, isEmpty);
    c.reason.text = ' Sick ';
    await c.save();
    await t.pumpAndSettle();
    expect(f.attendanceWrites.single, {
      'studentId': 's',
      'attendanceId': sheet,
      'decision': 'excused',
      'reason': 'Sick',
      'notes': null,
      'op': 'review-attendance-justification',
    });
    await f.close(t);
  });
}

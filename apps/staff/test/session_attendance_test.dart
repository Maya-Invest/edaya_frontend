import 'support/feature_fields.dart';
import 'dart:convert';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/attendance/register_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'class_timetable_test.dart' show ScheduleFixture, path, week;

class SessionFixture extends ScheduleFixture {
  final commits = <Json>[];
  SessionFixture({bool daily = false}) {
    extraGrants.addAll([
      'ATTENDANCE_READ',
      'ATTENDANCE_RECORD',
      'ATTENDANCE_VALIDATE',
    ]);
    final group = {
      'id': 'g',
      'name': 'A',
      'schoolId': 'one',
      'academicYearId': 'y',
      'gradeLevelId': 'level',
      'attendanceMode': daily ? 'daily' : 'session',
    };
    responses['/core/entities/class-groups/g'] = (_) async => group;
    responses['/core/queries/get-staff-shell-supplement'] = (_) async => {
      'classes': [group],
      'counts': {'schoolId': 'one'},
    };
    responses['/core/queries/get-attendance-call'] = (r) async => {
      'key': 'lesson:lesson',
      'version': 4,
      'submitted': false,
      'students': [
        {'id': 'one', 'firstName': 'Aline'},
        {'id': 'two', 'firstName': 'Bernard'},
      ],
      'entries': [],
      'records': [],
    };
    for (final command in ['submit-attendance', 'save-attendance-draft']) {
      responses['/core/commands/$command'] = (r) async {
        commits.add({'command': command, ...jsonDecode(r.body)});
        return {};
      };
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();
  for (final single in [false, true]) {
    testWidgets(
      'a lesson attendance ${single ? "single edit" : "bulk edit"} respects its occurrence',
      (t) async {
        final f = SessionFixture();
        await f.open(t, '$path/lesson/attendance?$week', width: 360);
        var c = t
            .element(foreground(find.text('Aline')))
            .levit
            .find<RegisterController>();
        if (single) {
          c.edit('one');
        } else {
          c.openBulk();
        }
        await t.pumpAndSettle();
        c = t
            .element(foreground(find.text('Aline')))
            .levit
            .find<RegisterController>();
        expect(c.single, single);
        expect(c.bulk, !single);
        c.mark('one', 'absent');
        expect(c.canSave, single);
        if (!single) c.present();
        await c.save('en');
        await t.pumpAndSettle();
        expect(f.commits.single['occurrence'], {
          'kind': 'lesson',
          'lessonSessionId': 'lesson',
        });
        expect(f.commits.single['expectedVersion'], 4);
        expect(
          f.commits.single['command'],
          single ? 'save-attendance-draft' : 'submit-attendance',
        );
        expect(t.takeException(), isNull);
        await f.close(t);
      },
    );
  }
  testWidgets('daily mode shows attendance link but no lesson writes', (
    t,
  ) async {
    final f = SessionFixture(daily: true);
    await f.open(t, '$path/lesson/attendance?$week', width: 360);
    expect(find.text('Appel quotidien'), findsOneWidget);
    expect(find.text('Faire l’appel'), findsNothing);
    await f.close(t);
  });
}

import 'dart:convert';
import 'package:edaya_staff/app_shell/staff_app.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/incidents/incidents_controller.dart';
import 'package:edaya_staff/features/incidents/incident_editor_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'student_profile_test.dart' show StudentProfileFixture;

class IncidentFixture extends StudentProfileFixture {
  Json event = {
    'id': 'event',
    'schoolId': 'one',
    'classGroupId': 'class',
    'kind': 'minor_infraction',
    'date': '2026-05-15',
    'status': 'open',
    'title': 'Morning',
    'description': 'Notes',
  };
  int recordings = 0;
  bool failLink = false;
  IncidentFixture() {
    extraGrants.addAll([
      'DISCIPLINE_READ',
      'DISCIPLINE_MANAGE',
      'DISCIPLINE_CREATE',
      'DISCIPLINE_VALIDATE',
    ]);
    responses['/core/entities/incidents/list'] = (_) async => [event];
    responses['/core/entities/incidents/event'] = (_) async => event;
    responses['/core/entities/student-incident-involvements/list'] =
        (_) async => [
          {
            'id': 'link',
            'incidentId': 'event',
            'role': 'subject',
            'studentId': 's',
          },
        ];
    responses['/core/entities/students/list'] = (_) async => [
      {'id': 's', 'schoolId': 'one', 'firstName': 'Trial'},
    ];
    responses['/core/entities/enrollments/list'] = (_) async => [
      {'studentId': 's', 'classGroupId': 'class', 'academicYearId': 'y'},
    ];
    responses['/core/queries/get-incident-sanctions'] = (_) async => {
      'sanctions': [],
      'actions': [],
    };
    responses['/core/entities/disciplinary-actions/list'] = (_) async => [
      {
        'id': 'warning',
        'name': 'Warning',
        'kind': 'sanction',
        'schoolId': 'one',
      },
    ];
    responses['/core/staff/incidents/lesson-options'] = (_) async => {
      'items': [
        {'id': 'L', 'displayLabel': 'History'},
      ],
    };
    for (final action in [
      'record-incident',
      'add-student-involvement',
      'update-incident',
      'resolve-incident-with-outcomes',
      'remove-incident',
      'take-over-teacher-incident',
      'request-document-issuance',
    ]) {
      responses['/core/commands/$action'] = (r) async {
        commands[action] = jsonDecode(r.body);
        if (action == 'record-incident') recordings++;
        if (action == 'add-student-involvement' && failLink) {
          throw StateError('transient');
        }
        return {'status': 'requested'};
      };
    }
  }
  Future<void> open(WidgetTester t, String path, {bool phone = false}) async {
    if (phone) {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 750);
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    }
    await t.pumpWidget(
      LScope(
        lifecycle: lifecycle,
        configure: (scope) =>
            configureStaff(scope, createAuth: auth, initialLocation: path),
        child: const StaffApp(),
      ),
    );
    await t.pumpAndSettle();
  }
}

void main() {
  for (final base in ['/classes/class', '/school']) {
    testWidgets(
      '$base student incident history excludes unlinked incidents and peers',
      (t) async {
        final f = IncidentFixture()
          ..extraGrants.removeWhere(
            (key) => key.startsWith('DISCIPLINE_') && key != 'DISCIPLINE_READ',
          );
        f.responses['/core/entities/class-groups/class'] = (_) async => {
          'id': 'class',
          'name': 'A',
          'schoolId': 'one',
          'academicYearId': 'y',
        };
        f.responses['/core/entities/incidents/list'] = (_) async => [
          f.event,
          {...f.event, 'id': 'another', 'title': 'Undisclosed'},
        ];
        f.responses['/core/entities/student-incident-involvements/list'] =
            (_) async => [
              {'incidentId': 'event', 'studentId': 's', 'role': 'subject'},
              {'incidentId': 'event', 'studentId': 'peer', 'role': 'witness'},
              {'incidentId': 'another', 'studentId': 'peer', 'role': 'subject'},
            ];
        await f.open(
          t,
          '$base/students/s/incidents?modal=add-incident',
          phone: true,
        );
        final c = t
            .element(find.text('Morning'))
            .levit
            .find<IncidentsController>();
        expect(find.text('Undisclosed'), findsNothing);
        expect(c.data!.students, isEmpty);
        expect(c.data!.sanctions, isEmpty);
        expect(participants(c.data!.records.single).single['studentId'], 's');
        expect(find.text('Enregistrer'), findsNothing);
        expect(f.commands, isEmpty);
        await f.close(t);
      },
    );
  }

  testWidgets(
    'one civil day, class and status filters and guarded read-only register',
    (t) async {
      final f = IncidentFixture()
        ..extraGrants.removeWhere(
          (p) => p.startsWith('DISCIPLINE_') && p != 'DISCIPLINE_READ',
        );
      await f.open(
        t,
        '/school/events?modal=create&class=class&q=Trial',
        phone: true,
      );
      final c = t
          .element(find.text('Morning'))
          .levit
          .find<IncidentsController>();
      expect(c.action, null);
      expect(find.text('15/05/2026'), findsOneWidget);
      c.filter('severity', 'high');
      await t.pumpAndSettle();
      expect(c.matching, isEmpty);
      c.reset();
      await t.pumpAndSettle();
      expect(c.matching.length, 1);
      expect(t.takeException(), isNull);
      await f.close(t);
    },
  );
  testWidgets('class-bound lesson and edit retain the record', (t) async {
    final f = IncidentFixture();
    await f.open(t, '/school/events/event?modal=edit');
    final c = t
        .element(find.text('Enregistrer'))
        .levit
        .find<IncidentEditorController>();
    c.title.text = 'Edited';
    c.chooseLesson('L');
    await c.save('fr');
    await t.pumpAndSettle();
    expect(f.commands['update-incident']!['incidentId'], 'event');
    expect(f.commands['update-incident']!['lessonSessionId'], 'L');
    final page = t
        .element(find.text('Morning'))
        .levit
        .find<IncidentsController>();
    await page.perform('takeover', page.record!, 'fr');
    await t.pumpAndSettle();
    expect(f.commands['take-over-teacher-incident']!['incidentId'], 'event');
    page.form('delete');
    await t.pumpAndSettle();
    await page.perform('delete', page.record!, 'fr');
    await t.pumpAndSettle();
    expect(f.commands['remove-incident']!['incidentId'], 'event');
    await f.close(t);
  });
  testWidgets(
    'resolution requires ordered dates and keeps involvement identity',
    (t) async {
      final f = IncidentFixture();
      await f.open(t, '/school/events/event?modal=resolve', phone: true);
      final c = t
          .element(find.text('Notes de résolution'))
          .levit
          .find<IncidentEditorController>();
      c.update(c.drafts.first, 'sanction', 'warning');
      c.starts['link']!.text = '2026-05-16';
      c.ends['link']!.text = '2026-05-12';
      await c.save('en');
      expect(c.invalid, true);
      expect(f.commands, isEmpty);
      c.ends['link']!.text = '2026-05-18';
      c.resolution.text = 'Discussed';
      await c.save('en');
      await t.pumpAndSettle();
      final payload = f.commands['resolve-incident-with-outcomes']!;
      expect(payload['involvedStudents'].single['id'], 'link');
      expect(payload['sanctions'].single['studentId'], 's');
      expect(payload['resolutionNotes'], 'Discussed');
      expect(t.takeException(), isNull);
      await f.close(t);
    },
  );
  testWidgets(
    'student incident retries attachment alone, exports targeted PDF',
    (t) async {
      final f = IncidentFixture()..failLink = true;
      await f.open(t, '/school/students/s/incidents?modal=add-incident');
      final c = t
          .element(find.text('Enregistrer'))
          .levit
          .find<IncidentEditorController>();
      c.title.text = 'Trial';
      c.description.text = 'More';
      await c.save('en');
      expect(c.recorded, true);
      f.failLink = false;
      await c.save('en');
      await t.pumpAndSettle();
      expect(f.recordings, 1);
      expect(f.commands['add-student-involvement']!['studentId'], 's');
      final page = t
          .element(find.text('Morning'))
          .levit
          .find<IncidentsController>();
      await page.perform('pdf', page.data!.records.first, 'en');
      expect(
        f.commands['request-document-issuance']!['templateKey'],
        'incident-report.v1',
      );
      await f.close(t);
    },
  );
}

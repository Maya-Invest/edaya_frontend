import 'dart:convert';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/students/roster_controls.dart';
import 'package:edaya_staff/features/students/roster_documents_controller.dart';
import 'package:edaya_staff/features/students/profile/student_profile_controller.dart';
import 'package:edaya_staff/features/students/student_registration_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'student_profile_test.dart' show StudentProfileFixture, editor;

const list = '/classes/class/students';

class RosterFixture extends StudentProfileFixture {
  final queries = <Map<String, String>>[];
  final details = <Json>[];
  final rosters = <Json>[], cards = <Json>[];
  String classId = 'class';
  RosterFixture() {
    directory = (params) async {
      queries.add(params);
      return {
        'rows': [
          {
            'id': 's',
            'classId': classId,
            'status': 'active',
            'firstName': 'Trial',
            'lastName': 'Student',
            'enrollmentId': 'enr-s',
            'average': 17,
          },
        ],
        'total': 1,
      };
    };
    responses['/core/queries/get-student-profile'] = (r) async {
      details.add(jsonDecode(r.body));
      return {
        'profile': {
          'classId': classId,
          'student': {
            'schoolId': 'one',
            'id': 's',
            'firstName': 'Trial',
            'lastName': 'Student',
            'status': 'active',
          },
        },
      };
    };
    responses['/core/directory/class-roster/member-ids'] = (r) async {
      expect(r.url.queryParameters['classGroupId'], 'class');
      return {
        'studentIds': ['s', 'b'],
      };
    };
    responses['/core/commands/request-document-issuance'] = (r) async {
      rosters.add(jsonDecode(r.body));
      return {};
    };
    responses['/core/commands/request-document-issuance-batch'] = (r) async {
      cards.add(jsonDecode(r.body));
      return {
        'items': [
          {'sourceId': cards.length == 1 ? 's' : 'b', 'issuanceId': 'ok'},
        ],
      };
    };
  }
}

void main() {
  testWidgets(
    'moving a pupil closes the old class profile and retains prior placements',
    (t) async {
      final f = RosterFixture();
      f.responses['/core/queries/get-student-placement-history'] = (_) async =>
          {
            'classes': [
              {'id': 'class', 'schoolId': 'one', 'name': 'Class A'},
              {'id': 'old', 'schoolId': 'one', 'name': 'Previous class'},
            ],
            'enrollments': [
              {
                'id': 'older',
                'studentId': 's',
                'classGroupId': 'old',
                'academicYearId': 'prior',
                'status': 'completed',
              },
              {
                'id': 'enr-s',
                'studentId': 's',
                'classGroupId': 'class',
                'academicYearId': 'y',
                'status': 'active',
              },
            ],
          };
      f.responses['/core/queries/get-student-subject-enrollments'] =
          (_) async => {'enrollments': [], 'offerings': []};
      f.responses['/core/commands/transfer-student'] = (request) async {
        f.commands['transfer-student'] = jsonDecode(request.body);
        f.classId = 'other';
        f.directory = (_) async => {'rows': [], 'total': 0};
        return {};
      };
      final d = await f.mount(
        t,
        path: list,
        query: '/s/profile?q=Trial&modal=change-class',
      );
      final c = editor(t);
      final history = await c.profile.history();
      expect(history.map((r) => r['className']), contains('Previous class'));
      c.choose('classGroupId', 'other');
      await c.save('en');
      await t.pumpAndSettle();
      expect(f.commands['transfer-student']!['enrollmentId'], 'enr-s');
      expect(f.commands['transfer-student']!['nextClassGroupId'], 'other');
      expect(d.shell.router.address.toString(), '$list?q=Trial');
      expect(d.data!.records, isEmpty);
      expect(f.details.length, 1);
      expect(t.takeException(), isNull);
      await f.close(t);
    },
  );
  testWidgets(
    'class route overrides filters and retains enrollment and profile scope',
    (t) async {
      final f = RosterFixture();
      final d = await f.mount(
        t,
        path: list,
        query: '?class=other&view=list&q=Trial',
      );
      expect(d.classId, 'class');
      expect(f.queries.last['classGroupId'], 'class');
      expect(f.queries.last['view'], 'class-roster');
      expect(d.query.fields.containsKey('class'), false);
      d.open(d.data!.records.first);
      await t.pumpAndSettle();
      expect(d.shell.router.address.path, '$list/s/profile');
      expect(f.details.last['classScope'], {
        'classGroupId': 'class',
        'periodId': '',
      });
      final c = t
          .element(find.text('Awa Bamba'))
          .levit
          .find<StudentProfileController>();
      c.tab('enrollments');
      await t.pumpAndSettle();
      expect(d.shell.router.address.path, '$list/s/enrollments');
      expect(find.textContaining('Optional French'), findsOneWidget);
      c.close();
      await t.pumpAndSettle();
      expect(d.shell.router.address.path, list);
      expect(d.query.fields['q'], 'Trial');
      await f.close(t);
    },
  );
  testWidgets('roster retries only unissued cards with unchanged request IDs', (
    t,
  ) async {
    final f = RosterFixture();
    await f.mount(t, path: '/classes/class', query: '');
    final c = t
        .element(find.byType(RosterControls))
        .levit
        .find<RosterDocumentsController>();
    expect(find.text('Liste et cartes d’élève'), findsNothing);
    await t.tap(find.byTooltip('Actions du tableau'));
    await t.pumpAndSettle();
    await t.tap(find.text('Liste et cartes d’élève'));
    await t.pumpAndSettle();
    expect(c.remaining, 1);
    await c.request('fr');
    expect(c.remaining, 0);
    expect(f.rosters.length, 1);
    expect(f.cards.last['items'], [f.cards.first['items'][1]]);
    await f.close(t);
  });
  testWidgets(
    'bare class student keeps search while foreign class records are rejected',
    (t) async {
      final f = RosterFixture()..classId = 'other';
      final d = await f.mount(t, path: '$list/s', query: '?q=Trial');
      expect(d.shell.router.address.path, '$list/s/profile');
      expect(d.query.fields['q'], 'Trial');
      expect(d.denied, true);
      expect(find.text('Trial Student'), findsNothing);
      await f.close(t);
    },
  );
  testWidgets(
    'class registration preselects current class, even if not first',
    (t) async {
      final f = RosterFixture();
      f.responses['/core/entities/class-groups/list'] = (_) async => [
        for (final id in ['other', 'class'])
          {'schoolId': 'one', 'academicYearId': 'y', 'id': id, 'name': id},
      ];
      await f.mount(t, path: list, query: '?modal=create', phone: true);
      final c = t
          .element(find.text('Enregistrer'))
          .levit
          .find<StudentRegistrationController>();
      expect(c.classId, 'class');
      expect(t.takeException(), isNull);
      await f.close(t);
    },
  );
}

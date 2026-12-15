import 'dart:convert';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/class_teaching/class_teaching_controller.dart';
import 'package:edaya_staff/features/class_teaching/teaching_subject.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'teachers_test.dart' show TeacherFixture;

const teachingPath = '/classes/g/teaching';

class TeachingFixture extends TeacherFixture {
  TeachingFixture({bool edit = true}) {
    extraGrants.addAll([
      'CLASS_READ',
      'ACADEMIC_PROGRAM_READ',
      'CLASS_LOGBOOK_READ',
      if (edit) 'ACADEMIC_PROGRAM_MANAGE',
    ]);
    const context = {
      'schoolId': 'one',
      'academicYearId': 'y',
      'gradeLevelId': 'level',
    };
    responses['/core/entities/class-groups/list'] = (_) async => [
      {...context, 'id': 'g', 'name': 'Alpha'},
    ];
    responses['/core/entities/class-subjects/list'] = (_) async => [
      {
        'id': 'a',
        'subjectId': 'math',
        'classGroupId': 'g',
        'isOffered': offered,
        'participationRevision': revision,
        'completedPercentage': 80,
        'periodsPerWeek': 2,
      },
      {
        'id': 'b',
        'subjectId': 'arts',
        'classGroupId': 'g',
        'isOffered': true,
        'participationRevision': 3,
        'completedPercentage': 50,
      },
      {
        'id': 'foreign',
        'subjectId': 'arts',
        'classGroupId': 'elsewhere',
        'isOffered': true,
      },
    ];
    responses['/core/entities/subjects/list'] = (_) async => [
      {...context, 'id': 'math', 'categoryId': 'cat', 'name': 'Mathématiques'},
      {...context, 'id': 'arts', 'name': 'Arts Plastiques'},
    ];
    responses['/core/entities/subject-categories/list'] = (_) async => [
      {'id': 'cat', 'name': 'Scientifique', 'schoolId': 'one'},
    ];
    responses['/core/entities/subject-matters/list'] = (_) async => [
      {'id': 'chapter', 'subjectId': 'arts', 'estimatedHours': 8},
    ];
    responses['/core/entities/teacher-assignments/list'] = (_) async => [
      for (final end in [null, '2001-01-01T00:00:00Z'])
        {
          'id': 'a-$end',
          'teacherId': end == null ? 'active' : 'old',
          'classSubjectId': 'a',
          'academicYearId': 'y',
          'kind': 'subject',
          'status': 'active',
          'endsAt': end,
        },
    ];
    responses['/core/entities/teachers/list'] = (_) async => [
      for (final id in ['active', 'old'])
        {
          'id': id,
          'schoolId': 'one',
          'firstName': 'Awa',
          'lastName': id,
          'isActive': true,
        },
    ];
    responses['/core/commands/set-class-subject-offered'] = (r) async {
      final payload = jsonDecode(r.body) as Json;
      commands.add(('offer', payload));
      offered = payload['isOffered'];
      revision++;
      return {
        'id': 'a',
        'isOffered': offered,
        'participationRevision': revision,
      };
    };
  }
  bool offered = true;
  int revision = 1;
}

ClassTeachingController controller(WidgetTester t) =>
    t.element(find.text('Mathématiques')).levit.find<ClassTeachingController>();
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();
  testWidgets(
    'localized search, unfiltered average, current instructors and weekly fallback',
    (tester) async {
      final f = TeachingFixture();
      await f.open(tester, teachingPath);
      final c = controller(tester);
      expect(c.data!.subjects.length, 2);
      expect(c.overall, 65);
      c.type('science');
      expect(c.matches('en').single.instructors, 'Awa active');
      c.type('MathEmatiCS');
      expect(c.matches('en').single.hours, 2);
      c.type('plastiques');
      expect(c.matches('en').single.hours, 8);
      expect(c.overall, 65);
      c.type('Awa');
      c.submit('Awa');
      await tester.pumpAndSettle();
      expect(c.query, 'Awa');
      expect(find.textContaining('Awa active'), findsOneWidget);
      await f.close(tester);
    },
  );
  testWidgets(
    'confirmed withdrawal uses exact revision and suppresses duplicate submissions',
    (tester) async {
      final f = TeachingFixture();
      await f.open(tester, teachingPath);
      final c = controller(tester);
      TeachingSubject maths() =>
          c.data!.subjects.firstWhere((s) => s.id == 'a');
      final first = maths();
      await c.toggle(first);
      expect(c.confirming(first), true);
      expect(f.commands, isEmpty);
      c.cancel();
      await c.toggle(first);
      await Future.wait([c.toggle(first), c.toggle(first)]);
      await tester.pumpAndSettle();
      expect(f.commands.single.$2, {
        'classSubjectId': 'a',
        'isOffered': false,
        'expectedParticipationRevision': 1,
      });
      expect(maths().offered, false);
      await c.toggle(first);
      expect(f.commands.length, 1);
      await c.toggle(maths());
      await tester.pumpAndSettle();
      expect(f.commands.last.$2['expectedParticipationRevision'], 2);
      expect(maths().offered, true);
      await c.export('fr');
      expect(f.commands.last.$2['templateKey'], 'logbook.v1');
      expect(f.commands.last.$2['classGroupId'], 'g');
      await f.close(tester);
    },
  );
  testWidgets('read only cannot offer and compact layout supports 200% type', (
    tester,
  ) async {
    final f = TeachingFixture(edit: false);
    await f.open(tester, teachingPath, width: 320);
    final c = controller(tester);
    await c.toggle(c.data!.subjects.first);
    expect(f.commands, isEmpty);
    expect(find.byType(SwitchListTile), findsNothing);
    expect(tester.takeException(), isNull);
    await f.close(tester);
  });
  testWidgets(
    'foreign class blocks subject reads before querying assignments',
    (tester) async {
      final f = TeachingFixture();
      await f.open(tester, '/classes/foreign/teaching');
      expect(f.paths.any((p) => p.contains('class-subjects')), false);
      await f.close(tester);
    },
  );
}

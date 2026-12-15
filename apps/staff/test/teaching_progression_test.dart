import 'package:edaya_staff/features/class_teaching/teaching_progression_controller.dart';
import 'package:edaya_staff/features/class_teaching/class_teaching_controller.dart';
import 'package:edaya_staff/features/subject_catalog/subject_catalog_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'class_teaching_test.dart';

class Chapters extends TeachingFixture {
  Chapters({super.edit}) {
    extraGrants.add('ACADEMIC_CATALOG_READ');
    responses['/core/entities/subject-matters/list'] = (_) async => [
      {'subjectId': 'math', 'id': 'b', 'name': 'Second', 'sequenceOrder': 2},
      {
        'subjectId': 'math',
        'id': 'a',
        'name': 'First',
        'description': 'First',
        'sequenceOrder': 1,
      },
      {
        'subjectId': 'arts',
        'id': 'c',
        'name': 'Another subject',
        'sequenceOrder': 3,
      },
    ];
    responses['/core/entities/class-subject-matters/list'] = (_) async => [
      {'classSubjectId': 'a', 'subjectMatterId': 'a', 'status': 'completed'},
      {
        'classSubjectId': 'foreign',
        'subjectMatterId': 'a',
        'status': 'in_progress',
      },
      {'classSubjectId': 'a', 'subjectMatterId': 'b', 'status': 'in_progress'},
    ];
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();
  test('return targets accept only safe subject tabs and drop modal state', () {
    for (final bad in [
      'https://example.test/classes/a/teaching/b/students',
      '//example.test/classes/a/teaching/b/students',
      '/classes/a/teaching/b%2Ffoo/students',
      '/login',
    ]) {
      expect(teachingReturn(bad), isNull);
    }
    expect(
      teachingReturn(
        '/classes/a/teaching/b/students?q=A&modal=edit-subject&rosterAt=t',
      )?.toString(),
      '/classes/a/teaching/b/students?q=A&rosterAt=t',
    );
  });
  testWidgets(
    'progression uses only scoped chapter links and excludes duplicate descriptions',
    (tester) async {
      final f = Chapters();
      await f.open(tester, '$teachingPath/a/progression', width: 360);
      expect(find.text('First'), findsOneWidget);
      expect(find.text('Another subject'), findsNothing);
      final c = tester
          .element(find.text('First'))
          .levit
          .find<TeachingProgressionController>();
      expect(c.done, 1);
      expect(c.ongoing, 1);
      expect(c.data!.first.title, 'First');
      expect(c.manage, true);
      c.edit('edit-chapter', c.data!.first);
      await tester.pumpAndSettle();
      expect(
        c.page.shell.router.address.path,
        '/configuration/structure/subjects/math/progression',
      );
      expect(c.page.shell.router.address.queryParameters['modalTarget'], 'a');
      await f.close(tester);
    },
  );
  for (final path in ['/classes/g/subjects/a', '$teachingPath/a']) {
    testWidgets('alias $path preserves query and optionally scoped grants', (
      tester,
    ) async {
      final f = Chapters(edit: false);
      await f.open(tester, '$path?q=x&q=y&modal=delete-chapter&modalTarget=a');
      final c = tester
          .element(find.text('First'))
          .levit
          .find<TeachingProgressionController>();
      expect(c.manage, false);
      expect(c.page.shell.router.address.path, '$teachingPath/a/progression');
      expect(c.page.shell.router.address.queryParametersAll['q'], ['x', 'y']);
      c.edit('delete-chapter', c.data!.first);
      expect(f.commands, isEmpty);
      await f.close(tester);
    });
  }
  testWidgets('legacy list forwards class and repeated keys', (tester) async {
    final f = Chapters();
    await f.open(tester, '/classes/g/subjects?q=MATH&filter=a&filter=b');
    final c = tester
        .element(find.text('Mathématiques'))
        .levit
        .find<ClassTeachingController>();
    expect(c.uri.path, teachingPath);
    expect(c.uri.queryParametersAll['filter'], ['a', 'b']);
    await f.close(tester);
  });
}

import 'package:edaya_staff/features/students/grades/student_grades_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'attendance_test.dart' show AttendanceFixture;

class GradeHistoryFixture extends AttendanceFixture {
  final queries = <Map<String, String>>[];
  GradeHistoryFixture() {
    extraGrants.addAll(['GRADE_READ', 'ASSESSMENT_READ']);
    responses['/core/students/history/grades'] = (request) async {
      final query = request.url.queryParameters;
      queries.add(query);
      final older = query.containsKey('cursor');
      return {
        'graded': 1,
        'total': 2,
        'average': null,
        'subjects': [
          {
            'subject': 'Mathématiques',
            'average': null,
            'total': 2,
            'graded': 1,
          },
        ],
        'items': [
          {
            'id': older ? 'old' : 'new',
            'title': older ? 'Addition' : 'Subtraction',
            'subject': 'Mathématiques',
            'date': '2026-09-14',
            'score': older ? 8 : null,
            'outOf': 10,
            'coefficient': 2,
            'classGroupId': 'class',
            'assessmentId': 'e',
          },
        ],
        if (!older) 'nextCursor': 'old',
      };
    };
  }
}

void main() {
  for (final base in ['/school', '/classes/class']) {
    testWidgets('expand, page and clear grade subjects at $base', (
      tester,
    ) async {
      final f = GradeHistoryFixture();
      await f.open(
        tester,
        '$base/students/s/grades?q=Aya&subject=unknown',
        phone: true,
      );
      final c = tester
          .element(find.text('Mathématiques'))
          .levit
          .find<StudentGradesController>();
      expect(c.subject, isNull);
      expect(c.address.queryParameters['q'], 'Aya');
      expect(find.textContaining('Moyenne · — · '), findsOneWidget);
      c.toggle(c.groups.single);
      await tester.pumpAndSettle();
      expect(f.queries.last['subject'], 'Mathématiques');
      expect(find.text('À noter'), findsOneWidget);
      await c.loadMore();
      await tester.pumpAndSettle();
      expect(find.text('8.0 / 10'), findsOneWidget);
      expect(f.queries.last['cursor'], 'old');
      expect(c.manage, true);
      expect(tester.takeException(), isNull);
      await f.close(tester);
    });
  }
  testWidgets('grade read permission checked before history request', (
    tester,
  ) async {
    final f = GradeHistoryFixture()..extraGrants.remove('GRADE_READ');
    await f.open(tester, '/school/students/s/grades');
    expect(f.queries, isEmpty);
    expect(find.text('Accès refusé'), findsOneWidget);
    await f.close(tester);
  });
}

import 'dart:convert';

import 'package:edaya_staff/features/attendance/register_controller.dart';
import 'package:edaya_staff/features/class_timetable/session_logbook_controller.dart';
import 'package:edaya_staff/features/corrections/corrections_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';

import 'class_logbook_test.dart' show BookFixture, session;
import 'session_attendance_test.dart' show SessionFixture;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();
  testWidgets(
    'J09 lesson attendance and logbook correction share one session identity',
    (t) async {
      final f = BookFixture(locked: true), attendance = SessionFixture();
      f.extraGrants.addAll(
        attendance.extraGrants.where((k) => k.startsWith('ATTENDANCE_')),
      );
      for (final path in [
        '/core/entities/class-groups/g',
        '/core/queries/get-staff-shell-supplement',
        '/core/queries/get-attendance-call',
        '/core/commands/submit-attendance',
      ]) {
        f.responses[path] = attendance.responses[path]!;
      }
      await f.open(
        t,
        session.replaceFirst('logbook', 'attendance'),
        width: 360,
      );
      var call = t.element(find.text('Aline')).levit.find<RegisterController>();
      final router = call.shell.router;
      call.openBulk();
      await t.pumpAndSettle();
      call = t.element(find.text('Aline')).levit.find<RegisterController>();
      call.mark('one', 'absent');
      call.present();
      await call.save('en');
      await t.pumpAndSettle();
      final lessonId =
          attendance.commits.single['occurrence']['lessonSessionId'];
      router.open(Uri.parse(session));
      await t.pumpAndSettle();
      final book = t
          .element(find.textContaining('Fractions'))
          .levit
          .find<SessionLogbookController>();
      expect(book.data!.lesson.id, lessonId);
      expect(book.page.canAttend(book.event), true);
      expect(book.page.canAttend(book.page.data!.byId('quiz')!), false);
      expect(book.page.canLog(book.page.data!.byId('quiz')!), false);
      expect(book.page.canAttend(book.page.data!.byId('cancelled')!), false);
      book.edit();
      await t.pumpAndSettle();
      final edit = t
          .element(find.text('Fractions'))
          .levit
          .find<LogbookEditorController>();
      final before = edit.data!['official'];
      edit.content('Updated lesson');
      edit.reason('Chapter correction');
      await edit.save();
      await t.pumpAndSettle();
      final (operation, body) = f.writes.single;
      expect(operation, 'request-teacher-correction');
      expect(body['proposal']['targetId'], lessonId);
      final record = <String, dynamic>{
        'id': 'request',
        'schoolId': 'one',
        'status': 'pending',
        'workflow': 'logbook',
        'title': 'Geometry',
        'className': 'Alpha',
        'teacherName': 'Ada',
        'createdAt': '2026-12-15T11:00:00Z',
        'version': 1,
        'reason': body['reason'],
        'students': [],
        'revisions': [],
        'consequences': [],
        'before': before,
        'proposal': body['proposal'],
      };
      f.responses['/core/queries/list-teacher-corrections'] = (_) async => {
        'items': [record],
        'total': 1,
        'filters': {'classes': [], 'students': [], 'teachers': []},
      };
      f.responses['/core/queries/get-teacher-correction'] = (r) async {
        expectSync(jsonDecode(r.body)['correctionId'], 'request');
        return {
          'context': record,
          'correction': record,
          'history': [],
          'allowedActions': {},
          'original': {
            'fieldNames': {'chapter': 'Fractions'},
          },
        };
      };
      router.open(
        Uri.parse('/school/corrections?workflow=logbook&correction=request'),
      );
      await t.pumpAndSettle();
      final review = t
          .element(find.text('Chapter correction'))
          .levit
          .find<CorrectionsController>();
      expect(review.row!['proposal']['targetId'], lessonId);
      expect(find.textContaining('Updated lesson'), findsOneWidget);
      expect(find.textContaining('Original'), findsOneWidget);
      expect(f.writes.length, 1);
      await f.close(t);
    },
  );
}

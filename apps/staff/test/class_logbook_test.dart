import 'dart:convert';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/class_teaching/logbook_controller.dart';
import 'package:edaya_staff/features/class_timetable/session_logbook_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'class_timetable_test.dart' show ScheduleFixture;

const session = '/classes/g/timetable/lesson/logbook';
const teaching = '/classes/g/teaching/a/logbook';

class BookFixture extends ScheduleFixture {
  BookFixture({this.locked = false, this.author, this.manage = true}) {
    if (manage) {
      extraGrants.addAll(['CLASS_LOGBOOK_MANAGE', 'CLASS_LOGBOOK_VALIDATE']);
    }
    responses['/core/queries/get-class-logbook'] = (r) async {
      final id = jsonDecode(r.body)['classSubjectId'];
      return {
        'subjectMattersRaw': [
          {'id': 'chapter', 'subjectId': 'math', 'name': 'Fractions'},
        ],
        'classSubjectMattersRaw': [
          {'id': 'link', 'classSubjectId': id, 'subjectMatterId': 'chapter'},
        ],
        'classSubjectProgressRaw': [
          {
            'classSubjectMatterId': 'link',
            'lessonSessionId': 'lesson',
            'completed': true,
            'notes': 'Test note',
          },
        ],
        'lessonSessionsRaw': [
          {
            'id': 'lesson',
            'classGroupId': 'g',
            'classSubjectId': id,
            'startsAt': '2026-12-15T10:00:00Z',
            'displayLabel': 'Geometry',
            'sessionNote': 'Notes A',
          },
          {
            'id': 'foreign',
            'classGroupId': 'g2',
            'classSubjectId': id,
            'startsAt': '2026-12-15T10:00:00Z',
            'displayLabel': 'Forbidden',
          },
        ],
      };
    };
    responses['/core/queries/get-teacher-workflow-state'] = (r) async {
      final Json official = {
        ...jsonDecode(r.body)['proposal'],
        'sessionNote': jsonEncode({
          'edayaLogbook': {
            'content': 'Original',
            'objectives': ['Goals'],
            'homework': 'Task',
          },
        }),
      };
      return {
        'locked': locked,
        'version': 4,
        'official': official,
        'corrections': [
          if (author != null)
            {
              'id': 'request',
              'authorSubjectId': author,
              'status': 'pending',
              'reason': 'Prior',
              'version': 6,
              'proposal': official,
            },
        ],
      };
    };
    for (final cmd in [
      'save-teacher-logbook',
      'request-teacher-correction',
      'revise-teacher-correction',
      'validate-teacher-logbook',
    ]) {
      responses['/core/commands/$cmd'] = (r) async {
        writes.add((cmd, jsonDecode(r.body)));
        if (fail) throw StateError('simulated connection failure');
        if (cmd == 'validate-teacher-logbook') {
          return [
            {'lessonSessionId': 'lesson', 'locked': true},
          ];
        }
        return {};
      };
    }
  }
  final bool locked, manage;
  final String? author;
  bool fail = false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();
  testWidgets('subject logbook scoped and dated with one chapter title', (
    t,
  ) async {
    final f = BookFixture();
    await f.open(t, teaching, width: 360);
    expect(find.text('Forbidden'), findsNothing);
    expect(find.textContaining('Fractions'), findsOneWidget);
    final c = t
        .element(find.textContaining('Fractions'))
        .levit
        .find<TeachingLogbookController>();
    expect(c.entries.single.id, 'lesson');
    expect(c.entries.single.note.content, 'Notes A');
    await f.close(t);
  });
  testWidgets('validate lesson once only after explicit confirmation', (
    t,
  ) async {
    final f = BookFixture();
    await f.open(t, session);
    final c = t
        .element(find.textContaining('Fractions'))
        .levit
        .find<SessionLogbookController>();
    await c.lock();
    expect(f.writes, isEmpty);
    c.confirm(true);
    await Future.wait([c.lock(), c.lock()]);
    await t.pumpAndSettle();
    expect(f.writes.single.$1, 'validate-teacher-logbook');
    expect(f.writes.single.$2['lessonSessionIds'], ['lesson']);
    expect(c.status, EntryStatus.validated);
    await f.close(t);
  });
  for (final mode in ['save', 'request', 'revise']) {
    testWidgets(
      'lesson $mode preserves envelope, revision and retry identity',
      (t) async {
        final f = BookFixture(
          locked: mode != 'save',
          author: mode == 'revise' ? 'u' : null,
        );
        await f.open(t, session, width: 360);
        final book = t
            .element(find.textContaining('Fractions'))
            .levit
            .find<SessionLogbookController>();
        book.edit();
        await t.pumpAndSettle();
        final c = t
            .element(find.text('Fractions'))
            .levit
            .find<LogbookEditorController>();
        expect(c.ready, mode != 'request');
        c.reason('Corrected');
        c.content('New');
        expect(book.data!.chapters, {'link': 'Fractions'});
        c.include('link', true);
        c.change('link', done: true, text: 'done');
        f.fail = true;
        await c.save();
        await t.pumpAndSettle();
        expect(c.status, EntryStatus.failed);
        f.fail = false;
        await Future.wait([c.save(), c.save()]);
        await t.pumpAndSettle();
        expect(f.writes.length, 2);
        final (command, body) = f.writes.last;
        expect(
          command,
          mode == 'save' ? 'save-teacher-logbook' : '$mode-teacher-correction',
        );
        expect(body['requestId'], f.writes.first.$2['requestId']);
        expect(body['expectedVersion'], mode == 'revise' ? 6 : 4);
        expect(body['correctionId'], mode == 'revise' ? 'request' : null);
        final note = LessonNote(body['proposal']['sessionNote']);
        expect(note.content, 'New');
        expect(note.extras, ['Goals', 'Task']);
        expect(body['proposal']['progress'], [
          {'matterId': 'link', 'completed': true, 'notes': 'done'},
        ]);
        await f.close(t);
      },
    );
  }
  testWidgets('nonlesson and read-only subjects cannot invoke workflow', (
    t,
  ) async {
    final f = BookFixture(manage: false);
    await f.open(t, '$session?modal=session-logbook');
    expect(f.paths.any((p) => p.endsWith('get-teacher-workflow-state')), false);
    await f.close(t);
    final quiz = BookFixture();
    await quiz.open(t, session.replaceFirst('lesson', 'quiz'));
    expect(quiz.paths.any((p) => p.endsWith('get-class-logbook')), false);
    await quiz.close(t);
  });
  testWidgets('pending corrections cannot be overwritten by another author', (
    t,
  ) async {
    final f = BookFixture(locked: true, author: 'other');
    await f.open(t, '$session?modal=session-logbook');
    expect(find.textContaining('autre personne'), findsOneWidget);
    expect(f.writes, isEmpty);
    await f.close(t);
  });
}

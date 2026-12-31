import 'package:flutter_test/flutter_test.dart';

import 'live/pages.dart';
import 'recorded/tape.dart';
import 'support.dart';
import 'walk.dart';

/// Every page and every tab, from recorded answers.
void main() {
  final groups = {
    'day': dayPages,
    'class': classPages,
    'people and money': peoplePages,
    'set-up': setupPages,
  };
  for (final (who, language, size, dark) in const [
    ('a.kone', 'en', wide, false),
    ('a.kone', 'fr', narrow, true),
    ('p.gbe', 'fr', wide, false),
  ]) {
    for (final MapEntry(:key, :value) in groups.entries) {
      testWidgets(
        '$key pages: $who, $language, ${size.width.toInt()} wide${dark ? ', dark' : ''}',
        (tester) async {
          final tape = Tape(who);
          await openApp(
            tester,
            '/',
            session: tape.session,
            language: language,
            size: size,
            dark: dark,
          );
          await idle(tester);
          final wrong = await walk(tester, value, size: size);
          expect(tape.unknown, isEmpty, reason: 'not recorded:\n${tape.unknown.join('\n')}');
          expect(wrong, isEmpty, reason: wrong.join('\n'));
          expect(tape.sent, isEmpty, reason: 'looking must not change anything');
        },
      );
    }
  }

  testWidgets('text twice as large still fits a phone', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final tape = Tape('a.kone');
    await openApp(tester, '/', session: tape.session, language: 'fr', size: narrow);
    await idle(tester);
    final wrong = await walk(tester, const [
      '/dashboard',
      '/classes',
      '/classes/ci-6a/students',
      '/classes/ci-6a/timetable',
      '/classes/ci-6a/report-cards',
      '/school/guardians',
      '/school/messages',
      '/finance/billing',
      '/finance/payment',
      '/configuration',
      '/configuration/tools/imports',
      '/configuration/tools/imports?kind=students',
      '/configuration/tools/timetables?step=rules',
      '/configuration/period-grid',
    ], size: narrow);
    expect(wrong, isEmpty, reason: wrong.join('\n'));
  });
}

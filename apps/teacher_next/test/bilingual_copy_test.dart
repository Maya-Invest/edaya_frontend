import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/teacher_demo.dart';

void main() {
  useTeacherDemo();

  testWidgets('every page follows the language as soon as it changes', (
    tester,
  ) async {
    final router = await startTeacherDemo(tester);
    final settings = demoScope(tester).find<AppSettingsController>();
    for (final language in [LanguagePreference.en, LanguagePreference.fr]) {
      await settings.setLanguage(language);
      await settle(tester, 4);
      final tr = lookupAppLocalizations(Locale(language.name));
      final fr = language == LanguagePreference.fr;
      final pages = {
        '/home': fr ? 'Mes classes' : 'My classes',
        '/calendar': fr ? 'Cours passés' : 'Past lessons',
        '/calendar?tab=history': fr ? 'À compléter' : 'To finish',
        '/session/demo-math-a-lesson-1': fr
            ? 'Tous présents'
            : 'Everyone is here',
        '/session/demo-c-10-480?tab=logbook': fr
            ? 'Remplir le cahier'
            : 'Fill in the logbook',
        '/evaluations': fr ? 'Moyennes' : 'Averages',
        '/evaluations?assessment=demo-c-symetrie': fr
            ? '5 sur 8 notés'
            : '5 of 8 marked',
        '/progress': fr ? 'Programme' : 'Curriculum',
        '/classes/demo-class-b/attendance':
            '0/8 ${fr ? 'renseignés' : 'marked'}',
        '/classes/demo-class-a/discipline': tr.reportAnIncident,
        '/inbox': tr.newConversation,
        '/account': fr
            ? 'Tout votre travail est enregistré à l’école.'
            : 'All your work has reached the school.',
        '/account/profile': tr.lastNameLabel,
        '/evaluations/avis': tr.teacherTaskFamilyFeedback,
        '/report-cards': fr ? '5 appréciations sur 8' : '5 of 8 comments',
      };
      for (final MapEntry(key: path, value: text) in pages.entries) {
        router.go(path);
        await settle(tester, 3);
        await waitFor(tester, find.text(text));
        expect(tester.takeException(), isNull, reason: path);
      }
    }
  });
}

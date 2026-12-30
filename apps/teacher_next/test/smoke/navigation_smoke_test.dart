import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/src/features/settings/app_settings_models.dart'
    show ThemePreference;
import 'package:edaya_teacher_next/features/home/home_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/teacher_demo.dart';

void main() {
  useTeacherDemo();

  testWidgets('[teacher-v2.settings.persist] saves the theme from settings', (
    tester,
  ) async {
    final router = await startTeacherDemo(tester);
    router.go('/settings');
    await waitFor(tester, find.text('Thème'));
    await tapOn(tester, find.text('Thème'));
    await tapOn(tester, find.text('Sombre'));
    expect(
      demoScope(tester).find<AppSettingsController>().theme.value,
      ThemePreference.dark,
    );
    expect(
      Theme.of(tester.element(find.text('Thème').first)).brightness,
      Brightness.dark,
    );
  });

  testWidgets('[teacher-v2.classes.list] the old roster link opens Home', (
    tester,
  ) async {
    final router = await startTeacherDemo(tester);
    router.go('/classes');
    await settle(tester);
    expect(byKey('home-profile'), findsOneWidget);
    expect(router.state.uri.path, '/home');
  });

  for (final (name, size) in [
    ('phone', const Size(390, 844)),
    ('medium', const Size(800, 1024)),
    ('tablet', const Size(1200, 900)),
  ]) {
    testWidgets('Home leads everywhere and back on $name', (tester) async {
      final router = await startTeacherDemo(tester, size: size);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(NavigationRail), findsNothing);
      for (final (key, path) in [
        ('home-roll', '/session/demo-math-a-lesson-1'),
        ('home-profile', '/account'),
        ('home-calendar', '/calendar'),
        ('home-messages', '/inbox'),
        ('class-demo-math-c', '/classes/demo-class-c'),
      ]) {
        await tapOn(tester, byKey(key));
        expect(router.state.uri.path, path);
        expect(tester.takeException(), isNull, reason: path);
        router.pop();
        await settle(tester);
        expect(find.byType(HomePage).hitTestable(), findsOneWidget);
      }
    });
  }
}

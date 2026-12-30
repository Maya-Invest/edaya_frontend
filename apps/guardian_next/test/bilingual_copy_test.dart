import 'package:edaya_guardian_next/app/prototype_app_root.dart';
import 'package:edaya_guardian_next/mock/mock_store.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../tooling/flutter_integration/scope_cleanup.dart';

/// The app's own scope sits inside one that the test waits for.
Widget root(WidgetTester tester, Widget app) =>
    LScope(lifecycle: closedWithTest(tester), child: app);

void main() {
  testWidgets(
    '[guardian-v2.auth.language] changing language preserves sign-in progress and survives restart',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await AppSettingsController.preload();
      await tester.pumpWidget(
        root(tester, PrototypeAppRoot(store: MockStore())),
      );
      await tester.pumpAndSettle();

      final picker = find.byKey(const ValueKey('login-language'));
      Future<void> choose(String language) async {
        await tester.tap(picker);
        await tester.pumpAndSettle();
        await tester.tap(find.text(language));
        await tester.pumpAndSettle();
      }

      await tester.enterText(find.byType(TextField), 'guardian@example.test');
      await choose('Français');
      expect(find.text('Connexion'), findsOneWidget);
      expect(find.text('guardian@example.test'), findsOneWidget);
      await tester.tap(find.text('Envoyer le code'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '123456');
      await choose('English');
      expect(find.text('Verify your email'), findsOneWidget);
      expect(find.text('123456'), findsOneWidget);
      await choose('Français');

      await closeTestScopes(tester);
      await AppSettingsController.preload();
      await tester.pumpWidget(
        root(tester, PrototypeAppRoot(store: MockStore())),
      );
      await tester.pumpAndSettle();
      expect(find.text('FR'), findsOneWidget);
      expect(find.text('Connexion'), findsOneWidget);
    },
  );

  testWidgets('workspace screens update when the saved language changes', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await AppSettingsController.preload();
    await initializeDateFormatting();
    tester.platformDispatcher.localeTestValue = const Locale('es');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    await tester.pumpWidget(
      root(tester, PrototypeAppRoot(store: MockStore(), authenticated: true)),
    );
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(Scaffold).first);
    expect(context.tr.localeName, 'en');
    final router = GoRouter.of(context);
    final settings = context.levit.find<AppSettingsController>();
    for (final language in [LanguagePreference.en, LanguagePreference.fr]) {
      await settings.setLanguage(language);
      await tester.pumpAndSettle();
      final tr = lookupAppLocalizations(Locale(language.name));
      final fr = language == LanguagePreference.fr;
      final screens = {
        '/home': fr ? 'Dossier de l’enfant' : 'Child record',
        '/calendar': fr ? 'Présences' : 'Attendance',
        '/calendar?tab=history': fr ? 'Tous les cours' : 'All lessons',
        '/session/s1': fr ? 'Vu en classe' : 'Covered in class',
        '/session/missing': tr.sessionNotFound,
        '/scolarite/notes': tr.academicSubjects,
        '/scolarite/subject/Anglais/cahier': fr ? 'Cahier de texte' : 'Logbook',
        '/scolarite/progress': fr ? 'Programme' : 'Curriculum',
        '/fees': fr ? 'Reste à payer' : 'Left to pay',
        '/fees/fee/f1': fr ? 'Montant prévu' : 'Amount charged',
        '/fees/payment/p1': tr.paymentMethodBankTransfer,
        '/fees/payment/missing': tr.paymentNotFound,
        '/inbox/avis': tr.familyFeedbackEmpty,
        '/inbox/message/missing': tr.messageNotFound,
        '/account': fr ? 'Besoin d’aide ?' : 'Need help?',
        '/account/profile': tr.name,
        '/settings': fr ? 'Fuseau horaire' : 'Time zone',
      };
      for (final screen in screens.entries) {
        router.go(screen.key);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: screen.key);
        expect(
          find.text(screen.value),
          findsWidgets,
          reason:
              '${screen.key} should show "${screen.value}" in ${language.name}',
        );
      }
    }
  });
}

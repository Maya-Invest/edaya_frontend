import 'package:levit_flutter/levit_flutter.dart';
import 'dart:io' show Platform;
import 'package:flutter/services.dart';
import 'package:edaya_guardian_next/features/fees/payment_detail_page.dart';
import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'package:edaya_guardian_next/main.dart' as app;
import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('guardian screens follow the selected language', (tester) async {
    final store = await DemoStore.start(DemoRole.guardian);
    await store.close();
    // Add a refund to this test's isolated demo, alongside the normal receipt.
    final db = await openDatabase(
      '${await getDatabasesPath()}/edaya-demo-${store.id}.db',
    );
    try {
      final seed =
          jsonDecode((await db.query('school')).single['body'] as String)
              as Map;
      final payments = seed['payments'] as List;
      payments.add({
        ...Map<String, dynamic>.from(payments.first as Map),
        'id': 'test-refund',
        'kind': 'disbursement',
        'amount': 1000,
      });
      await db.update('school', {'body': jsonEncode(seed)}, where: 'id = 1');
    } finally {
      await db.close();
    }
    await app.main();
    Future<void> waitFor(bool Function() ready, String description) async {
      for (var i = 0; i < 120; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        if (ready()) return;
      }
      fail(
        '$description. Visible text: ${tester.widgetList<Text>(find.byType(Text)).map((text) => text.data).whereType<String>().join(" | ")}',
      );
    }

    await waitFor(
      () => find.byType(DemoFrame).evaluate().isNotEmpty,
      'Open demo',
    );
    final settings = tester
        .element(find.byType(MaterialApp).first)
        .levit
        .find<AppSettingsController>();
    final router = tester
        .element(find.byType(MaterialApp).first)
        .levit
        .find<GoRouter>();
    final channel = PushNotificationConfigs.guardian;
    final notifications = FcmPushNotificationService(
      config: channel,
      schoolClientFactory: tester
          .element(find.byType(MaterialApp).first)
          .levit
          .find<SchoolClientFactory>(),
    );
    if (Platform.isAndroid) await notifications.initialize();
    for (final language in [LanguagePreference.en, LanguagePreference.fr]) {
      await settings.setLanguage(language);
      await tester.pumpAndSettle();
      final tr = lookupAppLocalizations(Locale(language.name));
      final fr = language == LanguagePreference.fr;
      final screens = {
        '/calendar': fr ? 'Présences' : 'Attendance',
        '/attendance': tr.attendanceStatusPresent,
        '/fees': fr ? 'Reste à payer' : 'Left to pay',
        '/fees/payment/demo-amina-receipt': tr.downloadReceipt,
        '/fees/payment/test-refund': tr.paymentKindDisbursement,
        '/scolarite/progress': fr ? 'Programme' : 'Curriculum',
        '/child': tr.photo,
        '/inbox/avis/demo-amina-survey/demo-target-demo-amina-0?studentId=demo-amina':
            tr.familyFeedbackCannotAssess,
        '/account': fr ? 'Besoin d’aide ?' : 'Need help?',
        '/settings': tr.settingsTimezone,
      };
      for (final screen in screens.entries) {
        // Attendance is part of the line under each lesson.
        final label = screen.key == '/attendance'
            ? find.textContaining(' · ${screen.value}')
            : find.text(screen.value);
        router.go(screen.key);
        await tester.pumpAndSettle();
        await waitFor(
          () => label.evaluate().isNotEmpty,
          '${language.name} ${screen.key} should show "${screen.value}"',
        );
        expect(tester.element(label.first).tr.localeName, language.name);
        if (screen.key == '/scolarite/progress') {
          await waitFor(
            () => find.text('50 %').evaluate().isNotEmpty,
            'Demo subject progress',
          );
        }
        if (screen.key.endsWith('/test-refund')) {
          final detail = find.byType(PaymentDetailPage);
          expect(
            find.descendant(
              of: detail,
              matching: find.text(tr.paymentKindDisbursement),
            ),
            findsWidgets,
          );
          expect(
            find.descendant(
              of: detail,
              matching: find.text(tr.downloadReceipt),
            ),
            findsWidgets,
          );
          expect(find.text(tr.paymentReceipt), findsNothing);
        }
        if (screen.key.startsWith('/inbox/avis/')) {
          expect(
            find.text(
              language == LanguagePreference.fr
                  ? 'Les consignes des devoirs sont claires.'
                  : 'The homework instructions are clear.',
            ),
            findsOneWidget,
          );
          expect(
            find.text(
              language == LanguagePreference.fr
                  ? 'Évitez de nommer d’autres élèves.'
                  : 'Please avoid naming other students.',
            ),
            findsNothing,
          );
        }
        expect(tester.takeException(), isNull, reason: screen.key);
      }
      if (Platform.isAndroid) {
        const plugin = MethodChannel(
          'dexterous.com/flutter/local_notifications',
        );
        final channels = await plugin.invokeListMethod<dynamic>(
          'getNotificationChannels',
        );
        final stored = channels!.whereType<Map>().singleWhere(
          (row) => row['id'] == channel.androidChannelId,
        );
        expect(stored['description'], channel.androidChannelDescription);
      }
    }
    await notifications.dispose();
    final active =
        tester
                .element(find.byType(MaterialApp).first)
                .levit
                .find<SchoolClientFactory>()()
            as DemoSchoolClient;
    await tester.pumpWidget(const SizedBox.shrink());
    await active.store.erase();
  });
}

import 'package:edaya_guardian_next/app/grades.dart';
import 'package:edaya_guardian_next/app/money.dart';
import 'package:edaya_guardian_next/app/when.dart';
import 'package:edaya_guardian_next/features/fees/fee_widgets.dart';
import 'package:edaya_guardian_next/features/fees/models/student_charge_line.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

/// Reads the texts under [language], with every space made plain.
Future<List<String>> read(
  WidgetTester tester,
  String language,
  List<String> Function(BuildContext context) texts,
) async {
  late List<String> found;
  await tester.pumpWidget(
    MaterialApp(
      key: ValueKey(language),
      locale: Locale(language),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) {
          found = texts(context);
          return const SizedBox();
        },
      ),
    ),
  );
  return [
    for (final text in found) text.replaceAll(RegExp('[\u00a0\u202f]'), ' '),
  ];
}

Charge charge(ChargeStatus status, {int paid = 0, int left = 100}) => (
  id: 'fee',
  label: 'Cantine',
  due: null,
  expected: paid + left,
  paid: paid,
  left: left,
  currency: 'XOF',
  status: status,
);

void main() {
  setUpAll(initializeDateFormatting);

  final now = DateTime(2026, 11, 10, 23, 30);

  testWidgets('days are named as a family says them', (tester) async {
    List<String> days(BuildContext context) => [
      for (final day in [9, 10, 11, 13, 5])
        distanceText(context, DateTime(2026, 11, day), now),
    ];
    expect(await read(tester, 'fr', days), [
      'hier',
      'aujourd’hui',
      'demain',
      'dans 3 jours',
      'il y a 5 jours',
    ]);
    expect(await read(tester, 'en', days), [
      'yesterday',
      'today',
      'tomorrow',
      'in 3 days',
      '5 days ago',
    ]);
  });

  test('a day count ignores the hour and a clock change', () {
    expect(daysUntil(DateTime(2026, 11, 11, 0, 5), now), 1);
    expect(daysUntil(DateTime(2026, 3, 30), DateTime(2026, 3, 28)), 2);
  });

  testWidgets('CFA francs read as FCFA with a space in both languages', (
    tester,
  ) async {
    List<String> amounts(BuildContext context) => [
      moneyText(context, 59000, 'XOF'),
      moneyText(context, 1000, 'XAF'),
      moneyText(context, 150000, 'EUR'),
    ];
    expect(await read(tester, 'fr', amounts), [
      '59 000 FCFA',
      '1 000 FCFA',
      '1 500,00 €',
    ]);
    expect(await read(tester, 'en', amounts), [
      'FCFA 59,000',
      'FCFA 1,000',
      '€1,500.00',
    ]);
  });

  testWidgets('a due date is closer, then late', (tester) async {
    expect(
      await read(
        tester,
        'fr',
        (context) => [
          dueText(context, null, now),
          dueText(context, DateTime(2026, 11, 5), now),
          dueText(context, DateTime(2026, 11, 12), now),
          dueText(context, DateTime(2026, 12, 5), now),
        ],
      ),
      [
        'Sans échéance',
        'Attendu le jeu. 5 nov.',
        'À payer jeu. 12 nov. · dans 2 jours',
        'À payer le sam. 5 déc.',
      ],
    );
  });

  test('nothing is asked for a settled, waived or cancelled line', () {
    expect(chargeSettled(charge(ChargeStatus.overdue)), isFalse);
    expect(chargeSettled(charge(ChargeStatus.partial, paid: 40)), isFalse);
    expect(chargeSettled(charge(ChargeStatus.waived)), isTrue);
    expect(chargeSettled(charge(ChargeStatus.cancelled)), isTrue);
    expect(chargeSettled(charge(ChargeStatus.paid, left: 0)), isTrue);
    expect(chargeShare(charge(ChargeStatus.partial, paid: 25, left: 75)), .25);
    expect(chargeShare(charge(ChargeStatus.paid, left: 0)), 0);
  });

  testWidgets('a grade keeps the scale the school applied', (tester) async {
    late GradeParts? average, official, unusable;
    await read(tester, 'fr', (context) {
      average = gradeParts(context, {'average': 14.5});
      official = gradeParts(context, {
        'average': 14.5,
        'grading': {
          'reportedValue': 7.25,
          'maximum': 10,
          'decimalPlaces': 1,
          'mention': {'label': ' Bien '},
        },
      });
      unusable = gradeParts(context, {'score': null});
      return [];
    });
    expect(average?.value, '14,50');
    expect(average?.scale, '/ 20');
    expect(average?.share, .725);
    expect(official?.scale, '/ 10');
    expect(official?.mention, 'Bien');
    expect(official?.share, .725);
    expect(unusable, isNull);
  });
}

import 'dart:math' as math;

import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/widgets.dart';

import '../features/fees/models/fee_formatting.dart';
import '../features/fees/models/money_amount.dart';

/// An amount as a family writes it: CFA francs are "FCFA", not "XOF".
String moneyText(BuildContext context, int minor, String currency) =>
    formatMoney(minor, currency, context.tr.localeName).replaceFirstMapped(
      RegExp(r'(?:XOF|XAF)(\d)?'),
      // A symbol of several letters needs a space before the figure.
      (match) => match[1] == null ? 'FCFA' : 'FCFA\u00a0${match[1]}',
    );

/// The sample store counts in whole units.
int minorUnits(num major, String currency) =>
    (major * math.pow(10, currencyFractionDigits(currency))).round();

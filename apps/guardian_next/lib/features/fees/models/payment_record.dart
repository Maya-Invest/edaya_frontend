import 'package:edaya_shared/edaya_shared.dart';

import 'money_amount.dart';

class PaymentRecord {
  const PaymentRecord({
    required this.id,
    required this.feeLabel,
    required this.amount,
    required this.currency,
    required this.paymentDate,
    required this.method,

    this.kind = 'receipt',
    this.reference,
  });

  factory PaymentRecord.fromJson(
    Map<String, dynamic> json, {
    required String feeLabel,
    String? currency,
  }) {
    final amount = json['amount'];
    final embeddedCurrency = amount is Map ? amount['currency'] : null;
    final recordCurrency = requireFinanceCurrency(
      json['currency'] ?? embeddedCurrency ?? currency,
    );
    if (currency != null && currency != recordCurrency) {
      throw const FormatException(
        'Payment currency does not match the school currency',
      );
    }
    return PaymentRecord(
      id: json['id'] as String,
      feeLabel: feeLabel,
      amount: parseMinorUnits(json['amount']),
      currency: recordCurrency,
      paymentDate: parseApiDateTime(json['paymentDate']) ?? DateTime.now(),
      method: json['method'] as String? ?? 'other',

      kind: json['kind'] as String? ?? 'receipt',
      reference: json['reference'] as String?,
    );
  }

  final String id;
  final String feeLabel;
  final int amount;
  final String currency;
  final DateTime paymentDate;
  final String method;

  final String kind;
  final String? reference;
}

class FeesSummary {
  const FeesSummary({required this.outstanding, required this.currency});

  factory FeesSummary.fromJson(Map<String, dynamic> json) {
    return FeesSummary(
      outstanding: parseMinorUnits(json['outstanding']),

      currency: requireFinanceCurrency(json['currency']),
    );
  }

  final int outstanding;

  final String currency;
}

String paymentDisplayLabel(Object? kind, Iterable<String> labels) {
  if (labels.isNotEmpty) {
    return labels.join(', ');
  }
  return kind == 'disbursement'
      ? systemL10n().paymentKindDisbursement
      : systemL10n().paymentKindReceipt;
}

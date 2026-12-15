import 'dart:math';

import 'package:edaya_staff/common/models/finance_amount.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/models/school_today.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'finance_editor.dart';

const paymentMethods = [
  'cash',
  'card',
  'bank_transfer',
  'mobile_money',
  'other',
];
typedef PaymentData = ({List<Json> charges, String? account, int available});

/// One pupil per draft. The ledger creates a new scoped form on selection.
class PaymentController extends FinanceEditor<PaymentData> {
  PaymentController(
    super.shell,
    super.confirm,
    super.cancel,
    super.saved,
    this.student,
    this.visible, {
    this.chargeId,
    this.refund = false,
  });
  final Json student;
  final String? chargeId;
  final bool Function() visible;
  final bool refund;
  final _selected = LxVar(<String>{}, isSensitive: true);
  late Set<String> _original;
  @override
  bool get active =>
      current &&
      visible() &&
      service.readable &&
      service.scoped(refund ? 'PAYMENT_REVERSE' : 'PAYMENT_RECORD', student);
  bool get mayApply => !refund && service.scoped('PAYMENT_ALLOCATE', student);
  @override
  Map<String, String> initial() {
    final amount = refund
        ? money.input(student['availableCredit'])
        : chargeId == null
        ? null
        : money.input(student['remaining']);
    _original = {if (chargeId != null && mayApply) chargeId!};
    _selected.value = _original;
    return {
      'mode': mayApply ? 'targeted' : 'account_only',
      'amount': amount ?? '',
      'date': schoolToday(work),
      'method': 'cash',
      'reference': '',
      'notes': '',
      if (chargeId != null && mayApply) 'target-$chargeId': amount!,
    };
  }

  @override
  Future<PaymentData> read(LevitTaskContext task) async {
    if (!active) throw StateError('Inactive payment');
    if (refund) {
      return (
        charges: <Json>[],
        account: student['accountId'] as String,
        available: student['availableCredit'] as int,
      );
    }
    final result = await service.paymentData(student, () {
      task.throwIfCancelled();
      return active;
    }, abortTrigger: task.cancelled);
    if (chargeId != null &&
        !result.charges.any(
          (c) => c['id'] == chargeId && c['remaining'] == student['remaining'],
        )) {
      throw const FormatException('Charge changed');
    }
    return result;
  }

  String get mode =>
      data != null && debts.isEmpty ? 'account_only' : value('mode');
  List<Json> get debts => data?.charges ?? [];
  int get received => money.parse(value('amount')) ?? 0;
  int get available => data?.available ?? 0;
  bool get validAmount =>
      received > 0 &&
      (refund
          ? received <= available
          : received <= FinanceAmount.max - available);
  bool get validDate => SchoolDates.civil(value('date')) != null;
  bool selected(String id) => _selected.value.contains(id);
  @override
  bool get dirty =>
      super.dirty ||
      _selected.value.length != _original.length ||
      !_original.every(selected);
  void toggle(Json row) {
    if (locked || !mayApply || !debts.contains(row)) return;
    final id = row['id'] as String;
    final values = {..._selected.value};
    if (!values.remove(id)) {
      final text = money.input(min(row['remaining'] as int, max(0, credit)));
      change('target-$id', text);
      field('target-$id').text = text;
      values.add(id);
    } else {
      change('target-$id', '');
    }
    _selected.value = values;
  }

  int target(Json row) => money.parse(value('target-${row["id"]}')) ?? 0;
  bool targetValid(Json row) =>
      target(row) > 0 && target(row) <= row['remaining'];
  List<Json> get lines {
    if (mode == 'account_only') return [];
    var funds = received + available;
    final list = <Json>[];
    for (final row in debts) {
      final amount = mode == 'fifo'
          ? min(row['remaining'] as int, funds)
          : target(row);
      if (mode == 'fifo' ? amount > 0 : selected(row['id'])) {
        list.add({
          'chargeId': row['id'],
          'amount': amount,
          'label': row['label'],
        });
        funds -= amount;
      }
    }
    return list;
  }

  int get credit => refund
      ? available - received
      : available +
            received -
            lines.fold<int>(0, (n, line) => n + (line['amount'] as int));
  @override
  bool get valid =>
      validAmount &&
      validDate &&
      paymentMethods.contains(value('method')) &&
      credit >= 0 &&
      switch (mode) {
        'account_only' => true,
        'fifo' => mayApply,
        'targeted' =>
          mayApply &&
              lines.isNotEmpty &&
              debts.where((c) => selected(c['id'])).every(targetValid),
        _ => false,
      };
  @override
  Json payload(String request) => {
    'id': request,
    if (data?.account != null)
      'accountId': data!.account
    else ...{
      'studentId': student['studentId'],
      'academicYearId': work.yearId,
    },
    'amount': received,
    'paymentDate': value('date'),
    'method': value('method'),
    for (final key in ['reference', 'notes'])
      if (value(key).isNotEmpty) key: value(key),
    if (!refund)
      'allocation': {
        'mode': mode,
        if (mode == 'targeted')
          'targets': [
            for (final line in lines)
              {'chargeId': line['chargeId'], 'amount': line['amount']},
          ],
      },
  };
  @override
  Future<void> send(Json body) => service.record(student, body, refund: refund);
}

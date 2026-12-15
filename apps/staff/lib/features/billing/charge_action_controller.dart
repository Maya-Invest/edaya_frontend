import 'dart:async';
import 'dart:math';

import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';

import 'charge_controller.dart';
import 'finance_editor.dart';

class ChargeActionController extends FinanceEditor<List<Json>>
    with LevitTimeMixin {
  ChargeActionController(
    this.charge,
    this.mode,
    Future<bool> Function(BuildContext) confirm,
  ) : super(charge.parent.shell, confirm, charge.parent.close, charge.saved);
  final ChargeController charge;
  final ChargeAction mode;
  final _preview = LxVar<Json?>(null, isSensitive: true);
  final _checking = LxVar(false);
  final _failed = LxVar(false);
  int _version = 0;
  Json? get preview => _preview.value;
  bool get checking => _checking.value;
  bool get failed => _failed.value;
  bool get applying => mode == ChargeAction.allocate;
  bool get releasing => mode == ChargeAction.unallocate;
  bool get fifo => value('allocation') == 'fifo';
  int get limit => applying ? min(charge.balance, charge.due) : charge.due;
  bool get needsAmount =>
      applying && !fifo ||
      mode == ChargeAction.adjust ||
      mode == ChargeAction.waive;
  bool get needsReason => !applying && !releasing;
  int? get amount => money.parse(value('amount'));
  bool get validAmount =>
      !needsAmount ||
      mode == ChargeAction.waive && value('amount').isEmpty ||
      (amount ?? 0) > 0 && amount! <= limit;
  Json? get selected =>
      data?.where((row) => row['id'] == value('selection')).firstOrNull ??
      (value('selection').isEmpty ? data?.firstOrNull : null);
  @override
  Map<String, String> initial() => {
    'allocation': 'targeted',
    'amount': applying ? money.input(limit) : '',
    'reason': '',
  };
  @override
  bool get active => current && charge.action == mode && charge.allowed(mode);
  @override
  bool get valid =>
      mode != ChargeAction.payment &&
      validAmount &&
      (!needsReason || value('reason').isNotEmpty) &&
      (!releasing || selected != null) &&
      (!applying ||
          preview != null &&
              rows(preview!['allocations']).isNotEmpty &&
              !checking);
  @override
  Future<List<Json>> read(LevitTaskContext task) async {
    if (!active) throw StateError('Inactive draft');
    if (applying) unawaited(check());
    if (!releasing) return [];
    final history = await service.history(
      charge.charge,
      abortTrigger: task.cancelled,
    );
    return service.settled(history, chargeId: charge.id);
  }

  @override
  void change(String key, String input) {
    if (locked) return;
    super.change(key, input);
    if (applying) {
      _version++;
      _preview.value = null;
      _checking.value = false;
      _failed.value = false;
      cancelTimer('preview');
      if (validAmount) {
        debounce('preview', const Duration(milliseconds: 220), check);
      }
    }
  }

  Future<void> check() async {
    if (!active || !applying || !validAmount || locked) return;
    final version = ++_version;
    _checking.value = true;
    _failed.value = false;
    _preview.value = null;
    await runLatestOrNull<void>('preview', (task) async {
      bool valid() => active && !task.isCancelled && version == _version;
      try {
        final response = await service.allocationPreview(charge.charge, plan);
        if (valid()) _preview.value = response;
      } catch (_) {
        if (valid()) _failed.value = true;
      } finally {
        if (valid()) _checking.value = false;
      }
    }, metadata: privateTask);
  }

  Json get plan => fifo
      ? {'mode': 'fifo'}
      : {
          'mode': 'targeted',
          'targets': [
            {'chargeId': charge.id, 'amount': amount},
          ],
        };
  @override
  Json payload(String request) => switch (mode) {
    ChargeAction.allocate => {
      'id': request,
      'accountId': charge.charge['accountId'],
      'allocation': plan,
    },
    ChargeAction.unallocate => {'allocationId': selected!['id']},
    _ => {
      'chargeId': charge.id,
      'requestId': request,
      'reason': value('reason'),
      if (mode == ChargeAction.adjust) 'adjustmentAmount': amount,
      if (mode == ChargeAction.waive && amount != null) 'waiverAmount': amount,
    },
  };
  @override
  Future<void> send(Json body) =>
      service.modify(mode.name, charge.charge, body);
}

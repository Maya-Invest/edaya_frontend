import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'charge_controller.dart';

typedef ChargeActivityData = ({
  List<Json> entries,
  List<Json> events,
  int paid,
});

class ChargeActivityController extends ReadController<ChargeActivityData> {
  ChargeActivityController(this.owner, this.tab)
    : super(owner.session, owner.work);
  final ChargeController owner;
  final String tab;
  late final charge = owner.charge;
  bool get active =>
      current &&
      owner.active &&
      owner.tab == tab &&
      owner.data?.charge == charge;
  bool get payments => tab == 'payments';
  final _states = LxVar(<String, InvoiceIssueState>{}, isSensitive: true);
  final ids = <String, String>{};
  InvoiceIssueState stateFor(String id) =>
      _states.value[id] ?? InvoiceIssueState.idle;
  void _set(String id, InvoiceIssueState state) =>
      _states.value = {..._states.value, id: state};
  Future<void> receipt(Json row, String language) async {
    final payment = row['payment'] as Json?;
    if (!active ||
        !payments ||
        data?.entries.contains(row) != true ||
        payment == null ||
        payment['kind'] != 'receipt' ||
        payment['status'] != 'recorded') {
      return;
    }
    final id = payment['id'] as String;
    if (stateFor(id) == InvoiceIssueState.requested) return;
    await runJoin<void>('receipt-$id', (task) async {
      _set(id, InvoiceIssueState.creating);
      try {
        await owner.service.document(
          charge,
          'receipt.v1',
          id,
          ids.putIfAbsent(id, newUuid),
          language,
        );
        if (active && !task.isCancelled) _set(id, InvoiceIssueState.requested);
      } catch (_) {
        if (active && !task.isCancelled) _set(id, InvoiceIssueState.failed);
      }
    }, metadata: privateTask);
  }

  @override
  Future<ChargeActivityData> read(LevitTaskContext task) async {
    final history = charge['accountId'] == null
        ? <String, dynamic>{'payments': <Json>[], 'allocations': <Json>[]}
        : await owner.service.history(charge, abortTrigger: task.cancelled);
    final byId = {for (final p in rows(history['payments'])) p['id']: p};
    final effect = owner.service.settled(history, chargeId: owner.id);
    final live = effect.map((row) => row['id']).toSet();
    final paid = effect.fold<int>(0, (n, row) => n + (row['amount'] as int));
    if (paid != charge['allocatedAmount']) {
      throw const FormatException('Charge changed');
    }
    final events = <Json>[
      if (charge['createdAt'] != null)
        {
          'id': 'assigned',
          'kind': 'assigned',
          'at': charge['createdAt'],
          'amount': charge['expectedAmount'],
        },
      for (final (key, kind) in [
        ('adjustment', 'adjusted'),
        ('waiver', 'waived'),
        ('cancellation', 'cancelled'),
      ])
        if (charge['${kind}At'] != null)
          {
            'id': kind,
            'kind': kind,
            'at': charge['${kind}At'],
            'amount': charge['${key}Amount'],
            'actor': charge['${kind}ById'],
            'reason': charge['${key}Reason'],
          },
    ];
    final entries = <Json>[];
    for (final row in rows(history['allocations'])) {
      if (row['chargeId'] != owner.id) continue;
      final settled = row['kind'] == 'settle';
      events.add({
        'id': row['id'],
        'kind': settled ? 'allocated' : 'released',
        'at': row['recordedAt'],
        'amount': row['amount'],
      });
      if (settled) {
        entries.add({
          ...row,
          'at': row['recordedAt'],
          'active': live.contains(row['id']),
          'payment': byId[row['causedByPaymentId']],
        });
      }
    }
    int latest(Json a, Json b) {
      final order = DateTime.parse(b['at']).compareTo(DateTime.parse(a['at']));
      return order == 0 ? (a['id'] as String).compareTo(b['id']) : order;
    }

    return (
      entries: entries..sort(latest),
      events: events..sort(latest),
      paid: paid,
    );
  }
}

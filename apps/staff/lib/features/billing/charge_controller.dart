import 'dart:async';
import 'dart:math';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'billing_controller.dart';

typedef ChargeData = ({Json charge, Json? accepted, bool open});

enum InvoiceIssueState { idle, creating, requested, failed }

enum ChargeAction { payment, allocate, adjust, waive, unallocate, cancel }

class ChargeController extends ReadController<ChargeData> {
  ChargeController(this.parent, this.id) : super(parent.session, parent.work);
  final BillingController parent;
  final String id;
  late final service = parent.service;
  final _terms = LxVar(false);
  bool get terms => _terms.value;
  void toggleTerms() => _terms.value = !terms;
  bool get active => current && parent.active && parent.id == id;
  String get tab => parent.uri.pathSegments.elementAtOrNull(3) ?? 'overview';
  void selectTab(String next) {
    if (active &&
        next != tab &&
        const {'overview', 'payments', 'history'}.contains(next)) {
      parent.view(id, next == 'overview' ? null : next);
    }
  }

  ChargeAction? get action => ChargeAction.values
      .where((a) => parent.uri.queryParameters['modal'] == a.name)
      .firstOrNull;
  Json get charge => data!.charge;
  int get paid => charge['allocatedAmount'];
  int get due => charge['remaining'];
  int get balance => charge['availableCredit'];
  bool get record => service.scoped('PAYMENT_RECORD', charge);
  bool get allocate => service.scoped('PAYMENT_ALLOCATE', charge);
  final _invoice = LxVar(InvoiceIssueState.idle);
  InvoiceIssueState get invoice => _invoice.value;
  String? _request;
  bool get mayIssue =>
      active && data?.open == true && service.scoped('PAYMENT_READ', charge);
  bool get paymentVisible =>
      active && action == ChargeAction.payment && allowed(ChargeAction.payment);
  Future<void> issue(String language) async {
    if (!mayIssue || invoice == InvoiceIssueState.requested) {
      return;
    }
    await runJoin<void>('issue-invoice', (task) async {
      _invoice.value = InvoiceIssueState.creating;
      try {
        await service.document(
          charge,
          'invoice.v1',
          service.accountSource(charge),
          _request ??= newUuid(),
          language,
        );
        if (active && !task.isCancelled) {
          _invoice.value = InvoiceIssueState.requested;
        }
      } catch (_) {
        if (active && !task.isCancelled) {
          _invoice.value = InvoiceIssueState.failed;
        }
      }
    }, metadata: privateTask);
  }

  bool allowed(ChargeAction mode) {
    if (!active || data == null) return false;
    final open = charge['status'] != 'cancelled' && due > 0;
    return switch (mode) {
      ChargeAction.payment => record && open,
      ChargeAction.allocate => allocate && open && balance > 0,
      ChargeAction.unallocate => allocate && paid > 0,
      ChargeAction.adjust => record && open && charge['adjustedAt'] == null,
      ChargeAction.waive => record && open && charge['waivedAt'] == null,
      ChargeAction.cancel =>
        record &&
            service.scoped('PAYMENT_CANCEL', charge) &&
            charge['status'] != 'cancelled' &&
            paid == 0,
    };
  }

  List<Json> get installments {
    final parts = rows(charge['installments']).toList()
      ..sort((a, b) {
        final date = (a['dueDate'] ?? '9999').compareTo(b['dueDate'] ?? '9999');
        return date == 0 ? a['id'].compareTo(b['id']) : date;
      });
    var remaining = paid;
    return [
      for (final part in parts)
        (() {
          final expected = part['expectedAmount'] as int;
          final applied = min(expected, remaining);
          remaining -= applied;
          return {
            ...part,
            'paid': applied,
            'status': applied == expected && expected > 0
                ? 'paid'
                : applied > 0
                ? 'partial'
                : 'pending',
          };
        })(),
    ];
  }

  @override
  Future<ChargeData> read(LevitTaskContext task) async {
    final row = await service.detail(id);
    task.throwIfCancelled();
    if (!active) throw StateError('Stale charge');
    final enrollment = await service.enrollment(row);
    task.throwIfCancelled();
    if (!active) throw StateError('Stale charge');
    final open =
        row['remaining'] > 0 ||
        (await service.page(
              {'studentId': row['studentId'], 'due': 'outstanding'},
              limit: 1,
              abortTrigger: task.cancelled,
            )).total >
            0;
    return (charge: row, accepted: enrollment, open: open);
  }

  void open(ChargeAction mode) {
    if (!allowed(mode)) return;
    parent.shell.router.open(
      parent.destination(
        charge: id,
        tab: tab == 'overview' ? null : tab,
        modal: mode.name,
      ),
    );
  }

  void saved() {
    if (!active) return;
    _invoice.value = InvoiceIssueState.idle;
    _request = null;
    parent.close();
    unawaited(parent.refresh());
    unawaited(refresh());
  }
}

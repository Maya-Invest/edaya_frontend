import 'dart:convert';

import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/browser.dart' as browser;
import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/scope.dart';
import '../../core/session.dart';
import '../shared/list_bench.dart';
import 'accounts.dart';

/// One submitted command per cashier, school, year, student and direction.
/// Its lifetime is independent of any editable draft and the page used to pay.
class PaymentRecovery {
  PaymentRecovery(
    this.work,
    this.student,
    this.classId, {
    this.refund = false,
    this.bills = const [],
  });

  final Workspace work;
  final String student;
  final String? classId;
  final bool refund;
  final Iterable<String> bills;

  String get _command => refund ? 'refund-available-balance' : 'record-payment';
  String get _key => 'edaya-staff-${paymentKey(work, student, refund: refund)}';

  bool get allowed =>
      work.forStudent('PAYMENT_READ', student, classId) &&
      work.forStudent(refund ? 'PAYMENT_REVERSE' : 'PAYMENT_RECORD', student, classId);

  // Older builds stored just the id in a scoped draft and a separate sent marker.
  // This permits lookup, never reconstruction of a missing command.
  Json? read(Session session, String draft) {
    if (!identical(session.work, work) || !allowed) throw const Stopped();
    final raw = browser.readSession(_key);
    if (raw != null) {
      final saved = jsonDecode(raw) as Json;
      if (saved.id.isEmpty || saved.i('amount') <= 0) throw const FormatException();
      return saved;
    }
    final drafts = TabDrafts(session);
    for (final key in {
      draft,
      if (!refund) ...['payment:$student:', for (final bill in bills) 'payment:$student:$bill'],
    }) {
      final id = drafts.read(key)?[PanelForm.identity];
      if (id is String && browser.readSession('edaya-staff-payment-sent-$id') != null) {
        return {'id': id, 'legacyDraft': key};
      }
    }
    return null;
  }

  void _guard(Session session, Translate t) {
    if (!identical(session.work, work) || !allowed) {
      throw Refusal(
        t(
          'Check your school, year and payment access.',
          'Vérifiez votre école, votre année et vos droits de paiement.',
        ),
      );
    }
  }

  Future<void> submit(Session session, String draft, Json body, Translate t) async {
    _guard(session, t);
    if (read(session, draft) != null) throw const Stopped();
    final raw = jsonEncode(body);
    try {
      browser.writeSession(_key, raw);
      if (browser.readSession(_key) != raw) throw const FormatException();
    } catch (_) {
      throw Refusal(
        t(
          'This tab cannot keep a payment for recovery. Nothing was sent.',
          'Impossible de conserver ce paiement dans cet onglet. Aucun envoi effectué.',
        ),
      );
    }
    // Once sent, the immutable command replaces this form's editable draft.
    TabDrafts(session).write(draft, null);
    try {
      await session.run(_command, body, touches: const ['money', 'documents']);
    } catch (error) {
      if (refused(error)) browser.writeSession(_key, null);
      rethrow;
    }
    browser.writeSession(_key, null);
  }

  /// False means an authoritative empty result. Even an explicit retry
  /// checks again in case the original command completed in the meantime.
  Future<bool> reconcile(
    Session session,
    String draft,
    Json body,
    Translate t, {
    required bool retry,
  }) async {
    _guard(session, t);
    final Json? existing;
    try {
      existing = await findPayment(work, body.id);
    } on Exception catch (error) {
      if (error is ApiError || error is FormatException) rethrow;
      throw Refusal(describeRead(error, t));
    }
    _guard(session, t);
    final stored = read(session, draft);
    if (stored == null || jsonEncode(stored) != jsonEncode(body)) throw const Stopped();
    final legacy = !body.containsKey('amount');
    if (existing != null) {
      if (existing.id != body.id ||
          existing['studentId'] != student ||
          existing['schoolId'] != work.schoolId ||
          existing['academicYearId'] != work.yearId ||
          existing['status'] != 'recorded' ||
          existing['kind'] != (refund ? 'disbursement' : 'receipt') ||
          !legacy &&
              (existing['amount'] != body['amount'] ||
                  existing['method'] != body['method'] ||
                  existing.day('paymentDate') != body.day('paymentDate') ||
                  existing.opt('reference') != body.opt('reference'))) {
        throw Refusal(
          t(
            'Check this payment in the ledger before continuing.',
            'Vérifiez ce paiement dans le registre avant de continuer.',
          ),
        );
      }
    } else {
      if (legacy) {
        throw Refusal(
          t(
            'Check this earlier payment with the cashier.',
            'Vérifiez cet ancien paiement avec la caisse.',
          ),
        );
      }
      if (!retry) return false;
      if (!refund &&
          body.obj('allocation')['mode'] != 'account_only' &&
          !work.forStudent('PAYMENT_ALLOCATE', student, classId)) {
        throw Refusal(
          t(
            'You can no longer allocate this payment.',
            'Vous ne pouvez plus affecter ce paiement.',
          ),
        );
      }
      await session.run(_command, body);
      _guard(session, t);
    }
    if (legacy) {
      TabDrafts(session).write(body.s('legacyDraft'), null);
      browser.writeSession('edaya-staff-payment-sent-${body.id}', null);
    } else {
      browser.writeSession(_key, null);
    }
    session.touch(const ['money', 'documents']);
    return true;
  }
}

/// The same confirmation and recovery flow for a collection or a refund.
class PaymentPanel extends StatefulWidget {
  const PaymentPanel(
    this.bench,
    this.recovery, {
    super.key,
    required this.title,
    required this.name,
    required this.submit,
    required this.draft,
    required this.done,
    required this.onRecorded,
    required this.items,
    required this.command,
  });

  final Bench bench;
  final PaymentRecovery recovery;
  final String title, name, submit, draft, done;
  final void Function(String) onRecorded;
  final List<FormItem> items;
  final Json Function(FormValues) command;

  @override
  State<PaymentPanel> createState() => _PaymentPanelState();
}

class _PaymentPanelState extends State<PaymentPanel> {
  String? _verifiedAbsent;
  late String _recorded;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final recovery = widget.recovery;
    final session = context.session;
    Json? pending;
    try {
      pending = recovery.read(session, widget.draft);
    } catch (_) {
      return Inspector(
        title: widget.title,
        onClose: widget.bench.endAction,
        child: Notice(
          t(
            'Cannot verify pending payments. Check access and browser storage before continuing.',
            'Impossible de vérifier les paiements en attente. Vérifiez les droits et le stockage du navigateur.',
          ),
        ),
      );
    }
    final saved = pending;
    if (saved == null) {
      return FormPanel.on(
        widget.bench,
        key: ValueKey(widget.draft),
        title: widget.title,
        subtitle: Text(widget.name),
        submit: widget.submit,
        draft: widget.draft,
        done: widget.done,
        onDone: () => widget.onRecorded(_recorded),
        items: widget.items,
        onSubmit: (values) async {
          final body = widget.command(values);
          try {
            await recovery.submit(session, widget.draft, body, t);
            _recorded = body.id;
          } catch (_) {
            if (mounted) setState(() {});
            rethrow;
          }
        },
      );
    }
    final retry = _verifiedAbsent == saved.id;
    return FormPanel.on(
      widget.bench,
      key: ValueKey(saved.id),
      title: widget.title,
      subtitle: Text(widget.name),
      submit: retry ? t('Retry payment', 'Réessayer') : t('Check payment', 'Vérifier le paiement'),
      done: widget.done,
      onDone: () => widget.onRecorded(saved.id),
      items: [
        NoteItem(
          retry
              ? t(
                  'No record was found. Retry the original payment only.',
                  'Aucun paiement trouvé. Réessayez uniquement le paiement initial.',
                )
              : t(
                  'We kept what you had typed. This payment may or may not be saved. Check before recording another.',
                  'Votre saisie a été conservée. Vérifiez si ce paiement est enregistré avant d’en saisir un autre.',
                ),
        ),
        if (saved.containsKey('amount')) ...[
          NoteItem(
            '${context.money(saved['amount'])} · ${methodName(saved.opt('method'), t)} · ${saved.day('paymentDate')}',
          ),
          if (saved.opt('reference') case final reference?) NoteItem(reference),
        ],
      ],
      onSubmit: (_) async {
        if (!await recovery.reconcile(session, widget.draft, saved, t, retry: retry)) {
          if (mounted) setState(() => _verifiedAbsent = saved.id);
          throw const Stopped();
        }
      },
    );
  }
}

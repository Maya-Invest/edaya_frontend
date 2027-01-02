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

enum PaymentResolution { absent, recorded, reversed }

/// One submitted command per cashier, school, year, student and direction.
/// Its lifetime is independent of any editable draft and the page used to pay.
class PaymentRecovery {
  PaymentRecovery(
    this.work,
    this.student,
    this.classId, {
    this.refund = false,
    this.labels = const {},
  });

  final Workspace work;
  final String student;
  final String? classId;
  final bool refund;
  final Map<String, String> labels;

  String get _command => refund ? 'refund-available-balance' : 'record-payment';
  String get _key => 'edaya-staff-${paymentKey(work, student, refund: refund)}';

  bool get allowed =>
      work.forStudent('PAYMENT_READ', student, classId) &&
      work.forStudent(refund ? 'PAYMENT_REVERSE' : 'PAYMENT_RECORD', student, classId);

  Json? get _entry {
    final raw = browser.readSession(_key);
    return raw == null ? null : jsonDecode(raw) as Json;
  }

  Json? read(Session session) {
    if (!identical(session.work, work) || !allowed) throw const Stopped();
    final entry = _entry;
    if (entry == null) return earlierPayment(work, student, refund: refund);
    final saved = entry.obj('command');
    if (saved.id.isEmpty || saved.i('amount') <= 0) throw const FormatException();
    return saved;
  }

  Json get _billLabels => _entry?.obj('labels') ?? labels;

  // The editable draft remains owned by the original form. Only an accepted
  // transaction retires it. A refusal can therefore be corrected after reload.
  void _finish(Session session, Json body) {
    final entry = _entry;
    final legacy = body.opt('legacyDraft');
    if (legacy == null && entry?.obj('command').id != body.id) return;
    final origin = legacy ?? entry!.s('draft');
    if (!identical(session.work, work)) return;
    final drafts = TabDrafts(session);
    if (drafts.read(origin)?[PanelForm.identity] == body.id) drafts.write(origin, null);
    browser.writeSession(legacy == null ? _key : 'edaya-staff-payment-sent-${body.id}', null);
  }

  bool _validation(Object error) {
    if (!refused(error)) return false;
    if (const {
      'COMMAND_REPLAY_CONFLICT',
      'PAYMENT_REFERENCE_DUPLICATE',
    }.contains(errorCode(error))) {
      return false;
    }
    return error is ApiError && (error.status == 400 || error.status == 422) ||
        const {
          'INVALID_PAYMENT_AMOUNT',
          'ALLOCATION_EXCEEDS_CHARGE',
          'NEGATIVE_AVAILABLE_FUNDS',
          'REFUND_EXCEEDS_AVAILABLE',
        }.contains(errorCode(error));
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
    if (read(session) != null) throw const Stopped();
    final raw = jsonEncode({
      'command': body,
      'draft': draft,
      'labels': {
        for (final target in body.obj('allocation').list('targets'))
          target.s('chargeId'): ?labels[target.s('chargeId')],
      },
    });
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
    try {
      await session.run(_command, body, touches: const ['money', 'documents']);
    } catch (error) {
      if (refused(error) &&
          errorCode(error) != 'COMMAND_REPLAY_CONFLICT' &&
          _entry?.obj('command').id == body.id) {
        browser.writeSession(_key, null);
      }
      rethrow;
    }
    _finish(session, body);
  }

  /// An absent result means an authoritative empty result. Even an explicit retry
  /// checks again in case the original command completed in the meantime.
  Future<PaymentResolution> reconcile(
    Session session,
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
    final stored = read(session);
    if (stored == null || jsonEncode(stored) != jsonEncode(body)) throw const Stopped();
    final legacy = !body.containsKey('amount');
    if (existing != null) {
      if (existing.id != body.id ||
          existing['studentId'] != student ||
          existing['schoolId'] != work.schoolId ||
          existing['academicYearId'] != work.yearId ||
          !const {'recorded', 'reversed'}.contains(existing['status']) ||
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
      if (!retry) return PaymentResolution.absent;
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
      try {
        await session.run(_command, body);
      } catch (error) {
        // A prior unanswered attempt may still have reached the ledger.
        // Only an explicit validation refusal unlocks correction here.
        if (_validation(error) && _entry?.obj('command').id == body.id) {
          browser.writeSession(_key, null);
        }
        rethrow;
      }
      _guard(session, t);
    }
    _finish(session, body);
    session.touch(const ['money', 'documents']);
    return existing?['status'] == 'reversed'
        ? PaymentResolution.reversed
        : PaymentResolution.recorded;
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
  late PaymentResolution _resolution;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final recovery = widget.recovery;
    final session = context.session;
    Json? pending;
    try {
      pending = recovery.read(session);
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
    final bills = recovery._billLabels;
    return FormPanel.on(
      widget.bench,
      key: ValueKey(saved.id),
      title: widget.title,
      subtitle: Text(widget.name),
      submit: retry ? t('Retry payment', 'Réessayer') : t('Check payment', 'Vérifier le paiement'),
      onDone: () {
        final reversed = _resolution == PaymentResolution.reversed;
        showToast(
          ScaffoldMessenger.of(context),
          reversed ? t('This payment was reversed.', 'Ce paiement a été annulé.') : widget.done,
          tone: reversed ? Tone.warn : Tone.ok,
        );
        context.nav.open('/finance/payment/${Uri.encodeComponent(saved.id)}');
      },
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
          for (final target in saved.obj('allocation').list('targets'))
            NoteItem(
              '${bills.opt(target.s('chargeId')) ?? target.s('chargeId')} · ${context.money(target['amount'])}',
            ),
          if (saved.obj('allocation')['mode'] == 'fifo')
            NoteItem(t('Oldest bills first', 'Les plus anciennes')),
          if (saved.obj('allocation')['mode'] == 'account_only')
            NoteItem(t('Credit only', 'Crédit seul')),
        ],
      ],
      onSubmit: (_) async {
        try {
          _resolution = await recovery.reconcile(session, saved, t, retry: retry);
        } catch (error) {
          if (context.mounted &&
              retry &&
              recovery._validation(error) &&
              identical(session.work, recovery.work) &&
              recovery._entry == null) {
            showToast(ScaffoldMessenger.of(context), describeError(error, t), tone: Tone.danger);
            setState(() => _verifiedAbsent = null);
          }
          rethrow;
        }
        if (_resolution == PaymentResolution.absent) {
          if (mounted) setState(() => _verifiedAbsent = saved.id);
          throw const Stopped();
        }
      },
    );
  }
}

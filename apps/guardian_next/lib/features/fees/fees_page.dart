import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/school_time.dart';
import '../../app/guardian_words.dart';
import '../../app/money.dart';
import '../../app/when.dart';
import '../../design/components/components.dart';
import '../../live/runtime.dart';
import '../../mock/mock_store.dart';
import '../context/academic_year_controller.dart';
import '../context/store_bound_controller.dart';
import '../context/student_context_controller.dart';
import 'fee_widgets.dart';
import 'fees_controller.dart';
import 'models/student_charge_line.dart';

class FeesPage extends StatelessWidget {
  const FeesPage({super.key});

  @override
  Widget build(BuildContext context) {
    if (prototypeIsLive(context)) {
      return const _LiveFeesPage();
    }
    return const _MockFeesPage();
  }
}

void _open(BuildContext context, String kind, String id) => context.push(
  Uri(
    path: '/fees/$kind/$id',
    queryParameters: GoRouterState.of(context).uri.queryParameters,
  ).toString(),
);

class _MockFeesPage extends LScopedView<StoreBoundController> {
  const _MockFeesPage();

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<StoreBoundController>(
      () => StoreBoundController(scope.find<MockStore>()),
    );
  }

  @override
  Widget buildView(BuildContext context, StoreBoundController controller) {
    controller.storeTick.value;
    final store = controller.store;
    final currency = store.feeLines.isEmpty
        ? 'EUR'
        : store.feeLines.first.currency;
    return _Fees(
      now: SchoolClock.now(),
      left: minorUnits(store.feeBalance, currency),
      expected: minorUnits(store.feeExpected, currency),
      paid: minorUnits(store.feePaid, currency),
      overdue: store.overdueFeeCount,
      currency: currency,
      charges: [
        for (final fee in store.feeLines)
          (
            id: fee.id,
            label: fee.label,
            due: fee.dueDate,
            expected: minorUnits(fee.expected, fee.currency),
            paid: minorUnits(fee.paid, fee.currency),
            left: minorUnits(fee.balance, fee.currency),
            currency: fee.currency,
            status: parseChargeStatus(fee.status),
          ),
      ],
      receipts: [
        for (final payment in store.payments)
          (
            id: payment.id,
            fee: payment.feeLabel,
            date: payment.date,
            amount: minorUnits(payment.amount, payment.currency),
            currency: payment.currency,
            method: payment.method,
            kind: 'receipt',
          ),
      ],
    );
  }
}

class _LiveFeesPage extends LScopedView<FeesController> {
  const _LiveFeesPage();

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<FeesController>(
      () => FeesController(
        studentContext: scope.find<StudentContextController>(),
        academicYear: scope.find<AcademicYearController>(),
        schoolClient: scope.find<SchoolClientFactory>(),
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, FeesController controller) {
    switch (controller.dataStatus) {
      case DataStatus.loading:
        return const MobilePage(children: [LinearProgressIndicator()]);
      case DataStatus.error:
        return MobilePage(
          onRefresh: controller.loadFeesData,
          children: [
            MobileNote(
              icon: Icons.cloud_off_outlined,
              text: controller.errorMessage.value,
              action: context.tr.retry,
              onAction: controller.loadFeesData,
            ),
          ],
        );
      case DataStatus.empty:
        return MobilePage(
          onRefresh: controller.loadFeesData,
          children: [
            MobileNote(
              icon: Icons.receipt_long_outlined,
              text: controller.emptyMessage,
            ),
          ],
        );
      case DataStatus.ready:
        break;
    }

    final totals = controller.chargeTotals.value;
    final ready = controller.historyStatus.value == DataStatus.ready;
    final schoolId = context.levit.find<AppSessionController>().schoolIdHeader;
    return _Fees(
      now: atSchool(
        SchoolClock.of(LScope.of(context)).read(),
        context.levit.find<StudentContextController>().schoolTimeZone.value,
      ),
      left: controller.totalBalance,
      expected: totals == null ? null : controller.totalExpected,
      paid: totals == null ? null : controller.totalPaid,
      overdue: controller.overdueCount,
      currency: controller.summary.value!.currency,
      charges: [
        for (final fee in controller.charges.value)
          (
            id: fee.id,
            label: fee.label,
            due: fee.dueDate == null ? null : calendarDay(fee.dueDate!),
            expected: fee.expectedAmount,
            paid: fee.allocatedAmount,
            left: fee.remainingObligation,
            currency: fee.currency,
            status: fee.status,
          ),
      ],
      receipts: [
        for (final payment in controller.payments.value)
          (
            id: payment.id,
            fee: payment.feeLabel,
            date: calendarDay(payment.paymentDate),
            amount: payment.amount,
            currency: payment.currency,
            method: payment.method,
            kind: payment.kind,
          ),
      ],
      onRefresh: controller.loadFeesData,
      statement: DocumentActionButton(
        label: context.tr.featureDownloadStatement,
        icon: Icons.download_outlined,
        run: () => controller.downloadStatement(schoolId: schoolId),
      ),
      instead: ready
          ? null
          : controller.historyStatus.value == DataStatus.error
          ? MobileNote(
              icon: Icons.cloud_off_outlined,
              text: controller.errorMessage.value,
              action: context.tr.retry,
              onAction: controller.loadFeesData,
            )
          : const LinearProgressIndicator(),
      moreCharges: _More(
        error: controller.chargePageError.value,
        visible: controller.nextChargeCursor.value != null,
        busy: controller.loadingCharges.value,
        onPressed: controller.loadMoreCharges,
      ),
      morePayments: _More(
        error: controller.paymentPageError.value,
        visible: controller.nextPaymentCursor.value != null,
        busy: controller.loadingPayments.value,
        onPressed: controller.loadMorePayments,
      ),
    );
  }
}

/// What is left to pay on the frame; then what to pay first, what was paid,
/// and what is settled out of the way.
class _Fees extends StatefulWidget {
  const _Fees({
    required this.now,
    required this.left,
    required this.expected,
    required this.paid,
    required this.overdue,
    required this.currency,
    required this.charges,
    required this.receipts,
    this.onRefresh,
    this.statement,
    this.instead,
    this.moreCharges,
    this.morePayments,
  });

  final DateTime now;
  final int left, overdue;
  final int? expected, paid;
  final String currency;
  final List<Charge> charges;
  final List<Receipt> receipts;
  final Future<void> Function()? onRefresh;
  final Widget? statement, instead, moreCharges, morePayments;

  @override
  State<_Fees> createState() => _FeesState();
}

class _FeesState extends State<_Fees> {
  bool showSettled = false;

  @override
  Widget build(BuildContext context) {
    int byDue(Charge a, Charge b) {
      final late = (b.status == ChargeStatus.overdue ? 1 : 0).compareTo(
        a.status == ChargeStatus.overdue ? 1 : 0,
      );
      if (late != 0) return late;
      if (a.due == null || b.due == null) {
        return (a.due == null ? 1 : 0).compareTo(b.due == null ? 1 : 0);
      }
      return a.due!.compareTo(b.due!);
    }

    final open = widget.charges.where((c) => !chargeSettled(c)).toList()
      ..sort(byDue);
    final settled = widget.charges.where(chargeSettled).toList();
    final next = open
        .where((c) => c.due != null && daysUntil(c.due!, widget.now) >= 0)
        .firstOrNull;
    return MobilePage(
      storageKey: const PageStorageKey('fees'),
      onRefresh: widget.onRefresh,
      top: _Balance(
        left: widget.left,
        expected: widget.expected,
        paid: widget.paid,
        overdue: widget.overdue,
        currency: widget.currency,
        next: next,
        now: widget.now,
        action: widget.statement,
      ),
      children: [
        if (widget.instead != null)
          widget.instead!
        else ...[
          MobileSectionTitle(title: words(context, 'À payer', 'To pay')),
          if (open.isEmpty)
            MobileNote(
              tone: MobileTone.success,
              icon: Icons.check_circle_outline,
              text: widget.charges.isEmpty
                  ? words(context, 'Aucune ligne de frais.', 'No fee lines.')
                  : words(
                      context,
                      'Rien à payer pour le moment.',
                      'Nothing to pay for now.',
                    ),
            )
          else
            MobileRows(
              children: [
                for (final charge in open)
                  ChargeRow(
                    charge: charge,
                    now: widget.now,
                    onTap: () => _open(context, 'fee', charge.id),
                  ),
              ],
            ),
          if (settled.isNotEmpty) ...[
            const SizedBox(height: 12),
            MobileRows(
              children: [
                MobileRow(
                  icon: Icons.check_circle_outline,
                  iconColor: MobileColors.of(context).ok,
                  title: words(
                    context,
                    '${settled.length} ${settled.length == 1 ? 'ligne réglée' : 'lignes réglées'}',
                    '${settled.length} settled ${settled.length == 1 ? 'line' : 'lines'}',
                  ),
                  chevron: false,
                  trailing: Icon(
                    showSettled ? Icons.expand_less : Icons.expand_more,
                    semanticLabel: showSettled
                        ? words(context, 'Masquer', 'Hide')
                        : words(context, 'Afficher', 'Show'),
                  ),
                  onTap: () => setState(() => showSettled = !showSettled),
                ),
                if (showSettled)
                  for (final charge in settled)
                    ChargeRow(
                      charge: charge,
                      now: widget.now,
                      onTap: () => _open(context, 'fee', charge.id),
                    ),
              ],
            ),
          ],
          ?widget.moreCharges,
          const SizedBox(height: 24),
          MobileSectionTitle(title: context.tr.paymentsSection),
          if (widget.receipts.isEmpty)
            MobileNote(
              icon: Icons.receipt_long_outlined,
              text: words(
                context,
                'Aucun paiement enregistré.',
                'No payments recorded.',
              ),
            )
          else
            MobileRows(
              children: [
                for (final receipt in widget.receipts)
                  ReceiptRow(
                    receipt: receipt,
                    onTap: () => _open(context, 'payment', receipt.id),
                  ),
              ],
            ),
          ?widget.morePayments,
        ],
      ],
    );
  }
}

class _More extends StatelessWidget {
  const _More({
    required this.error,
    required this.visible,
    required this.busy,
    required this.onPressed,
  });

  final String error;
  final bool visible, busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (error.isNotEmpty)
        Padding(padding: const EdgeInsets.only(top: 8), child: Text(error)),
      if (visible)
        TextButton(
          onPressed: busy ? null : onPressed,
          child: Text(error.isEmpty ? context.tr.showMore : context.tr.retry),
        ),
    ],
  );
}

/// What is left to pay, before any detail.
class _Balance extends StatelessWidget {
  const _Balance({
    required this.left,
    required this.expected,
    required this.paid,
    required this.overdue,
    required this.currency,
    required this.next,
    required this.now,
    this.action,
  });

  final int left, overdue;
  final int? expected, paid;
  final String currency;
  final Charge? next;
  final DateTime now;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = MobileColors.of(context);
    final text = Theme.of(context).textTheme;
    String money(int minor) => moneyText(context, minor, currency);
    final muted = text.bodyMedium?.copyWith(color: colors.onFrameMuted);
    final total = expected, settled = paid;
    return MobileOnFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            words(context, 'Reste à payer', 'Left to pay'),
            style: text.labelLarge?.copyWith(color: colors.frameAccent),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: MobileDisplay(
              child: Text(
                money(left),
                style: text.headlineLarge?.copyWith(
                  fontSize: MobileText.hero,
                  height: 1.2,
                  color: colors.onFrame,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          if (total != null && settled != null && total > 0) ...[
            const SizedBox(height: 10),
            MobileBar(value: settled / total, onFrame: true),
            const SizedBox(height: 8),
            Text(
              words(
                context,
                '${money(settled)} payés sur ${money(total)}',
                '${money(settled)} paid of ${money(total)}',
              ),
              style: muted,
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (overdue > 0)
                FrameStatus(
                  icon: Icons.error_outline,
                  color: MobileFrameTone.danger,
                  label: context.tr.overdueChargesCount(overdue),
                )
              else if (left <= 0)
                FrameStatus(
                  icon: Icons.check_circle_outline,
                  color: MobileFrameTone.ok,
                  label: words(context, 'À jour', 'Up to date'),
                ),
              if (next != null)
                FrameStatus(
                  icon: Icons.event_outlined,
                  label: words(
                    context,
                    'Prochaine échéance ${distanceText(context, next!.due!, now)}',
                    'Next due ${distanceText(context, next!.due!, now)}',
                  ),
                ),
            ],
          ),
          if (action != null) ...[const SizedBox(height: 14), action!],
        ],
      ),
    );
  }
}

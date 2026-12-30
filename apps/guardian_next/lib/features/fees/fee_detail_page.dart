import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/guardian_words.dart';
import '../../app/money.dart';
import '../../app/school_time.dart';
import '../../design/components/components.dart';
import '../../live/runtime.dart';
import '../../mock/mock_store.dart';
import '../context/academic_year_controller.dart';
import '../context/store_bound_controller.dart';
import '../context/student_context_controller.dart';
import 'fee_detail_controller.dart';
import 'fee_widgets.dart';
import 'models/fee_formatting.dart' show formatChargeStatus;
import 'models/student_charge_line.dart' show parseChargeStatus;

class FeeDetailPage extends StatelessWidget {
  const FeeDetailPage({super.key, required this.feeId});

  final String feeId;

  @override
  Widget build(BuildContext context) {
    if (prototypeIsLive(context)) {
      return _LiveFeeDetailPage(feeId: feeId);
    }
    return _MockFeeDetailPage(feeId: feeId);
  }
}

class _MockFeeDetailPage extends LScopedView<StoreBoundController> {
  const _MockFeeDetailPage({required this.feeId});

  final String feeId;

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<StoreBoundController>(
      () => StoreBoundController(scope.find<MockStore>()),
    );
  }

  @override
  Widget buildView(BuildContext context, StoreBoundController controller) {
    controller.storeTick.value;
    final fee = controller.store.feeById(feeId);
    if (fee == null) {
      return PrototypeDetailScaffold(
        fallbackRoute: '/fees',
        title: context.tr.chargeDetails,
        body: SheetBody(
          children: [MobileNote(text: context.tr.chargeNotFound)],
        ),
      );
    }
    return PrototypeDetailScaffold(
      fallbackRoute: '/fees',
      title: fee.label,
      body: _ChargeSheet(
        now: SchoolClock.now(),
        charge: (
          id: fee.id,
          label: fee.label,
          due: fee.dueDate,
          expected: minorUnits(fee.expected, fee.currency),
          paid: minorUnits(fee.paid, fee.currency),
          left: minorUnits(fee.balance, fee.currency),
          currency: fee.currency,
          status: parseChargeStatus(fee.status),
        ),
        description: fee.description,
        installments: [
          for (final part in controller.store.installmentsForFee(feeId))
            (
              label: part.label,
              due: part.dueDate,
              amount: minorUnits(part.balance, part.currency),
            ),
        ],
      ),
    );
  }
}

class _LiveFeeDetailPage extends LScopedView<FeeDetailController> {
  const _LiveFeeDetailPage({required this.feeId});

  final String feeId;

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<FeeDetailController>(
      () => FeeDetailController(
        feeId: feeId,
        schoolClient: scope.find<SchoolClientFactory>(),
        studentId: scope.find<StudentContextController>().activeStudentId,
        academicYearId: scope
            .find<AcademicYearController>()
            .selectedYearId
            .value,
        schoolId: scope.find<AppSessionController>().schoolIdHeader,
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, FeeDetailController controller) {
    if (controller.loading.value && controller.charge.value == null) {
      return PrototypeDetailScaffold(
        fallbackRoute: '/fees',
        title: context.tr.chargeDetails,
        body: const SheetBody(children: [LinearProgressIndicator()]),
      );
    }

    final fee = controller.charge.value;
    if (fee == null) {
      return PrototypeDetailScaffold(
        fallbackRoute: '/fees',
        title: context.tr.chargeDetails,
        body: SheetBody(
          children: [
            MobileNote(
              text: controller.errorMessage.value.isEmpty
                  ? context.tr.chargeNotFound
                  : controller.errorMessage.value,
            ),
          ],
        ),
      );
    }

    return PrototypeDetailScaffold(
      fallbackRoute: '/fees',
      title: fee.label,
      body: _ChargeSheet(
        now: atSchool(
          SchoolClock.of(LScope.of(context)).read(),
          context.levit.find<StudentContextController>().schoolTimeZone.value,
        ),
        charge: (
          id: fee.id,
          label: fee.label,
          due: fee.dueDate == null ? null : calendarDay(fee.dueDate!),
          expected: fee.expectedAmount,
          paid: fee.allocatedAmount,
          left: fee.remainingObligation,
          currency: fee.currency,
          status: fee.status,
        ),
        reduction: fee.adjustmentAmount + fee.waiverAmount,
        installments: [
          for (final part in fee.installments)
            (
              label: part.label,
              due: part.dueDate == null ? null : calendarDay(part.dueDate!),
              amount: part.expectedAmount,
            ),
        ],
        invoice: DocumentActionButton(
          label: context.tr.invoice,
          run: controller.downloadInvoice,
        ),
      ),
    );
  }
}

/// One fee line: what is left first, then how it adds up.
class _ChargeSheet extends StatelessWidget {
  const _ChargeSheet({
    required this.charge,
    required this.now,
    required this.installments,
    this.reduction = 0,
    this.description,
    this.invoice,
  });

  final Charge charge;
  final DateTime now;
  final List<({String label, DateTime? due, int amount})> installments;
  final int reduction;
  final String? description;
  final Widget? invoice;

  @override
  Widget build(BuildContext context) {
    String money(int minor) => moneyText(context, minor, charge.currency);
    final settled = chargeSettled(charge);
    return SheetBody(
      children: [
        Text(charge.label, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        FeeHeadline(
          over: words(context, 'Reste à payer', 'Left to pay'),
          amount: money(charge.left),
          under: settled ? null : dueText(context, charge.due, now),
          status: MobileStatus(
            tone: chargeTone(charge.status),
            label: formatChargeStatus(context.tr, charge.status),
          ),
        ),
        MobileCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MobileBar(value: chargeShare(charge)),
              const SizedBox(height: 10),
              FeeFact(
                words(context, 'Montant prévu', 'Amount charged'),
                money(charge.expected),
              ),
              if (reduction != 0)
                FeeFact(
                  words(context, 'Remises et ajustements', 'Reductions'),
                  money(-reduction),
                ),
              FeeFact(
                words(context, 'Déjà payé', 'Already paid'),
                money(charge.paid),
              ),
              if (description?.trim().isNotEmpty ?? false)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(description!),
                ),
            ],
          ),
        ),
        if (installments.isNotEmpty) ...[
          const SizedBox(height: 20),
          MobileSectionTitle(title: context.tr.feeInstallments),
          MobileRows(
            children: [
              for (final part in installments)
                MobileRow(
                  icon: Icons.event_outlined,
                  title: part.label.isEmpty
                      ? context.tr.dueDateLabel
                      : part.label,
                  subtitle: part.due == null
                      ? null
                      : dueText(context, part.due, now),
                  trailing: AmountText(money(part.amount)),
                ),
            ],
          ),
        ],
        if (invoice != null) ...[const SizedBox(height: 16), invoice!],
      ],
    );
  }
}

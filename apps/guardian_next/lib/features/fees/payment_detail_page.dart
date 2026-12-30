import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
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
import 'fee_widgets.dart';
import 'models/fee_formatting.dart';
import 'payment_detail_controller.dart';

class PaymentDetailPage extends StatelessWidget {
  const PaymentDetailPage({super.key, required this.paymentId});

  final String paymentId;

  @override
  Widget build(BuildContext context) {
    if (prototypeIsLive(context)) {
      return _LivePaymentDetailPage(paymentId: paymentId);
    }
    return _MockPaymentDetailPage(paymentId: paymentId);
  }
}

class _MockPaymentDetailPage extends LScopedView<StoreBoundController> {
  const _MockPaymentDetailPage({required this.paymentId});

  final String paymentId;

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<StoreBoundController>(
      () => StoreBoundController(scope.find<MockStore>()),
    );
  }

  @override
  Widget buildView(BuildContext context, StoreBoundController controller) {
    controller.storeTick.value;
    final payment = controller.store.paymentById(paymentId);
    if (payment == null) {
      return PrototypeDetailScaffold(
        fallbackRoute: '/fees',
        title: context.tr.paymentDetails,
        body: SheetBody(
          children: [MobileNote(text: context.tr.paymentNotFound)],
        ),
      );
    }
    return PrototypeDetailScaffold(
      fallbackRoute: '/fees',
      title: context.tr.paymentReceipt,
      body: _ReceiptSheet(
        receipt: (
          id: payment.id,
          fee: payment.feeLabel,
          date: payment.date,
          amount: minorUnits(payment.amount, payment.currency),
          currency: payment.currency,
          method: payment.method,
          kind: 'receipt',
        ),
      ),
    );
  }
}

class _LivePaymentDetailPage extends LScopedView<PaymentDetailController> {
  const _LivePaymentDetailPage({required this.paymentId});

  final String paymentId;

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<PaymentDetailController>(
      () => PaymentDetailController(
        paymentId: paymentId,
        schoolClient: scope.find<SchoolClientFactory>(),
        students: scope.find<StudentContextController>(),
        year: scope.find<AcademicYearController>(),
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, PaymentDetailController controller) {
    if (controller.isBusy.value && controller.payment.value == null) {
      return PrototypeDetailScaffold(
        fallbackRoute: '/fees',
        title: context.tr.paymentDetails,
        body: const SheetBody(children: [LinearProgressIndicator()]),
      );
    }

    final payment = controller.payment.value;
    if (payment == null) {
      return PrototypeDetailScaffold(
        fallbackRoute: '/fees',
        title: context.tr.paymentDetails,
        body: SheetBody(
          children: [
            MobileNote(
              text: controller.errorMessage.value.isEmpty
                  ? context.tr.paymentNotFound
                  : controller.errorMessage.value,
            ),
          ],
        ),
      );
    }

    return PrototypeDetailScaffold(
      fallbackRoute: '/fees',
      title: payment.kind == 'disbursement'
          ? context.tr.paymentKindDisbursement
          : context.tr.paymentReceipt,
      body: _ReceiptSheet(
        receipt: (
          id: payment.id,
          fee: payment.feeLabel,
          date: calendarDay(payment.paymentDate),
          amount: payment.amount,
          currency: payment.currency,
          method: payment.method,
          kind: payment.kind,
        ),
        reference: payment.reference,
        document: DocumentActionButton(
          label: context.tr.downloadReceipt,
          run: controller.downloadReceipt,
        ),
      ),
    );
  }
}

class _ReceiptSheet extends StatelessWidget {
  const _ReceiptSheet({required this.receipt, this.reference, this.document});

  final Receipt receipt;
  final String? reference;
  final Widget? document;

  @override
  Widget build(BuildContext context) => SheetBody(
    children: [
      FeeHeadline(
        over: formatPaymentKind(context.tr, receipt.kind),
        amount: moneyText(context, receipt.amount, receipt.currency),
        under: toBeginningOfSentenceCase(
          DateFormat.yMMMMEEEEd(context.tr.localeName).format(receipt.date),
        ),
      ),
      MobileCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (receipt.fee.isNotEmpty)
              FeeFact(words(context, 'Pour', 'For'), receipt.fee),
            FeeFact(
              context.tr.paymentMethod,
              formatPaymentMethod(context.tr, receipt.method),
            ),
            if (reference?.trim().isNotEmpty ?? false)
              FeeFact(words(context, 'Référence', 'Reference'), reference!),
          ],
        ),
      ),
      if (document != null) ...[const SizedBox(height: 16), document!],
    ],
  );
}

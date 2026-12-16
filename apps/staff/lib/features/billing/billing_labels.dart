import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/features/fees/fee.dart';

extension BillingLabels on StaffLabels {
  String bill(String value) => switch (value) {
    'label' => t('Frais', 'Fee'),
    'student' => t('Élève', 'Student'),
    'net' => t('Facturé', 'Billed'),
    'remaining' => t('Solde', 'Balance'),
    'applied' => t('Paiements', 'Applied'),
    'dueDate' => t('Échéance', 'Due date'),
    'status' => t('Statut', 'Status'),
    'due' => t('Solde dû', 'Balance due'),
    'pending' => t('En attente', 'Pending'),
    'partial' => t('Partiel', 'Partial'),
    'paid' => t('Payé', 'Paid'),
    'waived' => t('Exonéré', 'Waived'),
    'cancelled' => t('Annulé', 'Cancelled'),
    'overdue' => t('En retard', 'Overdue'),
    'outstanding' => t('Restant dû', 'Outstanding'),
    _ => value,
  };
  String date(String? date) => date == null
      ? t('Sans échéance', 'No due date')
      : SchoolDates.displayDate(Fee.day(date), language);
}

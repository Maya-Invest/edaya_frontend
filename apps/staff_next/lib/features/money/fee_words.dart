import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/scope.dart';

const feeCategories = ['tuition', 'transport', 'meals', 'materials', 'activities', 'other'];
const feeStatuses = ['active', 'draft', 'archived'];

String feeCategory(String? category, Translate t) => switch (category) {
  'tuition' => t('Tuition', 'Scolarité'),
  'transport' => t('Transport', 'Transport'),
  'meals' => t('Canteen', 'Cantine'),
  'materials' => t('Supplies', 'Fournitures'),
  'activities' => t('Activities', 'Activités'),
  _ => t('Other', 'Autre'),
};

IconData feeIcon(String? category) => switch (category) {
  'tuition' => Icons.school_outlined,
  'transport' => Icons.directions_bus_outlined,
  'meals' => Icons.restaurant_outlined,
  'materials' => Icons.menu_book_outlined,
  'activities' => Icons.sports_soccer_outlined,
  _ => Icons.receipt_long_outlined,
};

String feeStatus(String? status, Translate t) => switch (status) {
  'active' => t('In use', 'En service'),
  'draft' => t('Draft', 'Brouillon'),
  'archived' => t('Archived', 'Archivés'),
  _ => status ?? '—',
};

String feeMode(Json fee, Translate t) => switch (fee.obj('autoBilling')['mode']) {
  'all' => t('Every student', 'Tous les élèves'),
  'matching' => t('Some students', 'Certains élèves'),
  _ => t('By hand', 'À la main'),
};

/// When the fee is due, in one short line.
String feeSchedule(Json fee, Lang lang) {
  final t = lang.t;
  final terms = fee.obj('billingTerms');
  final parts = terms.list('installments');
  if (parts.isNotEmpty) {
    return t(
      '${parts.length} ${parts.length == 1 ? 'instalment' : 'instalments'}',
      '${parts.length} versement${parts.length > 1 ? 's' : ''}',
    );
  }
  final day = terms.opt('singleDueDate');
  return day == null ? t('No due date', 'Sans échéance') : lang.date(day.split('T').first);
}

/// Every fee of the open year. Empty when this person may bill without
/// reading the catalogue.
Future<List<Json>> loadFees(Workspace work) async {
  if (work.yearId == null || !(work.can('FINANCIAL_CONFIG_READ') || work.can('PAYMENT_READ'))) {
    return const [];
  }
  final found = <Json>[];
  try {
    while (true) {
      final part = await work.client.listEntityByPublicName('catalog-services', {
        ...work.financeScope,
        r'$limit': 500,
        r'$offset': found.length,
      });
      found.addAll(part);
      if (part.length < 500) break;
    }
  } catch (error) {
    // A cashier in charge of a few classes bills without the catalogue.
    if (forbidden(error)) return const [];
    rethrow;
  }
  return found..sort((a, b) => plain(a.s('name')).compareTo(plain(b.s('name'))));
}

bool managesFees(Workspace work) =>
    work.yearId != null &&
    work.scopes('FINANCIAL_CATALOG_MANAGE').whereType<SchoolGrantScope>().isNotEmpty;

/// Automatic billing writes bills for any student, so it asks for the right
/// to bill all of them.
bool automatesFees(Workspace work) =>
    managesFees(work) &&
    work
        .scopes('PAYMENT_RECORD')
        .any(
          (scope) => switch (scope) {
            SchoolGrantScope() => true,
            AllGrantScope(:final grain) => const {
              GrantGrain.student,
              GrantGrain.classGroup,
              GrantGrain.gradeLevel,
            }.contains(grain),
            _ => false,
          },
        );

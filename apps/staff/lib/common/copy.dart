import 'package:flutter/material.dart';
import 'package:edaya_web_design/edaya.dart';

extension Copy on BuildContext {
  String t(String fr, String en) =>
      Localizations.localeOf(this).languageCode == 'fr' ? fr : en;
  double get inset => Desk.gutter(MediaQuery.sizeOf(this).width);
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get type => Theme.of(this).textTheme;
  StaffLabels get labels =>
      StaffLabels(Localizations.localeOf(this).languageCode);
  String? roleName(String? value) => labels.roleName(value);
  String status(String? value) => labels.status(value);
}

class StaffLabels {
  const StaffLabels(this.language);
  final String language;
  String t(String fr, String en) => language == 'fr' ? fr : en;
  String resultCount(int n) =>
      n == 1 ? t('1 résultat', '1 result') : t('$n résultats', '$n results');
  String? roleName(String? value) => switch (value) {
    'owner' => t('Propriétaire', 'Owner'),
    'directeur' => t('Directeur', 'Principal'),
    'deputy_director' => t('Directeur adjoint', 'Deputy director'),
    'studies_director' => t('Directeur d’études', 'Director of studies'),
    'educateur' => t('Éducateur', 'Educator'),
    'cpe' => t('CPE / Vie scolaire', 'Pastoral / Student life'),
    'secretary' => t('Secrétaire', 'Secretary'),
    'accountant' => t('Comptable', 'Accountant'),
    'it_admin' => t('Informaticien', 'IT administrator'),
    'staff' => t('Personnel', 'Staff'),
    _ => value,
  };
  String status(String? value) => switch (value) {
    'published' => t('Publiée', 'Published'),
    'archived' => t('Archivé', 'Archived'),
    'draft' => t('Brouillon', 'Draft'),
    'active' => t('Actif', 'Active'),
    'inactive' => t('Inactif', 'Inactive'),
    'graduated' => t('Diplômé', 'Graduated'),
    _ => '—',
  };
}

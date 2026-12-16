import 'package:flutter/material.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';

Widget academicBadge(BuildContext context, Json record) {
  final honor = record['academicBadge'] == 'honor';
  final label = honor
      ? context.t('Tableau d’honneur', 'Honor roll')
      : context.t('Besoin de soutien', 'Needs support');
  return Tooltip(
    message: label,
    child: Icon(
      honor ? Icons.workspace_premium_outlined : Icons.support_outlined,
      size: Desk.icon,
      color: honor ? context.colors.primary : context.colors.error,
    ),
  );
}

Widget statusBadge(BuildContext context, Json row) => DeskStatus(
  context.status(lifeCycle(row)),
  tone: switch (lifeCycle(row)) {
    'active' => DeskTone.success,
    'graduated' => DeskTone.info,
    _ => DeskTone.neutral,
  },
);

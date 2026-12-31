import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/listing.dart';
import '../../core/scope.dart';
import 'list_bench.dart';
import 'people.dart';

/// The same correction for every kind of person.
Widget identifierForm(
  BuildContext context,
  Bench bench, {
  required String group,
  required Json row,
  required List<String> touches,
}) {
  final t = context.t;
  return FormPanel.on(
    bench,
    title: t('Correct the identifier', 'Corriger le matricule'),
    subtitle: Text(personName(row)),
    submit: t('Correct', 'Corriger'),
    done: t('Identifier corrected.', 'Matricule corrigé.'),
    allowUnchanged: false,
    items: [
      NoteItem(
        t(
          'Documents already printed keep the old identifier.',
          'Les documents déjà imprimés gardent l’ancien matricule.',
        ),
      ),
      TextItem(
        'identifier',
        t('Identifier', 'Matricule'),
        initial: row.s('identifier'),
        check: checkIdentifier(t),
      ),
    ],
    onSubmit: (values) => context.session.run('correct-human-identifier', {
      'group': group,
      'entityId': row.id,
      'expectedIdentifier': row.s('identifier'),
      'identifier': values.s('identifier').toUpperCase(),
    }, touches: touches),
  );
}

/// What a guardian may do for a student. Used from both records.
List<FormItem> linkItems(BuildContext context, Json link, Set<int> taken) {
  final t = context.t;
  return [
    ChoiceItem(
      'relationship',
      t('Relationship', 'Lien'),
      initial: link.opt('relationship') ?? 'parent',
      options: {
        for (final key in {...relationships, ?link.opt('relationship')})
          key: relationshipName(key, t),
      },
    ),
    ToggleItem('isPrimary', t('Main contact', 'Contact principal'), initial: link.on('isPrimary')),
    ToggleItem(
      'isBillingContact',
      t('Receives bills', 'Reçoit les factures'),
      initial: link.on('isBillingContact'),
    ),
    ToggleItem(
      'legalGuardian',
      t('Legal guardian', 'Responsable légal'),
      initial: link.on('legalGuardian'),
    ),
    ToggleItem(
      'canPickup',
      t('May pick the student up', 'Peut venir chercher l’élève'),
      initial: link.on('canPickup'),
    ),
    ToggleItem(
      'receivesAcademicReports',
      t('Receives report cards', 'Reçoit les bulletins'),
      initial: link['receivesAcademicReports'] != false,
    ),
    ToggleItem(
      'receivesAttendanceAlerts',
      t('Receives attendance alerts', 'Reçoit les alertes de présence'),
      initial: link['receivesAttendanceAlerts'] != false,
    ),
    ChoiceItem(
      'emergencyContactPriority',
      t('Emergency contact', 'Contact d’urgence'),
      initial: link.n('emergencyContactPriority')?.toInt(),
      options: {
        null: t('Not an emergency contact', 'N’est pas un contact d’urgence'),
        for (var i = 1; i <= 5; i++)
          if (!taken.contains(i)) i: t('Call number $i', 'À appeler en position $i'),
      },
    ),
    TextItem(
      'contactRestrictions',
      t('Contact restrictions', 'Restrictions de contact'),
      initial: link.s('contactRestrictions'),
      required: false,
      lines: 2,
      help: t(
        'Shown as a warning on both records.',
        'Affiché en avertissement sur les deux fiches.',
      ),
    ),
    TextItem('notes', t('Notes', 'Remarques'), initial: link.s('notes'), required: false, lines: 2),
  ];
}

Json linkBody(FormValues values) => {
  for (final key in const [
    'relationship',
    'isPrimary',
    'isBillingContact',
    'legalGuardian',
    'canPickup',
    'receivesAcademicReports',
    'receivesAttendanceAlerts',
    'emergencyContactPriority',
  ])
    key: values[key],
  'contactRestrictions': values.opt('contactRestrictions'),
  'notes': values.opt('notes'),
};

Set<int> takenPriorities(Iterable<Json> links, String? except) => {
  for (final link in links)
    if (link.id != except && link['emergencyContactPriority'] != null)
      link.i('emergencyContactPriority'),
};

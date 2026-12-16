import 'package:edaya_staff/common/copy.dart';
import 'package:flutter/material.dart';

import 'academic_catalog.dart';

String actionTitle(
  BuildContext context,
  CalendarAction action,
) => switch (action) {
  CalendarAction.create => context.t('Ajouter une année', 'Add year'),
  CalendarAction.editYear => context.t('Modifier l’année', 'Edit year'),
  CalendarAction.createPeriod => context.t('Ajouter une période', 'Add period'),
  CalendarAction.editPeriod => context.t('Modifier la période', 'Edit period'),
  CalendarAction.deletePeriod => context.t(
    'Supprimer la période',
    'Delete period',
  ),
  CalendarAction.deleteYear => context.t('Supprimer l’année', 'Delete year'),
  CalendarAction.archiveYear => context.t('Archiver l’année', 'Archive year'),
  CalendarAction.publishYear => context.t('Publier l’année', 'Publish year'),
  CalendarAction.publishPeriod => context.t(
    'Publier la période',
    'Publish period',
  ),
};

String issueText(BuildContext context, CalendarIssue issue) => switch (issue) {
  CalendarIssue.unavailable => context.t(
    'Cet élément n’est plus disponible.',
    'This record is no longer available.',
  ),
  CalendarIssue.archived => context.t(
    'Année archivée, en lecture seule.',
    'Archived years are read-only.',
  ),
  CalendarIssue.needDraft => context.t(
    'Réservé aux brouillons.',
    'Only available for drafts.',
  ),
  CalendarIssue.needPublished => context.t(
    'Publiez l’année avant de l’archiver.',
    'Publish the year before archiving it.',
  ),
  CalendarIssue.alreadyPublished => context.t(
    'Archivez d’abord l’année publiée.',
    'Archive the published year first.',
  ),
  CalendarIssue.removePeriods => context.t(
    'Supprimez d’abord les périodes.',
    'Delete the periods first.',
  ),
  CalendarIssue.name => context.t('Indiquez un libellé.', 'Enter a name.'),
  CalendarIssue.shortName => context.t(
    'Le nom court doit comporter de 1 à 32 caractères.',
    'Enter a short name of 1 to 32 characters.',
  ),
  CalendarIssue.dates => context.t(
    'Vérifiez les deux dates et leur ordre.',
    'Enter valid dates in chronological order.',
  ),
  CalendarIssue.excludes => context.t(
    'L’année doit couvrir toutes ses périodes.',
    'The year must include all its periods.',
  ),
  CalendarIssue.outside => context.t(
    'Les dates doivent rester dans l’année scolaire.',
    'Dates must fall within the school year.',
  ),
  CalendarIssue.overlap => context.t(
    'Ces dates chevauchent une autre période.',
    'Dates overlap another period.',
  ),
  CalendarIssue.denied => context.t(
    'Vous n’avez plus accès à cette action.',
    'You no longer have access to this action.',
  ),
  CalendarIssue.conflict => context.t(
    'Le calendrier a changé. Rechargez-le avant de continuer.',
    'The calendar changed. Reload it before continuing.',
  ),
  CalendarIssue.failed => context.t(
    'Impossible de confirmer l’enregistrement. Vérifiez le calendrier avant de réessayer.',
    'Could not confirm the save. Check the calendar before trying again.',
  ),
};

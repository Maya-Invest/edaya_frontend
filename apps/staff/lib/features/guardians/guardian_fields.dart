import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';

const identityFields = [
  'firstName',
  'lastName',
  'identifier',
  'sourceFullName',
  'occupation',
];
const contactFields = ['phone', 'alternativePhone', 'email'];
const notificationFields = [
  'emailNotificationsEnabled',
  'smsNotificationsEnabled',
  'pushNotificationsEnabled',
];
const linkFlags = [
  'isPrimary',
  'isBillingContact',
  'legalGuardian',
  'canPickup',
  'receivesAcademicReports',
  'receivesAttendanceAlerts',
];
const linkDetails = [
  'emergencyContactPriority',
  'contactRestrictions',
  'notes',
];
const relationships = [
  'mother',
  'father',
  'legal_guardian',
  'grandparent',
  'parent',
  'other',
];

extension GuardianLabels on StaffLabels {
  String guardianField(String key) => switch (key) {
    'firstName' => t('Prénom', 'First name'),
    'lastName' => t('Nom de famille', 'Last name'),
    'identifier' => t('Identifiant', 'Identifier'),
    'sourceFullName' => t('Nom complet fourni', 'Original full name'),
    'occupation' => t('Profession', 'Occupation'),
    'phone' => t('Téléphone', 'Phone'),
    'alternativePhone' => t('Téléphone secondaire', 'Other phone'),
    'email' => t('Courriel', 'Email'),
    'emailNotificationsEnabled' => t(
      'Notifications par courriel',
      'Email notifications',
    ),
    'smsNotificationsEnabled' => t('Notifications SMS', 'SMS notifications'),
    'pushNotificationsEnabled' => t('Notifications push', 'Push notifications'),
    'hasAccess' => t('Accès au portail', 'Portal access'),
    'sendAccountInvitation' => t(
      'Envoyer une invitation',
      'Send account invitation',
    ),
    'accountState' => t('Compte', 'Account'),
    'students' => t('Élèves', 'Students'),
    'relationshipSummary' => t('Liens avec les élèves', 'Relationships'),
    'isPrimary' => t('Contact principal', 'Primary contact'),
    'isBillingContact' => t('Facturation', 'Billing contact'),
    'legalGuardian' => t('Responsable légal', 'Legal guardian'),
    'canPickup' => t('Sortie autorisée', 'Authorized pickup'),
    'receivesAcademicReports' => t('Bulletins', 'Academic reports'),
    'receivesAttendanceAlerts' => t('Alertes d’absence', 'Attendance alerts'),
    'emergencyContactPriority' => t(
      'Priorité en cas d’urgence',
      'Emergency priority',
    ),
    'contactRestrictions' => t(
      'Restrictions de contact',
      'Contact restrictions',
    ),
    'notes' => t('Notes', 'Notes'),
    'mother' => t('Mère', 'Mother'),
    'father' => t('Père', 'Father'),
    'parent' => t('Parent', 'Parent'),
    'grandparent' => t('Grand-parent', 'Grandparent'),
    'legal_guardian' => t('Responsable légal', 'Legal guardian'),
    'other' => t('Autre', 'Other'),
    _ => key,
  };

  String guardianValue(Json row, String key) {
    if (key == 'accountState') {
      return row['subjectId'] == null
          ? t('Non lié', 'Unlinked')
          : t('Lié', 'Linked');
    }
    if (key == 'students' || key == 'relationshipSummary') {
      final values = rows(row['links'] ?? []).map((link) {
        final student = link['student'] as Json?;
        final label = student == null
            ? t('Accès limité', 'Restricted')
            : name(student);
        if (key == 'students') return label;
        return [
          label,
          guardianField(link['relationship'] ?? 'parent'),
          for (final flag in [...linkFlags, ...linkDetails])
            if (link[flag] != null)
              '${guardianField(flag)} · ${guardianValue(link, flag)}',
        ].join(' · ');
      });
      return values.isEmpty ? '—' : values.join('; ');
    }
    return switch (row[key]) {
      true => t('Oui', 'Yes'),
      false => t('Non', 'No'),
      null || '' => '—',
      final value => value.toString(),
    };
  }
}

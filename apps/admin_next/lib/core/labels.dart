import 'package:flutter/material.dart';

import '../ui/controls.dart';
import '../ui/lang.dart';

typedef Copy = (String en, String fr);

const Map<String, Copy> permissionLabels = {
  'PLATFORM_USER_READ': ('View operators', 'Consulter les opérateurs'),
  'PLATFORM_USER_MANAGE': ('Manage operators', 'Gérer les opérateurs'),
  'PLATFORM_SCHOOL_READ': ('View schools', 'Consulter les écoles'),
  'PLATFORM_SCHOOL_MANAGE': ('Manage school access', 'Gérer l’accès aux écoles'),
  'PLATFORM_SETTINGS_READ': ('View system settings', 'Consulter les paramètres du système'),
  'PLATFORM_SETTINGS_MANAGE': ('Manage system settings', 'Gérer les paramètres du système'),
  'PLATFORM_ORGANIZATION_READ': ('View organizations', 'Consulter les organisations'),
  'PLATFORM_ORGANIZATION_MANAGE': ('Manage organizations', 'Gérer les organisations'),
  'PLATFORM_INVITATION_READ': (
    'View creation invitations',
    'Consulter les invitations de création',
  ),
  'PLATFORM_INVITATION_MANAGE': (
    'Manage creation invitations',
    'Gérer les invitations de création',
  ),
  'PLATFORM_SUPPORT_READ': ('View support cases', 'Consulter les demandes d’assistance'),
  'PLATFORM_SUPPORT_MANAGE': ('Manage support cases', 'Gérer les demandes d’assistance'),
  'PLATFORM_SUPPORT_ACCESS': (
    'Request consented support access',
    'Demander un accès d’assistance consenti',
  ),
  'PLATFORM_ACCOUNT_READ': ('Inspect accounts', 'Consulter les comptes'),
  'PLATFORM_ACCOUNT_SESSIONS_REVOKE': (
    'Revoke account sessions',
    'Révoquer les sessions des comptes',
  ),
  'PLATFORM_AUDIT_READ': ('View activity history', 'Consulter l’historique d’activité'),
  'PLATFORM_OPERATIONS_READ': ('View operations', 'Consulter les opérations'),
  'PLATFORM_OPERATIONS_RETRY': ('Retry eligible operations', 'Relancer les opérations admissibles'),
  'PLATFORM_ANALYTICS_READ': ('View adoption metrics', 'Consulter les indicateurs d’adoption'),
  'PLATFORM_NOTIFICATION_LOG_READ': (
    'Inspect notification deliveries',
    'Consulter les envois de notifications',
  ),
  'S2S_CLIENT_READ': ('View integrations', 'Consulter les intégrations'),
  'S2S_CLIENT_MANAGE': ('Manage integration credentials', 'Gérer les accès des intégrations'),
};

const Map<String, (String en, String fr, Tone tone)> _states = {
  'accepted_only': ('Provider accepted', 'Accepté par le prestataire', Tone.info),
  'confirmed_delivered': ('Delivery confirmed', 'Livraison confirmée', Tone.ok),
  'read': ('Read', 'Lu', Tone.ok),
  'skipped': ('Skipped', 'Ignoré', Tone.neutral),
  'dead': ('Retries exhausted', 'Tentatives épuisées', Tone.danger),
  'pending': ('Pending', 'En attente', Tone.info),
  'consumed': ('Used', 'Utilisée', Tone.ok),
  'revoked': ('Revoked', 'Révoqué', Tone.neutral),
  'superseded': ('Replaced', 'Remplacé', Tone.neutral),
  'expired': ('Expired', 'Expiré', Tone.neutral),
  'queued': ('Queued', 'En file', Tone.info),
  'accepted': ('Accepted', 'Accepté', Tone.info),
  'sent': ('Sent', 'Envoyé', Tone.info),
  'delivered': ('Delivered', 'Livré', Tone.ok),
  'failed': ('Failed', 'Échoué', Tone.danger),
  'uncertain': ('Unconfirmed', 'Non confirmé', Tone.warn),
  'suppressed': ('Suppressed', 'Envoi bloqué', Tone.neutral),
  'not_sent': ('Not sent', 'Non envoyé', Tone.neutral),
  'open': ('Open', 'Ouvert', Tone.info),
  'in-progress': ('In progress', 'En cours', Tone.primary),
  'waiting-for-school': ('Waiting for school', 'En attente de l’école', Tone.warn),
  'resolved': ('Resolved', 'Résolu', Tone.ok),
  'closed': ('Closed', 'Fermé', Tone.neutral),
  'normal': ('Normal', 'Normale', Tone.neutral),
  'high': ('High', 'Élevée', Tone.warn),
  'urgent': ('Urgent', 'Urgente', Tone.danger),
  'requested': ('Waiting for consent', 'En attente du consentement', Tone.warn),
  'approved': ('Approved', 'Approuvé', Tone.ok),
  'denied': ('Denied', 'Refusé', Tone.warn),
  'succeeded': ('Succeeded', 'Réussi', Tone.ok),
  'active': ('Active', 'Actif', Tone.ok),
  'disabled': ('Disabled', 'Désactivé', Tone.neutral),
  'running': ('Running', 'En cours', Tone.info),
  'completed': ('Completed', 'Terminé', Tone.ok),
  'cancelled': ('Cancelled', 'Annulé', Tone.neutral),
};

const Map<String, Copy> _words = {
  'staff': ('Staff', 'Personnel'),
  'guardian': ('Guardian', 'Responsable'),
  'student': ('Student', 'Élève'),
  'teacher': ('Teacher', 'Enseignant'),
  'email': ('Email', 'Courriel'),
  'phone': ('Phone', 'Téléphone'),
  'push': ('Push', 'Push'),
  'sms': ('SMS', 'SMS'),
  'whatsapp': ('WhatsApp', 'WhatsApp'),
  'school.summary': ('School summary', 'Résumé de l’école'),
  'school.structure': ('Structure counts', 'Totaux de structure'),
  'school.onboarding': ('Setup progress', 'Progression de la configuration'),
};

/// The audited actions the platform records. Unknown actions show their code.
const Map<String, Copy> actionLabels = {
  'platform.school.update': ('Changed school access', 'Accès d’une école modifié'),
  'platform.organization.save': ('Saved an organization', 'Organisation enregistrée'),
  'platform.creation-invitation.issue': (
    'Sent a school creation invitation',
    'Invitation de création envoyée',
  ),
  'platform.creation-invitation.resend': (
    'Resent a school creation invitation',
    'Invitation de création renvoyée',
  ),
  'platform.creation-invitation.revoke': (
    'Revoked a school creation invitation',
    'Invitation de création révoquée',
  ),
  'platform.operator.create': ('Added an operator', 'Opérateur ajouté'),
  'platform.operator.update': ('Changed operator access', 'Accès d’un opérateur modifié'),
  'platform.settings.update': ('Changed platform settings', 'Paramètres modifiés'),
  'platform.integration.create': ('Created an integration', 'Intégration créée'),
  'platform.integration.update': ('Changed an integration', 'Intégration modifiée'),
  'platform.integration.rotate': ('Rotated an API key', 'Clé API renouvelée'),
  'platform.integration.revoke': ('Revoked an integration', 'Intégration révoquée'),
  'platform.operation.retry': ('Retried a background job', 'Tâche relancée'),
  'platform.account.inspect': ('Looked up an account', 'Compte consulté'),
  'platform.account.sessions-revoked': (
    'Revoked account sessions',
    'Sessions d’un compte révoquées',
  ),
  'support.case.create': ('Opened a support case', 'Dossier d’assistance ouvert'),
  'support.case.update': ('Updated a support case', 'Dossier d’assistance modifié'),
  'support.case.reply': ('Replied to a support case', 'Réponse à un dossier'),
  'support.access.request': ('Requested temporary access', 'Accès temporaire demandé'),
  'support.access.decide': ('Decided on temporary access', 'Décision sur un accès temporaire'),
  'support.access.read': ('Read school data under consent', 'Données d’école lues avec accord'),
  'onboarding.school_registered': ('Registered a school', 'École enregistrée'),
  'onboarding.school_provisioned': ('Finished setting up a school', 'École mise en service'),
  'school.ownership-transfer.issue': (
    'Started an ownership transfer',
    'Transfert de propriété lancé',
  ),
  'school.preferences.update': ('Changed school preferences', 'Préférences d’école modifiées'),
  'school.creation-invitation.accept': (
    'Accepted a creation invitation',
    'Invitation de création acceptée',
  ),
  'school.ownership-transfer.accept': (
    'Accepted an ownership transfer',
    'Transfert de propriété accepté',
  ),
};

const Map<String, Copy> eventLabels = {
  'announcement.published': ('Announcement', 'Annonce'),
  'report_card.published': ('Report card', 'Bulletin'),
  'attendance.recorded': ('Attendance', 'Présence'),
  'assessment.result_recorded': ('Assessment result', 'Résultat d’évaluation'),
  'assessment.due_soon': ('Assessment due soon', 'Évaluation à venir'),
  'calendar.event_reminder': ('Calendar reminder', 'Rappel d’agenda'),
  'incident.recorded': ('Incident', 'Incident'),
  'payment.recorded': ('Payment', 'Paiement'),
};

/// The four steps of the school setup in the school app.
const setupSteps = <Copy>[
  ('School', 'École'),
  ('Structure', 'Structure'),
  ('Staff', 'Personnel'),
  ('Finish', 'Finalisation'),
];

extension Labels on BuildContext {
  String copy(Copy? value, String fallback) => value == null ? fallback : t(value.$1, value.$2);

  String permission(String code) => copy(permissionLabels[code], code);
  String action(String code) => copy(actionLabels[code], code);
  String event(String code) => copy(eventLabels[code], code);

  String word(String? code) {
    if (code == null) return '—';
    final state = _states[code];
    if (state != null) return t(state.$1, state.$2);
    return copy(_words[code], code);
  }

  Tone tone(String code) => _states[code]?.$3 ?? Tone.neutral;

  Widget status(String code) => StatusPill(word(code), tone: tone(code));
}

IconData channelIcon(String channel) => switch (channel) {
  'email' => Icons.mail_outline,
  'sms' => Icons.sms_outlined,
  'whatsapp' => Icons.chat_outlined,
  _ => Icons.notifications_none,
};

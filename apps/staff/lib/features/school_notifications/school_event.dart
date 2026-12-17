import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';

/// Mirrors the staff event catalog in notification-templates/catalog.ts.
enum EventGroup {
  communications('Communications', 'Communications'),
  academic('Pédagogie', 'Academic'),
  attendance('Assiduité & discipline', 'Attendance & discipline'),
  students('Élèves', 'Students'),
  invitations('Invitations', 'Invitations');

  const EventGroup(this.fr, this.en);
  final String fr, en;
  String label(StaffLabels labels) => labels.t(fr, en);
}

enum SchoolEvent {
  announcementPublished(
    'announcement.published',
    EventGroup.communications,
    'Annonce publiée',
    'Announcement published',
    [
      'schoolName',
      'announcementTitle',
      'announcementBody',
      'announcementBodyShort',
      'priorityLabel',
    ],
  ),
  calendarEventReminder(
    'calendar.event_reminder',
    EventGroup.communications,
    'Rappel d\'événement',
    'Calendar event reminder',
    [
      'schoolName',
      'eventTitle',
      'startDate',
      'endDate',
      'dateRange',
      'scopeLabel',
    ],
  ),
  familyFeedbackOpened(
    'family_feedback.opened',
    EventGroup.communications,
    'Avis des familles ouvert',
    'Family feedback opened',
    ['schoolName', 'campaignTitle', 'closesAtLabel', 'targetCount'],
  ),
  familyFeedbackReminder(
    'family_feedback.reminder',
    EventGroup.communications,
    'Rappel avis des familles',
    'Family feedback reminder',
    ['schoolName', 'campaignTitle', 'closesAtLabel', 'pendingCount'],
  ),
  familyFeedbackPublished(
    'family_feedback.published',
    EventGroup.communications,
    'Avis des familles publié',
    'Family feedback published',
    ['schoolName', 'campaignTitle', 'targetCount'],
  ),
  familyFeedbackPurgeReminder(
    'family_feedback.purge_reminder',
    EventGroup.communications,
    'Rappel de suppression des avis',
    'Family feedback deletion reminder',
    ['schoolName', 'campaignTitle', 'purgeAtLabel'],
  ),
  reportCardPublished(
    'report_card.published',
    EventGroup.academic,
    'Bulletin publié',
    'Report card published',
    ['schoolName', 'studentName', 'periodName', 'classGroupName'],
  ),
  assessmentResultRecorded(
    'assessment.result_recorded',
    EventGroup.academic,
    'Résultat d\'évaluation enregistré',
    'Assessment result recorded',
    [
      'schoolName',
      'studentName',
      'assessmentTitle',
      'subjectName',
      'periodName',
      'score',
      'maxScore',
      'scoreDisplay',
    ],
  ),
  assessmentDueSoon(
    'assessment.due_soon',
    EventGroup.academic,
    'Évaluation bientôt due',
    'Assessment due soon',
    [
      'schoolName',
      'assessmentTitle',
      'dueDate',
      'dueDateLabel',
      'classGroupName',
      'subjectName',
    ],
  ),
  attendanceRecorded(
    'attendance.recorded',
    EventGroup.attendance,
    'Assiduité enregistrée',
    'Attendance recorded',
    [
      'schoolName',
      'studentName',
      'status',
      'statusLabel',
      'sessionTitle',
      'sessionDate',
      'sessionTime',
      'sessionTimeRange',
      'classGroupName',
    ],
  ),
  incidentRecorded(
    'incident.recorded',
    EventGroup.attendance,
    'Incident enregistré',
    'Incident recorded',
    [
      'schoolName',
      'studentName',
      'incidentTitle',
      'incidentDescription',
      'incidentDate',
      'incidentKindLabel',
    ],
  ),
  studentPhotoApproved(
    'student_photo.approved',
    EventGroup.students,
    'Photo d\'élève approuvée',
    'Student photo approved',
    ['schoolName', 'studentName'],
  ),
  studentPhotoRejected(
    'student_photo.rejected',
    EventGroup.students,
    'Photo d\'élève refusée',
    'Student photo not approved',
    ['schoolName', 'studentName', 'rejectionReason'],
  ),
  accountInvitation(
    'account_invitation',
    EventGroup.invitations,
    'Invitation de compte',
    'Account invitation',
    ['schoolName', 'inviteeName', 'inviteUrl', 'expiresAt', 'actorKind'],
  );

  const SchoolEvent(this.key, this.group, this.fr, this.en, this.variables);
  final String key, fr, en;
  final EventGroup group;
  final List<String> variables;
  String label(StaffLabels labels) => labels.t(fr, en);
  static SchoolEvent? fromKey(String? key) =>
      values.where((e) => e.key == key).firstOrNull;
  bool get invitation => this == accountInvitation;
  List<String> get supported => invitation
      ? const ['email', 'sms']
      : const ['in_app', 'email', 'push', 'sms'];
  List<String> get previews => invitation
      ? const ['email', 'sms', 'whatsapp']
      : const ['inbox', 'email', 'push', 'sms', 'whatsapp'];
  List<String> enabled(Json settings) {
    if (invitation) {
      final policy = settings['phonePolicy'];
      final enabled = policy == null
          ? settings['invitationSmsEnabled'] == true
          : (policy['invitation']['allowed'] as List).isNotEmpty;
      return ['email', if (enabled) 'sms'];
    }
    final switches = settings[this.name];
    if (switches == null) return [];
    return [
      'in_app',
      for (final c in const ['email', 'push', 'sms'])
        if (switches['enable_$c'] == true) c,
    ];
  }
}

String channelName(String channel, StaffLabels labels) => switch (channel) {
  'inbox' || 'in_app' => 'In-app',
  'email' => labels.t('E-mail', 'Email'),
  'push' => 'Push',
  'sms' => labels.t('Téléphone', 'Phone'),
  'whatsapp' => 'WhatsApp',
  _ => channel,
};
String methodName(String channel, StaffLabels labels) =>
    channel == 'sms' ? 'SMS' : channelName(channel, labels);
String templateLabel(String id, StaffLabels labels) => switch (id) {
  'variable.schoolName' => labels.t('Nom de l’école', 'School name'),
  'variable.announcementTitle' => labels.t(
    'Titre de l’annonce',
    'Announcement title',
  ),
  'variable.announcementBody' => labels.t(
    'Contenu de l’annonce',
    'Announcement content',
  ),
  'variable.announcementBodyShort' => labels.t(
    'Résumé de l’annonce',
    'Short announcement content',
  ),
  'variable.priorityLabel' => labels.t('Libellé de priorité', 'Priority label'),
  'variable.studentName' => labels.t('Nom de l’élève', 'Student name'),
  'variable.periodName' => labels.t(
    'Nom de la période scolaire',
    'Academic period name',
  ),
  'variable.classGroupName' => labels.t('Nom de la classe', 'Class name'),
  'variable.status' => labels.t('Code de présence', 'Attendance status code'),
  'variable.statusLabel' => labels.t(
    'Libellé de présence',
    'Attendance status label',
  ),
  'variable.sessionTitle' => labels.t('Titre de la séance', 'Lesson title'),
  'variable.sessionDate' => labels.t('Date de la séance', 'Lesson date'),
  'variable.sessionTime' => labels.t(
    'Heure de début de la séance',
    'Lesson start time',
  ),
  'variable.sessionTimeRange' => labels.t(
    'Plage horaire de la séance',
    'Lesson time range',
  ),
  'variable.assessmentTitle' => labels.t(
    'Titre de l’évaluation',
    'Assessment title',
  ),
  'variable.subjectName' => labels.t('Nom de la matière', 'Subject name'),
  'variable.score' => labels.t('Note enregistrée', 'Recorded score'),
  'variable.maxScore' => labels.t('Note maximale', 'Maximum score'),
  'variable.scoreDisplay' => labels.t('Note mise en forme', 'Formatted score'),
  'variable.incidentTitle' => labels.t('Titre de l’incident', 'Incident title'),
  'variable.incidentDescription' => labels.t(
    'Description de l’incident',
    'Incident description',
  ),
  'variable.incidentDate' => labels.t('Date de l’incident', 'Incident date'),
  'variable.incidentKindLabel' => labels.t(
    'Libellé du type d’incident',
    'Incident kind label',
  ),
  'variable.dueDate' => labels.t('Date d’échéance', 'Due date'),
  'variable.dueDateLabel' => labels.t(
    'Date d’échéance mise en forme',
    'Formatted due date',
  ),
  'variable.startDate' => labels.t('Date de début', 'Start date'),
  'variable.endDate' => labels.t('Date de fin', 'End date'),
  'variable.dateRange' => labels.t('Plage de dates', 'Date range'),
  'variable.eventTitle' => labels.t(
    'Titre de l’événement',
    'Calendar event title',
  ),
  'variable.scopeLabel' => labels.t(
    'Libellé du périmètre du public',
    'Audience scope label',
  ),
  'variable.inviteeName' => labels.t(
    'Nom de la personne invitée',
    'Invited person name',
  ),
  'variable.expiresAt' => labels.t(
    'Expiration de l’invitation',
    'Invitation expiry',
  ),
  'variable.actorKind' => labels.t(
    'Type de compte invité',
    'Invited account kind',
  ),
  'variable.teacherName' => labels.t('Nom de l’enseignant', 'Teacher name'),
  'variable.campaignTitle' => labels.t(
    'Titre de la campagne de retour des familles',
    'Feedback campaign title',
  ),
  'variable.targetCount' => labels.t(
    'Nombre d’enseignants/matières concernés',
    'Number of teacher/subject targets',
  ),
  'variable.pendingCount' => labels.t(
    'Questionnaires restants à compléter',
    'Remaining questionnaires to complete',
  ),
  'variable.closesAtLabel' => labels.t(
    'Date de clôture du retour des familles',
    'Feedback closing date',
  ),
  'variable.purgeAtLabel' => labels.t(
    'Date prévue de suppression des retours',
    'Scheduled feedback deletion date',
  ),
  'variable.inviteUrl' => labels.t('Lien d\'invitation', 'Invitation link'),
  'variable.rejectionReason' => labels.t(
    'Motif du refus de la photo',
    'Reason the photo was not approved',
  ),
  'whatsappStatus.approved' => labels.t('Approuvé', 'Approved'),
  'whatsappStatus.pending' => labels.t(
    'En attente d\'approbation',
    'Awaiting approval',
  ),
  'whatsappStatus.paused' => labels.t('Suspendu', 'Paused'),
  'whatsappStatus.rejected' => labels.t('Refusé', 'Rejected'),
  'whatsappStatus.disabled' => labels.t('Désactivé', 'Disabled'),
  'whatsappStatus.unknown' => labels.t('Non confirmé', 'Not confirmed'),
  'availabilityReason.CHANNEL_UNAVAILABLE' => labels.t(
    'ce canal est indisponible',
    'this channel is unavailable',
  ),
  'availabilityReason.TEMPLATE_UNAVAILABLE' => labels.t(
    'aucun modèle disponible pour ce canal',
    'no template is available for this channel',
  ),
  'availabilityReason.DISABLED_IN_CONFIGURATION' => labels.t(
    'non configuré pour cet environnement',
    'not set up for this environment',
  ),
  'availabilityReason.PROVIDER_REJECTING' => labels.t(
    'le fournisseur a refusé tous les messages récents',
    'the provider rejected every recent message',
  ),
  'availabilityReason.WHATSAPP_STATUS_UNKNOWN' => labels.t(
    'approbation du modèle WhatsApp pas encore confirmée',
    'WhatsApp template approval not confirmed yet',
  ),
  'availabilityReason.WHATSAPP_VARIANT_UNAVAILABLE' => labels.t(
    'un modèle WhatsApp est suspendu ou non approuvé',
    'a WhatsApp template is paused or not approved',
  ),
  'availabilityReason.CHANNEL_NOT_USED_FOR_INVITATIONS' => labels.t(
    'non utilisé pour les invitations',
    'not used for invitations',
  ),
  'availabilityReason.WHATSAPP_TEMPLATE_UNAVAILABLE' => labels.t(
    'aucun modèle WhatsApp pour cet événement',
    'no WhatsApp template for this event',
  ),
  'availabilityReason.WHATSAPP_TEMPLATE_VARIABLE_MISSING' => labels.t(
    'il manque une valeur au modèle WhatsApp',
    'the WhatsApp template is missing a value',
  ),
  'availabilityReason.WHATSAPP_TEMPLATE_PAUSED' => labels.t(
    'le modèle WhatsApp est suspendu par Meta',
    'the WhatsApp template is paused by Meta',
  ),
  'availabilityReason.WHATSAPP_TEMPLATE_REJECTED' => labels.t(
    'le modèle WhatsApp a été refusé par Meta',
    'the WhatsApp template was rejected by Meta',
  ),
  'availabilityReason.WHATSAPP_TEMPLATE_PENDING' => labels.t(
    'le modèle WhatsApp attend l\'approbation de Meta',
    'the WhatsApp template is awaiting Meta approval',
  ),
  'availabilityReason.WHATSAPP_TEMPLATE_DISABLED' => labels.t(
    'le modèle WhatsApp est désactivé',
    'the WhatsApp template is disabled',
  ),
  'audience.family' => labels.t('Familles', 'Families'),
  'audience.staff' => labels.t('Personnel', 'Staff'),
  _ when id.startsWith('availabilityReason.') => labels.t(
    'service indisponible',
    'service unavailable',
  ),
  _ => id.split('.').last,
};

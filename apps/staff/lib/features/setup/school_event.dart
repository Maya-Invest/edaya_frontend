import '../../core/errors.dart';
import '../../core/json.dart';

/// What the school can be told about, and how each message may travel.
enum EventGroup {
  communications('Communications', 'Communications'),
  academic('Pédagogie', 'Academic'),
  attendance('Assiduité & discipline', 'Attendance & discipline'),
  students('Élèves', 'Students'),
  invitations('Invitations', 'Invitations');

  const EventGroup(this.fr, this.en);
  final String fr, en;
  String label(Translate t) => t(en, fr);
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
    ['schoolName', 'eventTitle', 'startDate', 'endDate', 'dateRange', 'scopeLabel'],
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
    ['schoolName', 'assessmentTitle', 'dueDate', 'dueDateLabel', 'classGroupName', 'subjectName'],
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
  String label(Translate t) => t(en, fr);
  static SchoolEvent? fromKey(String? key) => values.where((e) => e.key == key).firstOrNull;
  bool get invitation => this == accountInvitation;
  List<String> get supported =>
      invitation ? const ['email', 'sms'] : const ['in_app', 'email', 'push', 'sms'];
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
    final switches = settings[name];
    if (switches == null) return [];
    return [
      'in_app',
      for (final c in const ['email', 'push', 'sms'])
        if (switches['enable_$c'] == true) c,
    ];
  }
}

String channelName(String channel, Translate t) => switch (channel) {
  'inbox' || 'in_app' => t('In the app', 'Dans l’application'),
  'email' => t('Email', 'E-mail'),
  'push' => t('Phone notification', 'Notification sur le téléphone'),
  'sms' => t('Text message', 'Message texte'),
  'whatsapp' => 'WhatsApp',
  _ => channel,
};
String methodName(String channel, Translate t) =>
    channel == 'sms' ? 'SMS' : channelName(channel, t);
String templateLabel(String id, Translate t) => switch (id) {
  'variable.schoolName' => t('School name', 'Nom de l’école'),
  'variable.announcementTitle' => t('Announcement title', 'Titre de l’annonce'),
  'variable.announcementBody' => t('Announcement content', 'Contenu de l’annonce'),
  'variable.announcementBodyShort' => t('Short announcement content', 'Résumé de l’annonce'),
  'variable.priorityLabel' => t('Priority label', 'Libellé de priorité'),
  'variable.studentName' => t('Student name', 'Nom de l’élève'),
  'variable.periodName' => t('Academic period name', 'Nom de la période scolaire'),
  'variable.classGroupName' => t('Class name', 'Nom de la classe'),
  'variable.status' => t('Attendance status code', 'Code de présence'),
  'variable.statusLabel' => t('Attendance status label', 'Libellé de présence'),
  'variable.sessionTitle' => t('Lesson title', 'Titre de la séance'),
  'variable.sessionDate' => t('Lesson date', 'Date de la séance'),
  'variable.sessionTime' => t('Lesson start time', 'Heure de début de la séance'),
  'variable.sessionTimeRange' => t('Lesson time range', 'Plage horaire de la séance'),
  'variable.assessmentTitle' => t('Assessment title', 'Titre de l’évaluation'),
  'variable.subjectName' => t('Subject name', 'Nom de la matière'),
  'variable.score' => t('Recorded score', 'Note enregistrée'),
  'variable.maxScore' => t('Maximum score', 'Note maximale'),
  'variable.scoreDisplay' => t('Formatted score', 'Note mise en forme'),
  'variable.incidentTitle' => t('Incident title', 'Titre de l’incident'),
  'variable.incidentDescription' => t('Incident description', 'Description de l’incident'),
  'variable.incidentDate' => t('Incident date', 'Date de l’incident'),
  'variable.incidentKindLabel' => t('Incident kind label', 'Libellé du type d’incident'),
  'variable.dueDate' => t('Due date', 'Date d’échéance'),
  'variable.dueDateLabel' => t('Formatted due date', 'Date d’échéance mise en forme'),
  'variable.startDate' => t('Start date', 'Date de début'),
  'variable.endDate' => t('End date', 'Date de fin'),
  'variable.dateRange' => t('Date range', 'Plage de dates'),
  'variable.eventTitle' => t('Calendar event title', 'Titre de l’événement'),
  'variable.scopeLabel' => t('Audience scope label', 'Libellé du périmètre du public'),
  'variable.inviteeName' => t('Invited person name', 'Nom de la personne invitée'),
  'variable.expiresAt' => t('Invitation expiry', 'Expiration de l’invitation'),
  'variable.actorKind' => t('Invited account kind', 'Type de compte invité'),
  'variable.teacherName' => t('Teacher name', 'Nom de l’enseignant'),
  'variable.campaignTitle' => t(
    'Feedback campaign title',
    'Titre de la campagne de retour des familles',
  ),
  'variable.targetCount' => t(
    'Number of teacher/subject targets',
    'Nombre d’enseignants/matières concernés',
  ),
  'variable.pendingCount' => t(
    'Remaining questionnaires to complete',
    'Questionnaires restants à compléter',
  ),
  'variable.closesAtLabel' => t('Feedback closing date', 'Date de clôture du retour des familles'),
  'variable.purgeAtLabel' => t(
    'Scheduled feedback deletion date',
    'Date prévue de suppression des retours',
  ),
  'variable.inviteUrl' => t('Invitation link', 'Lien d\'invitation'),
  'variable.rejectionReason' => t(
    'Reason the photo was not approved',
    'Motif du refus de la photo',
  ),
  'whatsappStatus.approved' => t('Approved', 'Approuvé'),
  'whatsappStatus.pending' => t('Awaiting approval', 'En attente d\'approbation'),
  'whatsappStatus.paused' => t('Paused', 'Suspendu'),
  'whatsappStatus.rejected' => t('Rejected', 'Refusé'),
  'whatsappStatus.disabled' => t('Disabled', 'Désactivé'),
  'whatsappStatus.unknown' => t('Not confirmed', 'Non confirmé'),
  'availabilityReason.CHANNEL_UNAVAILABLE' => t(
    'this channel is unavailable',
    'ce canal est indisponible',
  ),
  'availabilityReason.TEMPLATE_UNAVAILABLE' => t(
    'no template is available for this channel',
    'aucun modèle disponible pour ce canal',
  ),
  'availabilityReason.DISABLED_IN_CONFIGURATION' => t(
    'not set up for this environment',
    'non configuré pour cet environnement',
  ),
  'availabilityReason.PROVIDER_REJECTING' => t(
    'the provider rejected every recent message',
    'le fournisseur a refusé tous les messages récents',
  ),
  'availabilityReason.WHATSAPP_STATUS_UNKNOWN' => t(
    'WhatsApp template approval not confirmed yet',
    'approbation du modèle WhatsApp pas encore confirmée',
  ),
  'availabilityReason.WHATSAPP_VARIANT_UNAVAILABLE' => t(
    'a WhatsApp template is paused or not approved',
    'un modèle WhatsApp est suspendu ou non approuvé',
  ),
  'availabilityReason.CHANNEL_NOT_USED_FOR_INVITATIONS' => t(
    'not used for invitations',
    'non utilisé pour les invitations',
  ),
  'availabilityReason.WHATSAPP_TEMPLATE_UNAVAILABLE' => t(
    'no WhatsApp template for this event',
    'aucun modèle WhatsApp pour cet événement',
  ),
  'availabilityReason.WHATSAPP_TEMPLATE_VARIABLE_MISSING' => t(
    'the WhatsApp template is missing a value',
    'il manque une valeur au modèle WhatsApp',
  ),
  'availabilityReason.WHATSAPP_TEMPLATE_PAUSED' => t(
    'the WhatsApp template is paused by Meta',
    'le modèle WhatsApp est suspendu par Meta',
  ),
  'availabilityReason.WHATSAPP_TEMPLATE_REJECTED' => t(
    'the WhatsApp template was rejected by Meta',
    'le modèle WhatsApp a été refusé par Meta',
  ),
  'availabilityReason.WHATSAPP_TEMPLATE_PENDING' => t(
    'the WhatsApp template is awaiting Meta approval',
    'le modèle WhatsApp attend l\'approbation de Meta',
  ),
  'availabilityReason.WHATSAPP_TEMPLATE_DISABLED' => t(
    'the WhatsApp template is disabled',
    'le modèle WhatsApp est désactivé',
  ),
  'audience.family' => t('Families', 'Familles'),
  'audience.staff' => t('Staff', 'Personnel'),
  _ when id.startsWith('availabilityReason.') => t('service unavailable', 'service indisponible'),
  _ => id.split('.').last,
};

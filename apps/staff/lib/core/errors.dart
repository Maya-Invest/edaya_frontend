import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_auth/edaya_auth.dart';

import 'import_problems.dart';

/// Reads made side by side fail together, wrapped in one error. This is the
/// first of them.
Object cause(Object error) {
  if (error is! ParallelWaitError) return error;
  final errors = switch (error.errors) {
    final List<Object?> list => list,
    (final Object? a, final Object? b) => [a, b],
    (final Object? a, final Object? b, final Object? c) => [a, b, c],
    (final Object? a, final Object? b, final Object? c, final Object? d) => [a, b, c, d],
    (final Object? a, final Object? b, final Object? c, final Object? d, final Object? e) => [
      a,
      b,
      c,
      d,
      e,
    ],
    (
      final Object? a,
      final Object? b,
      final Object? c,
      final Object? d,
      final Object? e,
      final Object? f,
    ) =>
      [a, b, c, d, e, f],
    _ => const <Object?>[],
  };
  final first = errors.whereType<AsyncError>().firstOrNull;
  return first == null ? error : cause(first.error);
}

String? errorCode(Object error) => switch (cause(error)) {
  ApiError(body: {'code': final String code}) => code,
  ApiError(body: {'error': {'code': final String code}}) => code,
  AuthError(:final code) => code,
  _ => null,
};

/// Whether the server certainly refused. Otherwise a change may have happened.
bool refused(Object error) => switch (cause(error)) {
  ApiError(:final status) => status < 500 && status != 408 && status != 429,
  _ => false,
};

bool forbidden(Object error) => _status(error) == 403;
bool missing(Object error) => _status(error) == 404;
int? _status(Object error) => switch (cause(error)) {
  ApiError(:final status) => status,
  _ => null,
};

/// Raised by a page when an input cannot be sent. Its text is already in the
/// person's language.
class Refusal implements Exception {
  const Refusal(this.message);
  final String message;
  @override
  String toString() => message;
}

/// The person looked at what a change would do and chose not to make it.
class Stopped implements Exception {
  const Stopped();
}

typedef Translate = String Function(String en, String fr);

/// Why something could not be read.
String describeRead(Object error, Translate t) => forbidden(error)
    ? t('You do not have access to this information.', 'Vous n’avez pas accès à ces informations.')
    : describeError(error, t, reading: true);

/// What happened and what to do about it. Unknown codes stay visible so a
/// report to support is useful.
String describeError(Object error, Translate t, {bool reading = false}) {
  if (error is Stopped) return '';
  if (error is Refusal) return error.message;
  final code = errorCode(error);
  final known = switch (code) {
    'IDENTIFIER_UNAVAILABLE' || 'DUPLICATE_IDENTIFIER' => t(
      'Someone in this school already has this identifier. Check it, or open the existing record.',
      'Cet identifiant est déjà utilisé dans l’école. Vérifiez-le ou ouvrez la fiche existante.',
    ),
    'ASSESSMENT_MARKS_FROZEN' => t(
      'The marks of this assessment are submitted, so it can no longer change. Ask for a correction instead.',
      'Les notes de cette évaluation sont transmises : elle ne peut plus changer. Demandez plutôt une correction.',
    ),
    'CONVERSATION_CHANGED' => t(
      'A new message arrived meanwhile. Read it, then send your reply again.',
      'Un nouveau message est arrivé entre-temps. Lisez-le, puis renvoyez votre réponse.',
    ),
    'PUBLISH_WITHOUT_TARGETS' => t(
      'Choose who receives this announcement first.',
      'Choisissez d’abord les destinataires de cette annonce.',
    ),
    'ANNOUNCEMENT_TARGET_NOT_DRAFT' || 'ARCHIVE_REQUIRES_PUBLISHED_ANNOUNCEMENT' => t(
      'Someone published or archived this announcement meanwhile. Refresh to see it.',
      'Cette annonce a été publiée ou archivée entre-temps. Actualisez pour la voir.',
    ),
    'FAMILY_FEEDBACK_LIFECYCLE_INVALID' => t(
      'This campaign has moved on, or its dates do not fit together. Refresh, then check it.',
      'Cette campagne a changé d’étape, ou ses dates sont incohérentes. Actualisez, puis vérifiez-la.',
    ),
    'FAMILY_FEEDBACK_CLASSES_REQUIRED' => t(
      'Choose at least one class of this school year.',
      'Choisissez au moins une classe de cette année scolaire.',
    ),
    'FAMILY_FEEDBACK_TEMPLATE_INVALID' => t(
      'This questionnaire is archived or incomplete. Choose another one.',
      'Ce questionnaire est archivé ou incomplet. Choisissez-en un autre.',
    ),
    'FAMILY_FEEDBACK_NO_TARGETS' => t(
      'No teacher is assigned to the subjects of these classes, so there is nobody to ask about.',
      'Aucun enseignant n’est affecté aux matières de ces classes : il n’y a personne à évaluer.',
    ),
    'FAMILY_FEEDBACK_NO_ELIGIBLE_SLOTS' => t(
      'No enrolled student of these classes has a family that can answer.',
      'Aucun élève inscrit dans ces classes n’a de famille pouvant répondre.',
    ),
    'FAMILY_FEEDBACK_CLOSED' => t(
      'The closing date has already passed. Change it first.',
      'La date de clôture est déjà passée. Modifiez-la d’abord.',
    ),
    'FAMILY_FEEDBACK_PURGED' => t(
      'The individual answers of this campaign have already been deleted.',
      'Les réponses individuelles de cette campagne ont déjà été supprimées.',
    ),
    'FAMILY_FEEDBACK_COMMENTS_DISABLED' => t(
      'This campaign does not collect comments.',
      'Cette campagne ne recueille pas de commentaires.',
    ),
    'INVALID_TIMETABLE_RANGE' => t(
      'The end date comes before the start date.',
      'La date de fin précède la date de début.',
    ),
    'SCHEDULE_CONFLICT' || 'TIMETABLE_CONFLICT' || 'SESSION_CONFLICT' => t(
      'This time overlaps another lesson of the class or the teacher. Choose another time.',
      'Cet horaire chevauche un autre cours de la classe ou de l’enseignant. Choisissez un autre créneau.',
    ),
    'REVISION_CONFLICT' ||
    'STALE_REVISION' ||
    'VERSION_CONFLICT' ||
    'OPTIMISTIC_LOCK' ||
    'CONCURRENT_MODIFICATION' => t(
      'Someone else changed this since you opened it. What you entered is still here. '
          'Close and reopen it to work from the current version.',
      'Quelqu’un a modifié cet élément depuis son ouverture. Votre saisie est toujours là. '
          'Fermez puis rouvrez pour repartir de la version actuelle.',
    ),
    'SUBJECT_PARTICIPATION_REVISION_CONFLICT' => t(
      'The students of this subject changed meanwhile. Refresh, then try again.',
      'Les élèves de cette matière ont changé entre-temps. Actualisez, puis réessayez.',
    ),
    'SUBJECT_OFFERING_FUTURE_ASSESSMENTS' => t(
      'Assessments are planned in this subject. Move or delete them first.',
      'Des évaluations sont prévues dans cette matière. Déplacez-les ou supprimez-les d’abord.',
    ),
    'SUBJECT_OFFERING_PROTECTED_LESSONS' => t(
      'Some coming lessons already have attendance or a logbook, so the subject cannot be removed.',
      'Des séances à venir ont déjà un appel ou un cahier de textes : la matière ne peut pas être retirée.',
    ),
    'SUBJECT_ENROLLMENT_HISTORY_CONFLICT' => t(
      'Some students were not taking this subject at that time.',
      'Certains élèves ne suivaient pas cette matière à ce moment-là.',
    ),
    'TEACHER_UNAVAILABLE' || 'TEACHER_UNAVAILABILITY_CONFLICT' => t(
      'The teacher is unavailable at that time. Choose another time.',
      'L’enseignant est indisponible à cette heure. Choisissez un autre créneau.',
    ),
    'DOCUMENT_TIMETABLE_EMPTY' => t(
      'There is no lesson to print.',
      'Il n’y a aucune séance à imprimer.',
    ),
    'DOCUMENT_SOURCE_MISSING' => t(
      'There is nothing to print yet.',
      'Il n’y a encore rien à imprimer.',
    ),
    'TEACHER_UNAVAILABILITY_OUTSIDE_ACADEMIC_YEAR' => t(
      'These dates are outside the open school year.',
      'Ces dates sont hors de l’année scolaire ouverte.',
    ),
    'GRADE_SCALE_REVISION_CONFLICT' ||
    'GRADING_REVISION_CONFLICT' ||
    'REPORT_CONFIGURATION_REVISION_CONFLICT' ||
    'CORRECTION_VERSION_CONFLICT' ||
    'MARKS_REVISION_CONFLICT' ||
    'REPORT_CARD_VERSION_CONFLICT' ||
    'ATTENDANCE_VERSION_CONFLICT' ||
    'STUDENT_PHOTO_VERSION_CONFLICT' ||
    'MARKS_CORRECTION_VERSION_CONFLICT' => t(
      'Someone else changed this since you opened it. Close and reopen it to work from the current version.',
      'Quelqu’un a modifié cet élément depuis son ouverture. Fermez puis rouvrez pour repartir de la version actuelle.',
    ),
    'DISCIPLINE_IN_USE' ||
    'PLACEMENT_STATUS_IN_USE' ||
    'STAFF_ROLE_IN_USE' ||
    'SUBJECT_CATEGORY_IN_USE' ||
    'GRADE_SCALE_IN_USE' ||
    'FAMILY_FEEDBACK_TEMPLATE_IN_USE' => t(
      'This is still used, so it cannot be changed or deleted this way.',
      'Cet élément est encore utilisé : il ne peut pas être modifié ou supprimé ainsi.',
    ),
    'TEACHER_HAS_DEPENDENCIES' ||
    'STAFF_MEMBER_HAS_DEPENDENCIES' ||
    'GUARDIAN_HAS_DEPENDENCIES' => t(
      'This person’s work is recorded in the school, so the record cannot be deleted. Suspend the access instead.',
      'Le travail de cette personne est enregistré dans l’école : la fiche ne peut pas être supprimée. Suspendez plutôt l’accès.',
    ),
    'GRADE_LEVEL_HAS_SUBJECTS' || 'GRADE_LEVEL_HAS_CLASSES' => t(
      'This level still has classes or subjects. Move or delete them first.',
      'Ce niveau a encore des classes ou des matières. Déplacez-les ou supprimez-les d’abord.',
    ),
    'CLASS_GROUP_HAS_DEPENDENCIES' => t(
      'This class has students or records, so it cannot be deleted.',
      'Cette classe a des élèves ou des enregistrements : elle ne peut pas être supprimée.',
    ),
    'CLASS_SUBJECT_HAS_DEPENDENCIES' ||
    'CLASS_SUBJECT_MATTER_HAS_PROGRESS' ||
    'RESOURCE_HAS_DEPENDENCIES' ||
    'ANNOUNCEMENT_HAS_DEPENDENCIES' ||
    'INCIDENT_HAS_DEPENDENCIES' => t(
      'Other records depend on this, so it cannot be deleted.',
      'D’autres enregistrements en dépendent : cet élément ne peut pas être supprimé.',
    ),
    'ACADEMIC_YEAR_ALREADY_PUBLISHED' => t(
      'Another school year is already open. Archive it first.',
      'Une autre année scolaire est déjà ouverte. Archivez-la d’abord.',
    ),
    'ACADEMIC_YEAR_ARCHIVED' || 'CATALOG_ARCHIVED' => t(
      'This school year is archived and can no longer change.',
      'Cette année scolaire est archivée et ne peut plus changer.',
    ),
    'ACADEMIC_YEAR_HAS_DEPENDENCIES' || 'ACADEMIC_PERIOD_HAS_DEPENDENCIES' => t(
      'Classes, marks or reports already use it, so it cannot be deleted.',
      'Des classes, des notes ou des bulletins l’utilisent déjà : suppression impossible.',
    ),
    'ACADEMIC_PERIOD_OVERLAP' || 'ACADEMIC_CALENDAR_CONFLICT' => t(
      'These dates overlap another term.',
      'Ces dates chevauchent une autre période.',
    ),
    'ACADEMIC_CALENDAR_INVALID' || 'INVALID_ACADEMIC_DATE' => t(
      'These dates do not fit the school year.',
      'Ces dates ne conviennent pas à l’année scolaire.',
    ),
    'BASE_INTERVAL_REQUIRED' || 'GRADE_SCALE_INCOMPLETE' => t(
      'Keep the first range: a scale in use must cover every mark.',
      'Conservez le premier intervalle : un barème utilisé doit couvrir toutes les notes.',
    ),
    'GRADE_SCALE_CONVERSION_REQUIRED' => t(
      'This older scale must be converted before its ranges can change.',
      'Cet ancien barème doit être converti avant de modifier ses intervalles.',
    ),
    'GRADING_CURRENT_YEAR_REQUIRED' => t(
      'The grading scale can only change during the open school year.',
      'Le barème ne peut changer que pendant l’année scolaire ouverte.',
    ),
    'SCHOOL_CURRENCY_LOCKED' => t(
      'Money has already been recorded, so the currency can no longer change.',
      'Des opérations sont déjà enregistrées : la devise ne peut plus changer.',
    ),
    'SCHOOL_CURRENCY_REQUIRED' => t(
      'Choose the school currency in the school profile first.',
      'Choisissez d’abord la devise dans la fiche de l’école.',
    ),
    'SCHOOL_OWNER_DELETE_BLOCKED' ||
    'SCHOOL_OWNER_DEACTIVATION_BLOCKED' ||
    'SCHOOL_OWNER_COMMAND_REQUIRED' => t(
      'This person owns the school. Hand the ownership over first.',
      'Cette personne est propriétaire de l’école. Transférez d’abord la propriété.',
    ),
    'PAYMENT_REFERENCE_DUPLICATE' => t(
      'A payment of this year already has this reference. Look it up before recording another.',
      'Un paiement de l’année porte déjà cette référence. Vérifiez-le avant d’en enregistrer un autre.',
    ),
    'PAYMENT_REVERSAL_INSUFFICIENT_FUNDS' => t(
      'Part of this payment has been used since. Take it back from the bills first.',
      'Une partie de ce paiement a été utilisée depuis. Retirez-la d’abord des factures.',
    ),
    'ALLOCATION_EXCEEDS_CHARGE' || 'NEGATIVE_AVAILABLE_FUNDS' || 'REFUND_EXCEEDS_AVAILABLE' => t(
      'The amounts on this account have changed. Close the form and open it again.',
      'Les montants de ce compte ont changé. Fermez le formulaire puis rouvrez-le.',
    ),
    'COMMAND_REPLAY_CONFLICT' => t(
      'An earlier attempt already went through with other values. Close the form and check what was recorded.',
      'Un premier envoi a déjà abouti avec d’autres valeurs. Fermez le formulaire et vérifiez ce qui a été enregistré.',
    ),
    'ENROLLMENT_HAS_CHARGE' => t(
      'One of these students already has this fee.',
      'L’un de ces élèves a déjà ces frais.',
    ),
    'AUTO_BILLING_GRADE_INVALID' || 'AUTO_BILLING_STATUS_INVALID' => t(
      'A level or placement chosen for automatic billing is no longer available. Choose again.',
      'Un niveau ou un statut choisi pour la facturation automatique n’est plus disponible. Refaites le choix.',
    ),
    'CHARGE_HAS_ACTIVE_ALLOCATIONS' => t(
      'Payments already cover this charge. Take them back first.',
      'Des paiements couvrent déjà ce montant. Retirez-les d’abord.',
    ),
    'ALREADY_WAIVED_CHARGE' ||
    'ALREADY_ADJUSTED_CHARGE' ||
    'ALLOCATION_ALREADY_DEALLOCATED' => t('This was already done.', 'Cela a déjà été fait.'),
    'INVALID_PAYMENT_AMOUNT' ||
    'INVALID_WAIVER_AMOUNT' ||
    'INVALID_ADJUSTMENT_AMOUNT' => t('Check the amount.', 'Vérifiez le montant.'),
    'ENROLLMENT_ACTIVE_EXISTS' || 'STUDENT_ALREADY_ENROLLED' => t(
      'This student already has a class this year.',
      'Cet élève a déjà une classe cette année.',
    ),
    'QUICK_CODE_UNAVAILABLE' => t(
      'Quick sign-in codes are not available for this account.',
      'Les codes de connexion rapide ne sont pas disponibles pour ce compte.',
    ),
    'PROFILE_BOUND_GRANT_LOCKED' => t(
      'This right comes from a profile. Change the profile instead.',
      'Ce droit vient d’un profil. Modifiez plutôt le profil.',
    ),
    'RECIPIENT_UNAVAILABLE' => t(
      'Nobody can receive this message.',
      'Personne ne peut recevoir ce message.',
    ),
    'CORRECTION_PENDING' || 'MARKS_CORRECTION_PENDING' || 'REPORT_CARD_CORRECTIONS_PENDING' => t(
      'A correction is already waiting for a decision.',
      'Une correction attend déjà une décision.',
    ),
    'invalid_code' => t(
      'This code is wrong or has expired. Check it, or ask for a new one.',
      'Ce code est incorrect ou expiré. Vérifiez-le ou demandez-en un nouveau.',
    ),
    'invalid_identifier' || 'invalid_contact' => t(
      'Check the email address or phone number.',
      'Vérifiez l’adresse courriel ou le numéro de téléphone.',
    ),
    'phone_country_unsupported' => t(
      'Codes cannot be sent to this country yet. Use an email address.',
      'L’envoi de codes vers ce pays n’est pas encore possible. Utilisez une adresse courriel.',
    ),
    'rate_limited' || 'cooldown' => t(
      'Too many attempts. Wait a minute, then try again.',
      'Trop de tentatives. Patientez une minute, puis réessayez.',
    ),
    'delivery_unavailable' => t(
      'The code could not be sent. Try again, or use another method.',
      'Le code n’a pas pu être envoyé. Réessayez ou utilisez une autre méthode.',
    ),
    'last_identifier' => t(
      'Keep at least one way to sign in.',
      'Conservez au moins un moyen de connexion.',
    ),
    'TIMETABLE_SCOPE_NOT_FOUND' => t(
      'A chosen class or subject is no longer available.',
      'Une classe ou une matière choisie n’est plus disponible.',
    ),
    'TIMETABLE_TEACHER_ASSIGNMENT_REQUIRED' => t(
      'A subject has no teacher. Assign one, or allow lessons without a teacher.',
      'Une matière n’a pas d’enseignant. Affectez-en un ou autorisez les cours sans enseignant.',
    ),
    'TIMETABLE_WORKLOAD_REQUIRED' => t(
      'A subject has no number of lessons per week.',
      'Une matière n’a pas de nombre de cours par semaine.',
    ),
    'TIMETABLE_WORKLOAD_UNSATISFIED' => t(
      'The lessons do not all fit. Lower a number, or relax a rule.',
      'Tous les cours ne tiennent pas. Réduisez un nombre ou assouplissez une règle.',
    ),
    'TIMETABLE_NO_TEACHING_SLOTS' => t(
      'The weekly grid has no lesson time for these dates.',
      'La grille horaire n’a aucun créneau de cours à ces dates.',
    ),
    'TIMETABLE_RANGE_OUTSIDE_ACADEMIC_YEAR' => t(
      'Choose dates within the school year.',
      'Choisissez des dates comprises dans l’année scolaire.',
    ),
    'TIMETABLE_INPUT_CHANGED' => t(
      'Classes, teachers or lessons changed meanwhile. Review and start again.',
      'Des classes, enseignants ou cours ont changé entre-temps. Vérifiez puis relancez.',
    ),
    final String code when code.startsWith('IMPORT_') => importProblem(code, t),
    _ => null,
  };
  if (known != null) return known;
  final detail = code == null || !RegExp(r'^[A-Za-z0-9_.-]{2,60}$').hasMatch(code)
      ? ''
      : ' ($code)';
  return switch (cause(error)) {
    ApiError(status: 401) => t(
      'Your session has ended. Sign in again.',
      'Votre session est terminée. Reconnectez-vous.',
    ),
    ApiError(status: 403) => t(
      'Your access does not allow this. Ask someone who manages access.',
      'Vos droits ne permettent pas cette action. Adressez-vous à la personne qui gère les accès.',
    ),
    ApiError(status: 404) => t('This record no longer exists.', 'Cet élément n’existe plus.'),
    ApiError(status: 409) => t(
      'This does not fit the current records$detail. Reopen it to see what changed.',
      'Cela ne correspond plus aux données actuelles$detail. Rouvrez la fiche pour voir ce qui a changé.',
    ),
    ApiError(status: 413) => t('This file is too large.', 'Ce fichier est trop volumineux.'),
    ApiError(status: 429) => t(
      'Too many requests. Wait a minute, then try again.',
      'Trop de requêtes. Patientez une minute, puis réessayez.',
    ),
    ApiError(status: >= 400 && < 500) => t(
      'The server refused what was entered$detail. Check the values, then try again.',
      'Le serveur a refusé la saisie$detail. Vérifiez les valeurs, puis réessayez.',
    ),
    AuthError(:final message) when code != 'NETWORK_ERROR' => message,
    FormatException() => t(
      'The server answered something this page cannot read. Try again, or report it.',
      'La réponse du serveur est illisible. Réessayez ou signalez-le.',
    ),
    _ when reading => t(
      'The server cannot be reached. Check your connection, then try again.',
      'Le serveur est injoignable. Vérifiez votre connexion, puis réessayez.',
    ),
    _ => t(
      'No answer came back, so this may or may not be saved. Send it again: it is never applied twice.',
      'Aucune réponse reçue : l’enregistrement est incertain. Renvoyez-le, il ne sera jamais appliqué deux fois.',
    ),
  };
}

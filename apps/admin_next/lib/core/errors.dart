import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_auth/edaya_auth.dart';

String? errorCode(Object error) => switch (error) {
  ApiError(body: {'code': final String code}) => code,
  AuthError(:final code) => code,
  _ => null,
};

/// What happened and what to do about it. Unknown codes stay visible so a
/// report to engineering is useful.
String describeError(Object error, String Function(String en, String fr) t) {
  final code = errorCode(error);
  return switch (code) {
    'ADMIN_REVISION_CONFLICT' => t(
      'Someone else changed this since you opened it. Your entries are kept here. '
          'Copy what you need, then close and reopen the record to work from the current version.',
      'Quelqu’un a modifié cet élément depuis son ouverture. Votre saisie est conservée ici. '
          'Copiez ce qu’il vous faut, puis fermez et rouvrez la fiche pour repartir de la version actuelle.',
    ),
    'PLATFORM_USER_SELF_EDIT' => t(
      'You cannot change your own access. Ask another operator.',
      'Vous ne pouvez pas modifier votre propre accès. Demandez à un autre opérateur.',
    ),
    'PLATFORM_LAST_MANAGER' => t(
      'This is the last operator who can manage operators. Give that permission to someone else first.',
      'C’est le dernier opérateur à pouvoir gérer les opérateurs. Accordez d’abord cette autorisation à une autre personne.',
    ),
    'PLATFORM_USER_NOT_FOUND' || 'PLATFORM_IDENTITY_REQUIRED' => t(
      'No EDAYA account uses this email. The person must sign in to EDAYA once first.',
      'Aucun compte EDAYA n’utilise ce courriel. La personne doit d’abord se connecter une fois à EDAYA.',
    ),
    'PLATFORM_USER_EMAIL_CONFLICT' || 'PLATFORM_USER_SUBJECT_CONFLICT' => t(
      'This person is already an operator. Find them in the list to edit their access.',
      'Cette personne est déjà opérateur. Retrouvez-la dans la liste pour modifier son accès.',
    ),
    'ORGANIZATION_NOT_EMPTY' => t(
      'This organization still has schools. Move them to another organization, then archive it.',
      'Cette organisation a encore des écoles. Rattachez-les à une autre organisation, puis archivez-la.',
    ),
    'ORGANIZATION_UNAVAILABLE' => t(
      'This organization is archived or no longer exists. Choose another one.',
      'Cette organisation est archivée ou n’existe plus. Choisissez-en une autre.',
    ),
    'INVITATION_SENDING_PAUSED' => t(
      'Invitation sending is paused in Settings. Turn it on, then send this again.',
      'L’envoi des invitations est suspendu dans les paramètres. Réactivez-le, puis renvoyez.',
    ),
    'CREATION_INVITATION_CONSUMED' || 'INVITATION_ALREADY_ACCEPTED' => t(
      'The recipient already used this invitation.',
      'Le destinataire a déjà utilisé cette invitation.',
    ),
    'INVITATION_STALE_TRANSITION' || 'INVITATION_REVOKED' || 'INVITATION_UNAVAILABLE' => t(
      'This invitation has changed. Refresh the list to see its current state.',
      'Cette invitation a changé. Actualisez la liste pour voir son état actuel.',
    ),
    'OPERATION_RETRY_UNAVAILABLE' => t(
      'This job changed or can no longer be retried. Refresh the list.',
      'Cette tâche a changé ou ne peut plus être relancée. Actualisez la liste.',
    ),
    'CREATION_INVITATION_EXPIRED' => t(
      'This invitation has expired. Send it again to renew it.',
      'Cette invitation a expiré. Renvoyez-la pour la renouveler.',
    ),
    'SUPPORT_CASE_UNAVAILABLE' => t(
      'This case is closed or no longer available. Refresh the list.',
      'Ce dossier est fermé ou n’est plus disponible. Actualisez la liste.',
    ),
    'SUPPORT_ASSIGNEE_UNAVAILABLE' => t(
      'This operator cannot take support cases. Choose someone else.',
      'Cet opérateur ne peut pas prendre de dossiers. Choisissez une autre personne.',
    ),
    'SPARK_ENFORCEMENT_BLOCKED' || 'SPARK_CREDENTIAL_HANDOFF_BLOCKED' => t(
      'Spark controls are blocked until Spark enforces these policies.',
      'Les contrôles Spark sont bloqués tant que Spark n’applique pas ces règles.',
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
      'Codes cannot be sent to this country yet. Sign in with an email address.',
      'L’envoi de codes vers ce pays n’est pas encore possible. Utilisez une adresse courriel.',
    ),
    'rate_limited' || 'cooldown' => t(
      'Too many attempts. Wait a minute, then try again.',
      'Trop de tentatives. Patientez une minute, puis réessayez.',
    ),
    'locked' || 'account_disabled' => t(
      'This account is locked. Contact another operator.',
      'Ce compte est verrouillé. Contactez un autre opérateur.',
    ),
    'delivery_unavailable' => t(
      'The code could not be sent. Try again, or use another method.',
      'Le code n’a pas pu être envoyé. Réessayez ou utilisez une autre méthode.',
    ),
    'expired' => t('This sign-in expired. Start again.', 'Cette connexion a expiré. Recommencez.'),
    'SCHOOL_NOT_FOUND' => t('This school no longer exists.', 'Cette école n’existe plus.'),
    'NETWORK_ERROR' => t(
      'The server cannot be reached. Check your connection, then try again.',
      'Le serveur est injoignable. Vérifiez votre connexion, puis réessayez.',
    ),
    _ => switch (error) {
      ApiError(status: 401 || 403) => t(
        'This is not allowed now. The record or your access may have changed. Refresh to see its current state.',
        'Cette action n’est pas permise. L’élément ou votre accès a peut-être changé. Actualisez pour voir son état actuel.',
      ),
      ApiError(status: 404) => t(
        'This record no longer exists. Refresh the list.',
        'Cet élément n’existe plus. Actualisez la liste.',
      ),
      ApiError(status: 429) => t(
        'Too many requests. Wait a minute, then try again.',
        'Trop de requêtes. Patientez une minute, puis réessayez.',
      ),
      ApiError(:final status) => t(
        'The server refused this request (${code ?? status}). Try again, or report this code.',
        'Le serveur a refusé la demande (${code ?? status}). Réessayez ou signalez ce code.',
      ),
      AuthError(:final message) => message,
      _ => t(
        'The server cannot be reached. Check your connection, then try again.',
        'Le serveur est injoignable. Vérifiez votre connexion, puis réessayez.',
      ),
    },
  };
}

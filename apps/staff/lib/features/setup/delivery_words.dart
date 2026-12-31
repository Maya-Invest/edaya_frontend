import '../../core/errors.dart';
import 'school_event.dart';

/// Plain words for what happened to a sent notification.
String deliveryWord(String key, String? value, Translate t) {
  if (value == null) return t('Not recorded', 'Non renseigné');
  if (key == 'event') return SchoolEvent.fromKey(value)?.label(t) ?? value;
  if (key == 'channel') return methodName(value, t);
  return switch ('$key.$value') {
    'filter.event' => t("Event", "Événement"),
    'filter.channel' => t("Channel", "Canal"),
    'filter.outcome' => t("Outcome", "Résultat"),
    'filter.recipient' => t("Recipient", "Destinataire"),
    'filter.from' => t("From", "Du"),
    'filter.to' => t("To", "Au"),
    'recipient.staff' => t("Staff", "Personnel"),
    'recipient.guardian' => t("Guardian", "Responsable"),
    'recipient.student' => t("Student", "Élève"),
    'recipient.teacher' => t("Teacher", "Enseignant"),
    'confirmation.read' => t("Read by the recipient", "Lu par le destinataire"),
    'confirmation.confirmed_delivered' => t(
      "Delivery confirmed by provider",
      "Remise confirmée par le fournisseur",
    ),
    'confirmation.accepted_only' => t(
      "Accepted by provider, no delivery receipt",
      "Accepté par le fournisseur, sans accusé de réception",
    ),
    'confirmation.uncertain' => t("Outcome uncertain", "Résultat incertain"),
    'confirmation.failed' => t("Failed", "Échec"),
    'confirmation.skipped' => t("Not sent", "Non envoyé"),
    'confirmation.pending' => t("Waiting to send", "En attente d’envoi"),
    'confirmationShort.read' => t("Read", "Lu"),
    'confirmationShort.confirmed_delivered' => t("Delivered", "Remis"),
    'confirmationShort.accepted_only' => t("Accepted", "Accepté"),
    'confirmationShort.uncertain' => t("Uncertain", "Incertain"),
    'confirmationShort.failed' => t("Failed", "Échec"),
    'confirmationShort.skipped' => t("Not sent", "Non envoyé"),
    'confirmationShort.pending' => t("Waiting", "En attente"),
    'transport.pending' => t("Waiting", "En attente"),
    'transport.sending' => t("Sending", "Envoi en cours"),
    'transport.sent' => t("Accepted by provider", "Accepté par le fournisseur"),
    'transport.delivered' => t("Delivered", "Remis"),
    'transport.read' => t("Read", "Lu"),
    'transport.failed' => t("Failed", "Échec"),
    'transport.rejected' => t("Rejected by provider", "Refusé par le fournisseur"),
    'transport.uncertain' => t("Uncertain", "Incertain"),
    'transport.cancelled' => t("Cancelled", "Annulé"),
    'failure.PROVIDER_RECEIPT_FAILED' => t(
      "The provider accepted the message, then reported that delivery failed",
      "Le fournisseur a accepté le message, puis signalé l’échec de la remise",
    ),
    'failure.NOTIFY_DELIVERY_FAILED' => t(
      "The provider could not deliver the message",
      "Le fournisseur n’a pas pu remettre le message",
    ),
    'failure.NOTIFY_ATTEMPTS_EXHAUSTED' => t(
      "Every retry failed",
      "Toutes les nouvelles tentatives ont échoué",
    ),
    'failure.NOTIFY_VERSION_UNSUPPORTED' => t(
      "The message format is no longer supported",
      "Le format du message n’est plus pris en charge",
    ),
    'failure.DELIVERY_UNCERTAIN' => t(
      "The provider did not confirm whether it accepted the message",
      "Le fournisseur n’a pas confirmé avoir accepté le message",
    ),
    'failure.EMAIL_DELIVERY_UNCERTAIN' => t(
      "The email provider did not confirm whether it accepted the message",
      "Le fournisseur d’e-mail n’a pas confirmé avoir accepté le message",
    ),
    'failure.SMS_DELIVERY_UNCERTAIN' => t(
      "The SMS provider did not confirm whether it accepted the message",
      "Le fournisseur SMS n’a pas confirmé avoir accepté le message",
    ),
    'failure.PUSH_DELIVERY_UNCERTAIN' => t(
      "The push service did not confirm whether it accepted the message",
      "Le service push n’a pas confirmé avoir accepté le message",
    ),
    'failure.EMAIL_ADDRESS_REJECTED' => t(
      "The email address was rejected",
      "L’adresse e-mail a été refusée",
    ),
    'failure.DISABLED_IN_CONFIGURATION' => t(
      "This channel is switched off for this event",
      "Ce canal est désactivé pour cet événement",
    ),
    'failure.method_unavailable' => t(
      "This sending method is not available for the school",
      "Ce mode d’envoi n’est pas disponible pour l’école",
    ),
    'failure.missing_destination' => t(
      "The recipient has no contact for this channel",
      "Le destinataire n’a pas de coordonnée pour ce canal",
    ),
    'failure.skipped' => t("Not sent on this channel", "Non envoyé sur ce canal"),
    'failure.unknown' => t("Unrecognised failure", "Échec non reconnu"),
    _ => value,
  };
}

import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/school_notifications/school_event.dart';
import 'package:intl/intl.dart';

extension DeliveryLabels on StaffLabels {
  String logLabel(String key, [String? value]) {
    if (value == null) return t('Non renseigné', 'Not recorded');
    if (key == 'event') return SchoolEvent.fromKey(value)?.label(this) ?? value;
    if (key == 'channel') return methodName(value, this);
    return switch ('$key.$value') {
      'filter.event' => t("Événement", "Event"),
      'filter.channel' => t("Canal", "Channel"),
      'filter.outcome' => t("Résultat", "Outcome"),
      'filter.recipient' => t("Destinataire", "Recipient"),
      'filter.from' => t("Du", "From"),
      'filter.to' => t("Au", "To"),
      'recipient.staff' => t("Personnel", "Staff"),
      'recipient.guardian' => t("Responsable", "Guardian"),
      'recipient.student' => t("Élève", "Student"),
      'recipient.teacher' => t("Enseignant", "Teacher"),
      'confirmation.read' => t(
        "Lu par le destinataire",
        "Read by the recipient",
      ),
      'confirmation.confirmed_delivered' => t(
        "Remise confirmée par le fournisseur",
        "Delivery confirmed by provider",
      ),
      'confirmation.accepted_only' => t(
        "Accepté par le fournisseur, sans accusé de réception",
        "Accepted by provider, no delivery receipt",
      ),
      'confirmation.uncertain' => t("Résultat incertain", "Outcome uncertain"),
      'confirmation.failed' => t("Échec", "Failed"),
      'confirmation.skipped' => t("Non envoyé", "Not sent"),
      'confirmation.pending' => t("En attente d’envoi", "Waiting to send"),
      'confirmationShort.read' => t("Lu", "Read"),
      'confirmationShort.confirmed_delivered' => t("Remis", "Delivered"),
      'confirmationShort.accepted_only' => t("Accepté", "Accepted"),
      'confirmationShort.uncertain' => t("Incertain", "Uncertain"),
      'confirmationShort.failed' => t("Échec", "Failed"),
      'confirmationShort.skipped' => t("Non envoyé", "Not sent"),
      'confirmationShort.pending' => t("En attente", "Waiting"),
      'transport.pending' => t("En attente", "Waiting"),
      'transport.sending' => t("Envoi en cours", "Sending"),
      'transport.sent' => t(
        "Accepté par le fournisseur",
        "Accepted by provider",
      ),
      'transport.delivered' => t("Remis", "Delivered"),
      'transport.read' => t("Lu", "Read"),
      'transport.failed' => t("Échec", "Failed"),
      'transport.rejected' => t(
        "Refusé par le fournisseur",
        "Rejected by provider",
      ),
      'transport.uncertain' => t("Incertain", "Uncertain"),
      'transport.cancelled' => t("Annulé", "Cancelled"),
      'failure.PROVIDER_RECEIPT_FAILED' => t(
        "Le fournisseur a accepté le message, puis signalé l’échec de la remise",
        "The provider accepted the message, then reported that delivery failed",
      ),
      'failure.NOTIFY_DELIVERY_FAILED' => t(
        "Le fournisseur n’a pas pu remettre le message",
        "The provider could not deliver the message",
      ),
      'failure.NOTIFY_ATTEMPTS_EXHAUSTED' => t(
        "Toutes les nouvelles tentatives ont échoué",
        "Every retry failed",
      ),
      'failure.NOTIFY_VERSION_UNSUPPORTED' => t(
        "Le format du message n’est plus pris en charge",
        "The message format is no longer supported",
      ),
      'failure.DELIVERY_UNCERTAIN' => t(
        "Le fournisseur n’a pas confirmé avoir accepté le message",
        "The provider did not confirm whether it accepted the message",
      ),
      'failure.EMAIL_DELIVERY_UNCERTAIN' => t(
        "Le fournisseur d’e-mail n’a pas confirmé avoir accepté le message",
        "The email provider did not confirm whether it accepted the message",
      ),
      'failure.SMS_DELIVERY_UNCERTAIN' => t(
        "Le fournisseur SMS n’a pas confirmé avoir accepté le message",
        "The SMS provider did not confirm whether it accepted the message",
      ),
      'failure.PUSH_DELIVERY_UNCERTAIN' => t(
        "Le service push n’a pas confirmé avoir accepté le message",
        "The push service did not confirm whether it accepted the message",
      ),
      'failure.EMAIL_ADDRESS_REJECTED' => t(
        "L’adresse e-mail a été refusée",
        "The email address was rejected",
      ),
      'failure.DISABLED_IN_CONFIGURATION' => t(
        "Ce canal est désactivé pour cet événement",
        "This channel is switched off for this event",
      ),
      'failure.method_unavailable' => t(
        "Ce mode d’envoi n’est pas disponible pour l’école",
        "This sending method is not available for the school",
      ),
      'failure.missing_destination' => t(
        "Le destinataire n’a pas de coordonnée pour ce canal",
        "The recipient has no contact for this channel",
      ),
      'failure.skipped' => t(
        "Non envoyé sur ce canal",
        "Not sent on this channel",
      ),
      'failure.unknown' => t("Échec non reconnu", "Unrecognised failure"),
      _ => value,
    };
  }

  String eventLabel(Json row) =>
      SchoolEvent.fromKey(row['eventKey'])?.label(this) ?? row['title'];
  String logTime(String? iso, {bool precise = false}) {
    final time = DateTime.tryParse(iso ?? '')?.toLocal();
    if (time == null) return iso ?? logLabel('time');
    final format = DateFormat.yMMMd(language);
    return (precise ? format.add_Hms() : format.add_Hm()).format(time);
  }
}

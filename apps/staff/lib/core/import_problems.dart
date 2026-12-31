import 'errors.dart';

/// What is wrong with an imported file or one of its rows, and what to do.
String? importProblem(String code, Translate t) => switch (code) {
  // The file as a whole.
  'IMPORT_FILE_SIZE' || 'IMPORT_WORKBOOK_LIMIT' => t(
    'This file is too large. Split it into smaller files.',
    'Ce fichier est trop volumineux. Divisez-le en plusieurs fichiers.',
  ),
  'IMPORT_ROW_LIMIT' || 'IMPORT_BATCH_ROW_LIMIT' => t(
    'Too many rows. One import holds up to 10,000 rows in all its files.',
    'Trop de lignes. Un import accepte jusqu’à 10 000 lignes, tous fichiers compris.',
  ),
  'IMPORT_COLUMN_LIMIT' || 'IMPORT_CELL_LIMIT' => t(
    'This file has too many columns, or a cell holds too much text.',
    'Ce fichier contient trop de colonnes, ou une cellule trop de texte.',
  ),
  'IMPORT_TABLE_EMPTY' => t(
    'This file has no rows. Fill in the template below its headings.',
    'Ce fichier ne contient aucune ligne. Remplissez le modèle sous les titres de colonnes.',
  ),
  'IMPORT_ONE_TABLE_REQUIRED' => t(
    'Keep only one sheet in the workbook.',
    'Ne gardez qu’une seule feuille dans le classeur.',
  ),
  'IMPORT_FORMAT_UNSUPPORTED' || 'IMPORT_XLSX_INVALID' || 'IMPORT_FILE_INVALID' => t(
    'This file cannot be read. Save it as Excel (.xlsx) or CSV.',
    'Ce fichier est illisible. Enregistrez-le au format Excel (.xlsx) ou CSV.',
  ),
  'IMPORT_CSV_QUOTE_INVALID' || 'IMPORT_ROW_WIDTH' => t(
    'The columns of this CSV do not line up. Save it again from your spreadsheet.',
    'Les colonnes de ce CSV sont décalées. Enregistrez-le de nouveau depuis votre tableur.',
  ),
  'IMPORT_DUPLICATE_HEADERS' => t(
    'Two columns have the same heading.',
    'Deux colonnes portent le même titre.',
  ),
  'IMPORT_COLUMN_UNSUPPORTED' => t(
    'A heading is not recognised. Use the headings of the template.',
    'Un titre de colonne n’est pas reconnu. Utilisez ceux du modèle.',
  ),
  'IMPORT_TEMPLATE_OBSOLETE' => t(
    'This file follows an older template. Download the current one.',
    'Ce fichier suit un ancien modèle. Téléchargez le modèle actuel.',
  ),
  'IMPORT_FILE_REFERENCE_INVALID' => t(
    'The file to replace is no longer part of this import.',
    'Le fichier à remplacer ne fait plus partie de cet import.',
  ),
  'IMPORT_ROW_ID_UNKNOWN' || 'IMPORT_ROW_ID_DUPLICATE' => t(
    'The row references of the correction report were changed. Download the report again.',
    'Les références de ligne du rapport de correction ont été modifiées. Téléchargez-le de nouveau.',
  ),
  // The import as a whole.
  'IMPORT_BATCH_RUNNING' => t(
    'This import is running. Wait for it to finish.',
    'Cet import est en cours. Attendez la fin du traitement.',
  ),
  'IMPORT_BATCH_OWNER_REQUIRED' => t(
    'Only the person who started this import can change it.',
    'Seule la personne qui a commencé cet import peut le modifier.',
  ),
  'IMPORT_BATCH_NOT_FOUND' => t('This import no longer exists.', 'Cet import n’existe plus.'),
  'IMPORT_PREVIEW_STALE' => t(
    'The school’s records changed since the check. Check the files again.',
    'Les données de l’école ont changé depuis la vérification. Vérifiez de nouveau les fichiers.',
  ),
  'IMPORT_NO_READY_ROWS' => t('No row is ready to import.', 'Aucune ligne n’est prête à importer.'),
  'IMPORT_YEAR_INVALID' => t(
    'This school year is not available.',
    'Cette année scolaire n’est pas disponible.',
  ),
  'IMPORT_ACCESS_DENIED' || 'IMPORT_HUMAN_STAFF_REQUIRED' => t(
    'Your access does not allow importing this.',
    'Vos droits ne permettent pas cet import.',
  ),
  // One row.
  'IMPORT_VALUE_INVALID' || 'IMPORT_CELL_TYPE_UNSUPPORTED' || 'IMPORT_JSON_INVALID' => t(
    'This value is not in the expected form. Compare it with the template.',
    'Cette valeur n’a pas la forme attendue. Comparez-la au modèle.',
  ),
  'IMPORT_NUMBER_INVALID' => t('A number is expected here.', 'Un nombre est attendu ici.'),
  'IMPORT_BOOLEAN_INVALID' => t('Write yes or no.', 'Écrivez oui ou non.'),
  'IMPORT_DATE_INVALID' || 'IMPORT_DATE_FORMAT' => t(
    'Write the date as 2027-01-31.',
    'Écrivez la date sous la forme 2027-01-31.',
  ),
  'IMPORT_REQUIRED_BLANK' => t('This value is required.', 'Cette valeur est obligatoire.'),
  'IMPORT_ON_EXISTING_INVALID' => t(
    'The on_existing column accepts S, M or O.',
    'La colonne on_existing accepte S, M ou O.',
  ),
  'IMPORT_REFERENCE_UNRESOLVED' || 'IMPORT_OFFERING_NOT_FOUND' => t(
    'No record matches. Check the spelling or the reference.',
    'Aucune fiche ne correspond. Vérifiez l’orthographe ou la référence.',
  ),
  'IMPORT_REFERENCE_SCOPE_REQUIRED' => t(
    'Say which class or level this belongs to.',
    'Précisez la classe ou le niveau concerné.',
  ),
  'IMPORT_MATCH_AMBIGUOUS' ||
  'IMPORT_REFERENCE_AMBIGUOUS' => t('Several records match.', 'Plusieurs fiches correspondent.'),
  'IMPORT_TARGET_DECISION_REQUIRED' => t(
    'This may already exist. Choose the record to update, or create a new one.',
    'Cette fiche existe peut-être déjà. Choisissez celle à modifier ou créez-en une.',
  ),
  'IMPORT_TARGET_RESTRICTED_OR_MISSING' => t(
    'The record is missing, or your access does not cover it.',
    'La fiche est introuvable ou vos droits ne la couvrent pas.',
  ),
  'IMPORT_TARGET_CHANGED' => t(
    'The record changed since the check. Check the files again.',
    'La fiche a changé depuis la vérification. Vérifiez de nouveau les fichiers.',
  ),
  'IMPORT_DUPLICATE_TARGET' => t(
    'Several rows change the same record.',
    'Plusieurs lignes modifient la même fiche.',
  ),
  'IMPORT_BIRTH_DATE_REVIEW' ||
  'IMPORT_BIRTH_DATE_FUTURE' => t('Check the date of birth.', 'Vérifiez la date de naissance.'),
  'IMPORT_CLASS_CAPACITY_CONFLICT' => t(
    'The class has no seat left.',
    'La classe n’a plus de place.',
  ),
  'IMPORT_IDENTIFIER_IMMUTABLE' => t(
    'Keep the original reference.',
    'Conservez la référence d’origine.',
  ),
  'IMPORT_SOURCE_ID_INVALID' => t(
    'This reference is not valid.',
    'Cette référence n’est pas valide.',
  ),
  'IMPORT_IDENTITY_CONFLICT' || 'IMPORT_REFERENCE_CONFLICTING' => t(
    'The references point to different records.',
    'Les références désignent des fiches différentes.',
  ),
  'IMPORT_INACTIVE_REFERENCE' => t('The linked record is inactive.', 'La fiche liée est inactive.'),
  'IMPORT_DEPENDENCY_BLOCKED' => t(
    'Correct the row this one depends on first.',
    'Corrigez d’abord la ligne dont celle-ci dépend.',
  ),
  'IMPORT_AMOUNT_INVALID' => t('Correct the amount.', 'Corrigez le montant.'),
  'IMPORT_PAYMENT_FIELDS_REQUIRED' => t(
    'Complete the payment details.',
    'Complétez les informations du paiement.',
  ),
  'IMPORT_BILLING_REQUIRED' || 'IMPORT_CHARGE_REQUIRED' => t(
    'Bill the fee before importing its payment.',
    'Facturez les frais avant d’importer leur paiement.',
  ),
  'IMPORT_FINANCIAL_ADJUSTMENT_REQUIRED' => t(
    'This bill already exists. Adjust it from Billing.',
    'Cette facture existe déjà. Ajustez-la depuis Facturation.',
  ),
  'IMPORT_FINANCIAL_REVERSAL_REQUIRED' => t(
    'This payment already exists. Reverse it from Payments.',
    'Ce paiement existe déjà. Annulez-le depuis Paiements.',
  ),
  'IMPORT_ENROLLMENT_DATE_REQUIRED' => t(
    'Give the enrolment date, in the file or in the import settings.',
    'Précisez la date d’inscription, dans le fichier ou dans les réglages de l’import.',
  ),
  'IMPORT_ENROLLMENT_CLOSE_WORKFLOW_REQUIRED' => t(
    'End the enrolment from the student’s file.',
    'Clôturez l’inscription depuis le dossier de l’élève.',
  ),
  'IMPORT_COMPLETE_COLLECTION_REVIEW_REQUIRED' => t(
    'This row replaces a whole list. Check every value of the list.',
    'Cette ligne remplace une liste entière. Vérifiez toutes ses valeurs.',
  ),
  'IMPORT_IS_OFFERED_REQUIRED' => t(
    'Say whether the subject is taught in this class.',
    'Indiquez si la matière est enseignée dans cette classe.',
  ),
  'IMPORT_RESOLUTION_INVALID' => t(
    'This choice no longer fits. Check the files again.',
    'Ce choix ne convient plus. Vérifiez de nouveau les fichiers.',
  ),
  'IMPORT_TRANSIENT_FAILURE' => t(
    'A passing failure. Check the failed rows again.',
    'Échec passager. Vérifiez de nouveau les lignes en échec.',
  ),
  _ => null,
};

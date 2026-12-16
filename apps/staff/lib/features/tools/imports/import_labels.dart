import 'package:edaya_staff/common/copy.dart';
import 'import_controller.dart';
import 'import_kind.dart';

extension ImportLabels on StaffLabels {
  String dataKind(ImportKind k) => switch (k) {
    ImportKind.students => t('Élèves', 'Students'),
    ImportKind.guardians => t('Responsables', 'Guardians'),
    ImportKind.staff => t('Personnel', 'Staff'),
    ImportKind.teachers => t('Enseignants', 'Teachers'),
    ImportKind.classes => t('Classes', 'Classes'),
    ImportKind.subjects => t('Matières', 'Subjects'),
    ImportKind.assignments => t(
      'Affectations des enseignants',
      'Teacher assignments',
    ),
    ImportKind.chapters => t('Chapitres', 'Chapters'),
    ImportKind.billing => t('Facturation', 'Billing'),
    ImportKind.payments => t('Paiements', 'Payments'),
    ImportKind.disciplines => t('Disciplines', 'Academic disciplines'),
    ImportKind.placements => t('Statuts de placement', 'Placement statuses'),
    ImportKind.links => t(
      'Liens avec les responsables',
      'Guardian relationships',
    ),
    ImportKind.offerings => t('Matières par classe', 'Class offerings'),
  };
  String importWord(String key) => switch (key) {
    'settings' => t('Paramètres', 'Settings'),
    'files' => t('Fichiers', 'Files'),
    'preview' => t('Aperçu', 'Preview'),
    'execution' => t('Exécution', 'Execution'),
    'history' => t('Historique et rapports', 'History & reports'),
    'draft' => t('Brouillon', 'Draft'),
    'validated' => t('Vérifié', 'Validated'),
    'running' => t('En cours', 'Running'),
    'completed' => t('Terminé', 'Completed'),
    'cancelled' => t('Annulé', 'Cancelled'),
    'pending' => t('À traiter', 'Pending'),
    'created' => t('Créés', 'Created'),
    'updated' => t('Modifiés', 'Updated'),
    'unchanged' => t('Inchangés', 'Unchanged'),
    'skipped' => t('Ignorés', 'Skipped'),
    'blocked' => t('Bloqués', 'Blocked'),
    'dependency_blocked' => t('Dépendance bloquée', 'Dependency blocked'),
    'failed' => t('En échec', 'Failed'),
    'warnings' => t('Avertissements', 'Warnings'),
    'billingEnrollmentsCreated' => t('Frais inscrits', 'Charges added'),
    'guardianLinksCreated' => t('Liens créés', 'Guardian links created'),
    'paymentsPosted' => t('Paiements comptabilisés', 'Payments posted'),
    'studentsEnrolled' => t('Élèves inscrits', 'Students enrolled'),
    'studentsRegistered' => t('Fiches élèves créées', 'Students registered'),
    'studentsTransferred' => t('Élèves transférés', 'Students transferred'),
    'annualProfilesSaved' => t(
      'Profils annuels enregistrés',
      'Annual profiles saved',
    ),
    'firstName' => t('Prénom', 'First name'),
    'lastName' => t('Nom de famille', 'Last name'),
    'name' => t('Nom', 'Name'),
    'shortName' => t('Nom court', 'Short name'),
    'identifier' => t('Identifiant', 'Identifier'),
    'id' => t('Identifiant de fiche', 'Record ID'),
    'schoolId' => t('École', 'School'),
    'academicYearId' => t('Année scolaire', 'School year'),
    'gradeLevelId' => t('Niveau', 'Grade level'),
    'subjectId' => t('Matière', 'Subject'),
    'classGroupId' => t('Classe', 'Class'),
    'sequenceOrder' => t('Ordre', 'Order'),
    'weight' => t('Coefficient', 'Weight'),
    'amount' => t('Montant', 'Amount'),
    'dateOfBirth' || 'birthDate' => t('Date de naissance', 'Birth date'),
    'studentId' => t('Élève', 'Student'),
    'teacherId' => t('Enseignant', 'Teacher'),
    'guardianId' => t('Responsable', 'Guardian'),
    'isActive' => t('Actif', 'Active'),
    'S' => t('S · Ignorer', 'S · Skip'),
    'M' => t('M · Fusionner', 'M · Merge'),
    'O' => t('O · Remplacer', 'O · Overwrite'),
    _ => key,
  };
  String problemLabel(String code) => switch (code) {
    'IMPORT_VALUE_INVALID' => t(
      'Vérifiez le format de la valeur dans le modèle.',
      'Check the value against the template format.',
    ),
    'IMPORT_REFERENCE_UNRESOLVED' || 'IMPORT_OFFERING_NOT_FOUND' => t(
      'Aucune fiche correspondante. Vérifiez la référence.',
      'No matching record. Check the reference.',
    ),
    'IMPORT_MATCH_AMBIGUOUS' || 'IMPORT_REFERENCE_AMBIGUOUS' => t(
      'Plusieurs fiches correspondent.',
      'More than one record matches.',
    ),
    'IMPORT_TARGET_DECISION_REQUIRED' => t(
      'Choisissez une fiche à modifier ou créez-en une.',
      'Choose a record to update or create a new one.',
    ),
    'IMPORT_TARGET_RESTRICTED_OR_MISSING' => t(
      'Fiche introuvable ou accès refusé.',
      'Record unavailable or access denied.',
    ),
    'IMPORT_DUPLICATE_TARGET' => t(
      'Plusieurs lignes visent la même fiche.',
      'Multiple rows change the same record.',
    ),
    'IMPORT_BIRTH_DATE_REVIEW' => t(
      'Vérifiez la date de naissance.',
      'Review the birth date.',
    ),
    'IMPORT_CLASS_CAPACITY_CONFLICT' => t(
      'Vérifiez la capacité de la classe.',
      'Check the class capacity.',
    ),
    'IMPORT_IDENTIFIER_IMMUTABLE' => t(
      'Conservez l’identifiant d’origine.',
      'Keep the original identifier.',
    ),
    'IMPORT_IDENTITY_CONFLICT' || 'IMPORT_REFERENCE_CONFLICTING' => t(
      'Les références désignent des fiches différentes.',
      'References point to different records.',
    ),
    'IMPORT_INACTIVE_REFERENCE' => t(
      'La fiche liée est inactive.',
      'The linked record is inactive.',
    ),
    'IMPORT_DEPENDENCY_BLOCKED' => t(
      'Corrigez d’abord la ligne associée.',
      'Correct the related row first.',
    ),
    'IMPORT_COLUMN_UNSUPPORTED' => t(
      'Colonne non reconnue.',
      'Unrecognized column.',
    ),
    'IMPORT_TEMPLATE_OBSOLETE' => t(
      'Téléchargez le modèle actuel.',
      'Download the latest template.',
    ),
    'IMPORT_AMOUNT_INVALID' => t('Corrigez le montant.', 'Correct the amount.'),
    'IMPORT_PAYMENT_FIELDS_REQUIRED' => t(
      'Renseignez les détails du paiement.',
      'Complete the payment fields.',
    ),
    'IMPORT_BILLING_REQUIRED' => t(
      'Ajoutez les frais avant le paiement.',
      'Add billing before payment.',
    ),
    'IMPORT_FINANCIAL_ADJUSTMENT_REQUIRED' => t(
      'Ajustez les frais dans Facturation.',
      'Adjust the charge in Billing.',
    ),
    'IMPORT_FINANCIAL_REVERSAL_REQUIRED' => t(
      'Annulez le paiement dans Paiements.',
      'Reverse the payment in Payments.',
    ),
    'IMPORT_ENROLLMENT_DATE_REQUIRED' => t(
      'Précisez la date d’inscription.',
      'Specify the enrollment date.',
    ),
    'IMPORT_ENROLLMENT_CLOSE_WORKFLOW_REQUIRED' => t(
      'Clôturez l’inscription depuis la fiche élève.',
      'Close the enrollment from the student record.',
    ),
    'IMPORT_IS_OFFERED_REQUIRED' => t(
      'Indiquez si cette matière est proposée.',
      'Specify whether this subject is offered.',
    ),
    'IMPORT_TRANSIENT_FAILURE' => t(
      'Échec temporaire. Réessayez.',
      'Temporary failure. Try again.',
    ),
    _ => t(
      'Vérifiez les valeurs de la ligne et le rapport de correction.',
      'Check the row values and the correction report.',
    ),
  };
  String issue(ImportProblem p) => switch (p) {
    ImportProblem.read => t(
      'Chargement impossible. Actualisez pour réessayer.',
      'Unable to load. Refresh to retry.',
    ),
    ImportProblem.denied => t(
      'Accès refusé à cet import.',
      'You do not have access to this import.',
    ),
    ImportProblem.unavailable => t(
      'Session introuvable.',
      'Import session not found.',
    ),
    ImportProblem.invalid => t(
      'Vérifiez les paramètres et le format du fichier.',
      'Check the settings and the file format.',
    ),
    ImportProblem.conflict => t(
      'La session a changé. Actualisez puis vérifiez le nouvel aperçu.',
      'The session changed. Refresh and validate the new preview.',
    ),
    ImportProblem.upload => t(
      'Choisissez un fichier CSV ou XLSX non vide de 5 Mo maximum.',
      'Choose a non-empty CSV or XLSX file up to 5 MB.',
    ),
    ImportProblem.uncertain => t(
      'Résultat inconnu. Vérifiez l’historique avant de recommencer.',
      'Result unknown. Check history before trying again.',
    ),
    ImportProblem.refresh => t(
      'Enregistrement réussi. Actualisez pour afficher les résultats.',
      'Saved. Refresh to see the results.',
    ),
    ImportProblem.transfer => t(
      'Téléchargement impossible. Réessayez.',
      'Download failed. Try again.',
    ),
  };
  String modeHelp(String key) => switch (key) {
    'S' => t(
      'Conserve les fiches existantes.',
      'Keep existing records unchanged.',
    ),
    'M' => t(
      'Modifie uniquement les champs renseignés dans le fichier.',
      'Update only fields with a value in the file.',
    ),
    _ => t(
      'Remplace les valeurs existantes, y compris par des champs vides.',
      'Replace existing values, including with blank fields.',
    ),
  };
}

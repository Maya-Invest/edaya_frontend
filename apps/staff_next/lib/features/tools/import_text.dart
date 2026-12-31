import 'package:edaya_workbench/edaya_workbench.dart';

import '../../core/errors.dart';
import 'import_kind.dart';

String kindName(ImportKind kind, Translate t) => switch (kind) {
  ImportKind.students => t('Students', 'Élèves'),
  ImportKind.guardians => t('Guardians', 'Responsables'),
  ImportKind.staff => t('Staff', 'Personnel'),
  ImportKind.teachers => t('Teachers', 'Enseignants'),
  ImportKind.classes => t('Classes', 'Classes'),
  ImportKind.subjects => t('Subjects', 'Matières'),
  ImportKind.assignments => t('Teaching assignments', 'Affectations des enseignants'),
  ImportKind.chapters => t('Chapters', 'Chapitres'),
  ImportKind.billing => t('Bills', 'Facturation'),
  ImportKind.payments => t('Payments', 'Paiements'),
  ImportKind.disciplines => t('Academic disciplines', 'Disciplines'),
  ImportKind.placements => t('Placement statuses', 'Statuts d’affectation'),
  ImportKind.links => t('Students and their guardians', 'Liens élèves–responsables'),
  ImportKind.offerings => t('Subjects of each class', 'Matières de chaque classe'),
};

String importState(String state, Translate t) => switch (state) {
  'draft' => t('Being prepared', 'En préparation'),
  'validated' => t('Checked', 'Vérifié'),
  'running' => t('Running', 'En cours'),
  'completed' => t('Finished', 'Terminé'),
  'cancelled' => t('Stopped', 'Arrêté'),
  _ => state,
};

Tone importTone(String state) => switch (state) {
  'validated' || 'running' => Tone.info,
  'completed' => Tone.ok,
  _ => Tone.neutral,
};

/// What happened, or will happen, to a row.
String outcomeName(String outcome, Translate t) => switch (outcome) {
  'pending' => t('Ready', 'Prêtes'),
  'created' => t('Created', 'Créées'),
  'updated' => t('Changed', 'Modifiées'),
  'unchanged' => t('Already the same', 'Déjà identiques'),
  'skipped' => t('Left as they were', 'Laissées telles quelles'),
  'blocked' => t('To correct', 'À corriger'),
  'dependency_blocked' => t('Waiting for another row', 'En attente d’une autre ligne'),
  'failed' => t('Failed', 'En échec'),
  'cancelled' => t('Stopped', 'Arrêtées'),
  'warnings' => t('To look at', 'À vérifier'),
  _ => outcome,
};

Tone outcomeTone(String outcome) => switch (outcome) {
  'created' || 'updated' => Tone.ok,
  'blocked' || 'failed' => Tone.danger,
  'dependency_blocked' || 'warnings' => Tone.warn,
  'pending' => Tone.info,
  _ => Tone.neutral,
};

/// What an import did besides its own rows.
String? sideEffect(String key, int n, Translate t) {
  final words = switch (key) {
    'billingEnrollmentsCreated' =>
      n == 1 ? t('bill added', 'facture ajoutée') : t('bills added', 'factures ajoutées'),
    'guardianLinksCreated' =>
      n == 1
          ? t('guardian link', 'lien avec un responsable')
          : t('guardian links', 'liens avec un responsable'),
    'paymentsPosted' =>
      n == 1
          ? t('payment recorded', 'paiement enregistré')
          : t('payments recorded', 'paiements enregistrés'),
    'studentsEnrolled' =>
      n == 1 ? t('student enrolled', 'élève inscrit') : t('students enrolled', 'élèves inscrits'),
    'studentsRegistered' =>
      n == 1
          ? t('student file created', 'dossier d’élève créé')
          : t('student files created', 'dossiers d’élèves créés'),
    'studentsTransferred' =>
      n == 1
          ? t('student moved class', 'élève changé de classe')
          : t('students moved class', 'élèves changés de classe'),
    'annualProfilesSaved' =>
      n == 1
          ? t('yearly profile saved', 'profil annuel enregistré')
          : t('yearly profiles saved', 'profils annuels enregistrés'),
    _ => null,
  };
  return words == null ? null : '$n $words';
}

String modeName(String mode, Translate t) => switch (mode) {
  'S' => t('Leave them as they are', 'Les laisser telles quelles'),
  'M' => t('Fill in what the file gives', 'Compléter avec ce que le fichier contient'),
  _ => t('Replace them entirely', 'Les remplacer entièrement'),
};

String modeHelp(String mode, Translate t) => switch (mode) {
  'S' => t('Only new records are added.', 'Seules les nouvelles fiches sont ajoutées.'),
  'M' => t('Empty cells change nothing.', 'Les cellules vides ne changent rien.'),
  _ => t(
    'Careful: an empty cell erases the value the school has today.',
    'Attention : une cellule vide efface la valeur actuelle de l’école.',
  ),
};

String fieldName(String key, Translate t) => switch (key) {
  'firstName' => t('First name', 'Prénom'),
  'lastName' => t('Last name', 'Nom de famille'),
  'name' => t('Name', 'Nom'),
  'shortName' => t('Short name', 'Nom court'),
  'identifier' => t('Reference', 'Matricule'),
  'id' => t('Record reference', 'Référence de la fiche'),
  'schoolId' => t('School', 'École'),
  'academicYearId' => t('School year', 'Année scolaire'),
  'gradeLevelId' => t('Level', 'Niveau'),
  'subjectId' => t('Subject', 'Matière'),
  'classGroupId' => t('Class', 'Classe'),
  'sequenceOrder' => t('Order', 'Ordre'),
  'weight' => t('Weight', 'Coefficient'),
  'amount' => t('Amount', 'Montant'),
  'dateOfBirth' || 'birthDate' => t('Date of birth', 'Date de naissance'),
  'studentId' => t('Student', 'Élève'),
  'teacherId' => t('Teacher', 'Enseignant'),
  'guardianId' => t('Guardian', 'Responsable'),
  'isActive' => t('Active', 'Actif'),
  _ => key,
};

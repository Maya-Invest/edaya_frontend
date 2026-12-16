const _actions = {
  "SCHOOL_STRUCTURE_READ": (
    "Consulter la structure de l’école",
    "View school setup",
  ),
  "SCHOOL_CONFIGURE": (
    "Gérer la configuration de l’école",
    "Manage school setup",
  ),
  "SCHOOL_LIFECYCLE_MANAGE": (
    "Publier les années et périodes scolaires",
    "Release academic years and periods",
  ),
  "STAFF_READ": ("Consulter le personnel", "View workforce"),
  "STAFF_MANAGE": ("Gérer le personnel", "Manage staff"),
  "ACCESS_CONTROL_READ": ("Vérifier les accès", "Audit access"),
  "ACCESS_CONTROL_MANAGE": ("Gérer les accès", "Manage access"),
  "SERVICE_ACCOUNT_READ": (
    "Consulter les comptes de service",
    "View service accounts",
  ),
  "SERVICE_ACCOUNT_MANAGE": (
    "Gérer les comptes de service",
    "Manage service accounts",
  ),
  "ACADEMIC_PROGRAM_READ": (
    "Consulter les affectations pédagogiques",
    "View curriculum allocations",
  ),
  "ACADEMIC_PROGRAM_MANAGE": (
    "Gérer les affectations pédagogiques",
    "Manage curriculum allocations",
  ),
  "ACADEMIC_CATALOG_MANAGE": (
    "Gérer le référentiel pédagogique",
    "Manage academic dictionary",
  ),
  "ACADEMIC_CATALOG_READ": (
    "Consulter le référentiel pédagogique",
    "View academic dictionary",
  ),
  "STUDENT_READ": ("Consulter les dossiers élèves", "View student dossiers"),
  "STUDENT_CREATE": ("Inscrire de nouveaux élèves", "Register new students"),
  "STUDENT_MANAGE": (
    "Gérer les dossiers élèves existants",
    "Manage existing student dossiers",
  ),
  "STUDENT_HEALTH_READ": (
    "Informations d'urgence (lecture)",
    "View emergency info",
  ),
  "STUDENT_HEALTH_UPDATE": (
    "Informations d'urgence (modification)",
    "Manage emergency info",
  ),
  "STUDENT_NOTE_MANAGE": (
    "Gérer ses notes de suivi",
    "Manage own pastoral notes",
  ),
  "STUDENT_NOTE_READ": ("Consulter les notes de suivi", "View pastoral notes"),
  "PARENT_READ": (
    "Consulter les responsables légaux",
    "View guardian contacts",
  ),
  "PARENT_MANAGE": ("Gérer les responsables légaux", "Manage guardian records"),
  "ENROLLMENT_READ": (
    "Consulter les inscriptions",
    "View class enrollment history",
  ),
  "ENROLLMENT_MANAGE": (
    "Gérer les inscriptions en classe",
    "Manage class enrollment",
  ),
  "DISCIPLINE_READ": (
    "Consulter les dossiers disciplinaires",
    "View discipline records",
  ),
  "DISCIPLINE_CREATE": ("Signaler un incident", "Report discipline incidents"),
  "DISCIPLINE_MANAGE": (
    "Corriger les dossiers disciplinaires",
    "Maintain discipline records",
  ),
  "DISCIPLINE_VALIDATE": (
    "Valider les incidents",
    "Review and resolve discipline",
  ),
  "ATTENDANCE_READ": ("Consulter les présences", "View attendance"),
  "ATTENDANCE_RECORD": ("Faire l’appel", "Record lesson or daily attendance"),
  "ATTENDANCE_MANAGE": (
    "Corriger les registres de présence",
    "Maintain attendance registers",
  ),
  "ATTENDANCE_VALIDATE": ("Valider les présences", "Review attendance"),
  "ASSESSMENT_READ": ("Consulter les évaluations", "View assessments"),
  "ASSESSMENT_MANAGE": ("Gérer les évaluations", "Manage assessments"),
  "GRADE_SCALE_CONFIGURE": (
    "Gérer les barèmes de notation",
    "Manage grading scales",
  ),
  "GRADE_READ": ("Consulter les notes", "View marks"),
  "GRADE_MANAGE": ("Saisir et soumettre les notes", "Enter and submit marks"),
  "GRADE_VALIDATE": (
    "Examiner les corrections de notes",
    "Review mark corrections",
  ),
  "REPORT_CARD_READ": ("Consulter les bulletins", "View report cards"),
  "REPORT_CARD_CONFIGURE": (
    "Configurer les bulletins",
    "Configure report modules",
  ),
  "REPORT_CARD_GENERATE": ("Générer les bulletins", "Prepare report results"),
  "REPORT_CARD_PUBLISH": ("Publier les bulletins", "Publish report cards"),
  "REPORT_CARD_EXPORT": (
    "Exporter les bulletins",
    "Issue official report cards",
  ),
  "REPORT_CARD_COMMENT": ("Rédiger les appréciations", "Write report comments"),
  "REPORT_CARD_REVIEW_COMMENTS": (
    "Examiner les corrections d’appréciations",
    "Review comment corrections",
  ),
  "CLASS_LOGBOOK_READ": (
    "Consulter les cahiers de textes",
    "View lesson logs and progress",
  ),
  "CLASS_LOGBOOK_MANAGE": (
    "Gérer les cahiers de textes",
    "Maintain lesson logs",
  ),
  "CLASS_LOGBOOK_VALIDATE": (
    "Valider les cahiers de textes",
    "Review lesson logs",
  ),
  "TIMETABLE_READ": (
    "Consulter les emplois du temps",
    "View timetables and calendars",
  ),
  "TIMETABLE_MANAGE": (
    "Gérer les emplois du temps des classes",
    "Manage class timetables",
  ),
  "FINANCIAL_CONFIG_READ": (
    "Consulter les paramètres financiers",
    "View service and pricing catalog",
  ),
  "FINANCIAL_CATALOG_MANAGE": (
    "Gérer les services et tarifs",
    "Manage service and pricing catalog",
  ),
  "PAYMENT_READ": ("Consulter les paiements", "View student accounts"),
  "PAYMENT_RECORD": (
    "Enregistrer les paiements",
    "Record payments and charges",
  ),
  "PAYMENT_ALLOCATE": ("Imputer les paiements", "Allocate account credit"),
  "PAYMENT_CANCEL": ("Annuler les paiements", "Cancel financial entries"),
  "PAYMENT_REVERSE": ("Contrepasser les paiements", "Reverse payments"),
  "FINANCIAL_REPORT_READ": (
    "Consulter les rapports financiers",
    "View school financial reports",
  ),
  "DOCUMENT_VOID": ("Annuler les documents", "Void official documents"),
  "FAMILY_FEEDBACK_CAMPAIGN_READ": (
    "Consulter les enquêtes auprès des familles",
    "View feedback campaigns",
  ),
  "FAMILY_FEEDBACK_CAMPAIGN_MANAGE": (
    "Gérer les enquêtes auprès des familles",
    "Manage feedback campaigns",
  ),
  "FAMILY_FEEDBACK_MODERATE": (
    "Modérer les retours des familles",
    "Moderate feedback",
  ),
  "FAMILY_FEEDBACK_PUBLISH": (
    "Publier les retours des familles",
    "Publish feedback results",
  ),
  "SCHOOL_MESSAGES_READ": (
    "Consulter les demandes à l’école",
    "View school enquiries",
  ),
  "SCHOOL_MESSAGES_REPLY": (
    "Répondre aux demandes à l’école",
    "Reply to school enquiries",
  ),
  "TEACHER_MESSAGES_REVIEW": (
    "Consulter les échanges des enseignants",
    "Review teacher conversations",
  ),
  "COMMUNICATION_READ": (
    "Consulter les communications",
    "View announcement administration",
  ),
  "COMMUNICATION_DRAFT_MANAGE": (
    "Gérer les brouillons d’annonces",
    "Manage announcement drafts",
  ),
  "COMMUNICATION_SEND": (
    "Envoyer des communications",
    "Send to selected classes",
  ),
  "COMMUNICATION_SEND_BROADCAST": (
    "Envoyer des communications générales",
    "Send school broadcasts",
  ),
  "NOTIFICATION_LOG_READ": (
    "Consulter le journal des notifications",
    "View the notification log",
  ),
  "RESOURCE_READ": ("Consulter les ressources", "View resource inventory"),
  "RESOURCE_CONFIGURE": (
    "Configurer les ressources",
    "Manage resource inventory",
  ),
  "ATTACHMENT_READ": (
    "Consulter les pièces jointes",
    "Inspect authorized attachments",
  ),
  "ATTACHMENT_CONFIGURE": (
    "Configurer les pièces jointes",
    "Manage authorized attachments",
  ),
  "RESOURCE_ASSIGNMENT_MANAGE": (
    "Gérer les réservations de ressources",
    "Manage resource bookings",
  ),
  "RESOURCE_ASSIGNMENT_READ": (
    "Consulter les réservations de ressources",
    "View resource bookings",
  ),
  "CLASS_READ": ("Consulter les listes de classe", "View class rosters"),
  "GUARDIAN_SELF_READ": (
    "Consulter son profil de responsable",
    "View own guardian identity",
  ),
  "OVERDUE_BALANCE_READ": (
    "Consulter les soldes en retard",
    "View overdue balances",
  ),
  "PERSONAL_COMMUNICATIONS_READ": (
    "Lire ses communications",
    "Read own communications",
  ),
  "WORKSPACE_ACCESS": ("Ouvrir son espace", "Open own workspace"),
  "PLATFORM_REGISTER_SCHOOL": ("Enregistrer les écoles", "Register schools"),
  "PLATFORM_USER_READ": (
    "Consulter les opérateurs de plateforme",
    "View platform operators",
  ),
  "PLATFORM_USER_MANAGE": (
    "Gérer les opérateurs de plateforme",
    "Manage platform operators",
  ),
  "S2S_CLIENT_READ": (
    "Consulter les clients d’intégration",
    "View platform integration clients",
  ),
  "S2S_CLIENT_MANAGE": (
    "Gérer les clients d’intégration",
    "Manage platform integration clients",
  ),
};
const _groups = {
  "ACCESS": ("Gestion des accès", "Access control"),
  "ATTACHMENT": ("Pièces jointes", "Attachments"),
  "ATTENDANCE": ("Présences", "Attendance"),
  "CLASS": ("Classes", "Classes"),
  "COMMUNICATION": ("Communications", "Communications"),
  "DISCIPLINE": ("Discipline", "Discipline"),
  "DOCUMENT": ("Documents", "Documents"),
  "ENROLLMENT": ("Inscriptions", "Enrollment"),
  "FAMILY": ("Retours des familles", "Family feedback"),
  "FINANCIAL": ("Configuration financière", "Financial configuration"),
  "GUARDIAN": ("Portail parents", "Guardian portal"),
  "OVERDUE": ("Impayés", "Overdue payments"),
  "PARENT": ("Parents et responsables", "Guardians"),
  "PAYMENT": ("Paiements", "Payments"),
  "PERSONAL": ("Paramètres personnels", "Personal settings"),
  "PLATFORM": ("Administration de la plateforme", "Platform administration"),
  "REPORT": ("Bulletins", "Report cards"),
  "RESOURCE": ("Ressources", "Resources"),
  "SCHOOL": ("Administration scolaire", "School administration"),
  "SERVICE": ("Comptes de service", "Service accounts"),
  "STAFF": ("Personnel", "Staff"),
  "STUDENT": ("Élèves", "Students"),
  "TEACHER": ("Enseignants", "Teachers"),
  "TIMETABLE": ("Emplois du temps", "Timetables"),
  "WORKSPACE": ("Espace de travail", "Workspace"),
  "ASSESSMENT": ("Évaluations et notes", "Assessments and marks"),
  "ACADEMIC": ("Configuration pédagogique", "Academic configuration"),
};
const _scopeLabels = {
  'class_group': ('Classe', 'Class group'),
  'subject': ('Matière', 'Subject'),
  'student': ('Élève', 'Student'),
  'grade_level': ('Niveau', 'Grade level'),
  'school': ('Établissement', 'School'),
};

class PermissionLabels {
  const PermissionLabels(this.language);
  final String language;
  String _label((String, String)? value, String fallback) => value == null
      ? fallback
      : language == 'fr'
      ? value.$1
      : value.$2;
  String action(String code) => _label(_actions[code], code);
  String group(String code) => _label(_groups[code], code);
  String scope(String key) => _label(_scopeLabels[key], key);
}

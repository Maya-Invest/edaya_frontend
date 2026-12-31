part of 'mock_store.dart';

final _defaultSchools = [
  const MockSchool(
    id: 'school-college',
    name: 'Collège Lumière d\'Abidjan',
    years: ['2025 — 2026', '2024 — 2025', '2023 — 2024', '2022 — 2023'],
  ),
  const MockSchool(
    id: 'school-lycee',
    name: 'Lycée Moderne de Cocody',
    years: ['2025 — 2026', '2024 — 2025', '2023 — 2024'],
  ),
];

final _defaultStudents = [
  const MockStudent(
    id: 'amina',
    schoolId: 'school-college',
    firstName: 'Amina',
    lastName: 'Koné',
  ),
  const MockStudent(
    id: 'youssef',
    schoolId: 'school-lycee',
    firstName: 'Youssef',
    lastName: 'Koné',
  ),
];

final _sessionSeedDate = DateTime(2000, 1, 1);

final _defaultSessions = [
  MockSession(
    id: 's1',
    subject: 'Mathématiques',
    teacher: 'M. Diallo',
    category: HomeDayCategory.lesson,
    date: _sessionSeedDate,
    startHour: 8,
    endHour: 9,
    room: 'Salle 12',
    dayIndex: 0,
    logbookEntryId: 'lb-s1',
    attendance: 'Présent',
  ),
  MockSession(
    id: 's2',
    subject: 'Anglais',
    teacher: 'Mme Lawson',
    category: HomeDayCategory.lesson,
    date: _sessionSeedDate,
    startHour: 10,
    endHour: 11,
    room: 'Salle 8',
    dayIndex: 0,
    logbookEntryId: 'lb-s2',
    attendance: 'Présent',
  ),
  MockSession(
    id: 's4',
    subject: 'Contrôle de français',
    teacher: 'Mme Traoré',
    category: HomeDayCategory.assessment,
    date: _sessionSeedDate,
    startHour: 11,
    endHour: 12,
    room: 'Salle 4',
    dayIndex: 0,
    assessmentDetailId: 'as-s4',
    attendance: 'Présent',
  ),
  MockSession(
    id: 's6',
    subject: 'Dictée n°3',
    teacher: 'Mme Traoré',
    category: HomeDayCategory.assessment,
    date: _sessionSeedDate,
    startHour: 9,
    endHour: 10,
    room: 'Salle 4',
    dayIndex: 2,
    assessmentDetailId: 'as-s6',
    attendance: 'Présent',
  ),
];

List<MockSession> _buildDefaultSessions() {
  final today = DateTime.now();
  final normalized = DateTime(today.year, today.month, today.day);
  return [
    for (final session in _defaultSessions)
      () {
        final dayOffset = session.dayIndex - _defaultSessions.first.dayIndex;
        final date = normalized.add(Duration(days: dayOffset));
        return MockSession(
          id: session.id,
          subject: session.subject,
          teacher: session.teacher,
          category: session.category,
          date: date,
          startHour: session.startHour,
          endHour: session.endHour,
          dayIndex: date.weekday - DateTime.monday,
          logbookEntryId: session.logbookEntryId,
          assessmentDetailId: session.assessmentDetailId,
          attendance: session.attendance,
          room: session.room,
        );
      }(),
  ];
}

List<MockLogbookEntry> _buildDefaultLogbook() {
  final today = DateTime.now();
  final normalized = DateTime(today.year, today.month, today.day);
  return [
    MockLogbookEntry(
      id: 'lb-s1',
      subject: 'Mathématiques',
      date: normalized,
      chapter: 'Équations du premier degré',
      content:
          'Rappel de la méthode de résolution et application sur des problèmes concrets en classe.',
      homework: 'Exercices 3 à 7, page 42',

      objectives: const [
        'Résoudre une équation du premier degré',
        'Modéliser un problème avec une inconnue',
      ],
    ),
    MockLogbookEntry(
      id: 'lb-s2',
      subject: 'Anglais',
      date: normalized,
      chapter: 'School life vocabulary',
      content:
          'Révision du lexique de la vie scolaire et mise en situation à l\'oral.',
      homework: 'Apprendre le vocabulaire de la leçon 4',
    ),
    MockLogbookEntry(
      id: 'l1',
      subject: 'Anglais',
      date: normalized.subtract(const Duration(days: 6)),
      chapter: 'Compréhension écrite',
      content: 'Révision vocabulaire unit 2 — contrôle prévu vendredi.',
    ),
    MockLogbookEntry(
      id: 'l2',
      subject: 'Anglais',
      date: normalized.subtract(const Duration(days: 9)),
      chapter: 'Civilisation britannique',
      content: 'Compréhension écrite — texte sur Londres.',
    ),
    MockLogbookEntry(
      id: 'l3',
      subject: 'Français',
      date: normalized.subtract(const Duration(days: 3)),
      chapter: 'Le récit autobiographique',
      content: 'Analyse d\'un extrait et repérage des temps du récit.',
    ),
    MockLogbookEntry(
      id: 'l4',
      subject: 'Mathématiques',
      date: normalized.subtract(const Duration(days: 1)),
      chapter: 'Équations du premier degré',
      content: 'Mise en équation de problèmes simples.',
    ),
  ];
}

List<MockAssessmentDetail> _buildDefaultAssessmentDetails() {
  return const [
    MockAssessmentDetail(
      id: 'as-s4',
      title: 'Contrôle de français — Rédaction',
      description:
          'Évaluation écrite portant sur l\'expression écrite et la structuration d\'un paragraphe argumenté.',
      instructions:
          'Rédiger un texte de 20 à 25 lignes sur le thème « Mon quotidien à l\'école ». '
          'Attention à l\'orthographe et à la ponctuation.',
    ),
    MockAssessmentDetail(
      id: 'as-s6',
      title: 'Dictée n°3',
      description:
          'Dictée sur les homophones et les accords dans le groupe nominal.',
      instructions:
          'Aucune préparation spécifique — révision des règles vues en classe.',

      score: 16,
      maxScore: 20,
    ),
  ];
}

final _defaultEvents = [
  MockEvent(
    title: 'Rentrée scolaire',
    date: DateTime(2026, 9, 15),
    description: 'Rentrée des classes à 7h30.',
    kind: 'Événement scolaire',
  ),
  MockEvent(
    title: 'Conseil de classe',
    date: DateTime(2026, 10, 20),
    description: 'Prem trimestre — présence des parents souhaitée.',
    kind: 'Réunion',
  ),
  MockEvent(
    title: 'Sortie pédagogique',
    date: DateTime(2026, 7, 23),
    description: 'Visite du musée des civilisations.',
    kind: 'Sortie',
  ),
];

List<MockEvent> _homeCalendarSeedEvents() {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final tomorrow = today.add(const Duration(days: 1));

  return [
    MockEvent(
      title: 'Réunion parents-professeurs',
      date: today,
      description: 'Rappel — inscription avant 18h.',
      kind: 'Réunion',
    ),
    MockEvent(
      title: 'Atelier sciences',
      date: today,
      description: 'Expériences en salle de labo.',
      kind: 'Atelier',
    ),
    MockEvent(
      title: 'Jour sans école',
      date: tomorrow,
      description: 'Fermeture exceptionnelle de l\'établissement.',
      kind: 'Fermeture',
      isNonSchoolDay: true,
    ),
  ];
}

final _defaultAttendance = [
  MockAttendance(
    date: DateTime(2026, 7, 10),
    subject: 'Mathématiques',
    status: 'Absent',
  ),
  MockAttendance(
    date: DateTime(2026, 7, 8),
    subject: 'Français',
    status: 'Présent',
  ),
  MockAttendance(
    date: DateTime(2026, 7, 5),
    subject: 'Anglais',
    status: 'Retard',
  ),
];

final _defaultAcademicPeriods = [
  const MockAcademicPeriod(id: 't1', label: 'Trimestre 1'),
  const MockAcademicPeriod(id: 't2', label: 'Trimestre 2'),
  const MockAcademicPeriod(id: 't3', label: 'Trimestre 3'),
];

final _defaultTopics = [
  const MockTopic(subject: 'Anglais', title: 'School life', progress: 0),
  const MockTopic(
    subject: 'Anglais',
    title: 'Describing people and places',
    progress: 0.35,
  ),
  const MockTopic(
    subject: 'Anglais',
    title: 'Talking about the past',
    progress: 0,
  ),
  const MockTopic(
    subject: 'Français',
    title: 'Le récit autobiographique',
    progress: 0.2,
  ),
  const MockTopic(subject: 'Français', title: 'L\'argumentation', progress: 0),
  const MockTopic(
    subject: 'Mathématiques',
    title: 'Équations du premier degré',
    progress: 0.58,
  ),
  const MockTopic(
    subject: 'Sciences',
    title: 'La densité des liquides',
    progress: 0.12,
  ),
  const MockTopic(
    subject: 'Histoire-Géographie',
    title: 'L\'Afrique de l\'Ouest au XIXe siècle',
    progress: 0,
  ),
];

final _defaultGrades = [
  MockGrade(
    id: 'g1',
    subject: 'Français',
    title: 'Dictée n°3',
    score: 16,
    maxScore: 20,
    period: 'Trimestre 1',
    date: DateTime(2026, 7, 14),
  ),
  MockGrade(
    id: 'g4',
    subject: 'Français',
    title: 'Rédaction',
    score: 15,
    maxScore: 20,
    period: 'Trimestre 1',
    date: DateTime(2026, 7, 10),
    coefficient: 2,
  ),
  MockGrade(
    id: 'g2',
    subject: 'Mathématiques',
    title: 'Contrôle géométrie',
    score: 14,
    maxScore: 20,
    period: 'Trimestre 1',
    date: DateTime(2026, 7, 8),
  ),
  MockGrade(
    id: 'g5',
    subject: 'Mathématiques',
    title: 'Devoir maison',
    score: 12,
    maxScore: 20,
    period: 'Trimestre 1',
    date: DateTime(2026, 7, 5),
  ),
  MockGrade(
    id: 'g3',
    subject: 'Anglais',
    title: 'Compréhension écrite',
    score: 17,
    maxScore: 20,
    period: 'Trimestre 1',
    date: DateTime(2026, 7, 3),
  ),
];

/// Subjects with results in each period.
const _subjectsByPeriod = {
  'Trimestre 1': ['Anglais', 'Français', 'Mathématiques', 'Sciences'],
};

final _defaultFees = [
  MockFeeLine(
    id: 'f1',
    label: 'Scolarité — Collège',
    expected: 450000,
    paid: 300000,
    currency: 'EUR',
    status: 'overdue',
    dueDate: DateTime(2026, 5, 30),

    description:
        'Frais de scolarité annuels pour l\'année 2025 — 2026, '
        'répartis en trois échéances trimestrielles.',
  ),
];

final _defaultFeeInstallments = [
  MockFeeInstallment(
    feeLineId: 'f1',
    label: '1re échéance',
    amount: 150000,
    paid: 150000,
    currency: 'EUR',
    dueDate: DateTime(2026, 1, 15),
  ),
  MockFeeInstallment(
    feeLineId: 'f1',
    label: '2e échéance',
    amount: 150000,
    paid: 150000,
    currency: 'EUR',
    dueDate: DateTime(2026, 3, 30),
  ),
  MockFeeInstallment(
    feeLineId: 'f1',
    label: '3e échéance',
    amount: 150000,
    paid: 0,
    currency: 'EUR',
    dueDate: DateTime(2026, 5, 30),
  ),
];

final _defaultPayments = [
  MockPayment(
    id: 'p1',

    feeLabel: 'Scolarité — Collège',
    amount: 150000,
    currency: 'EUR',
    method: 'bank_transfer',
    date: DateTime(2026, 3, 15),
  ),
  MockPayment(
    id: 'p2',

    feeLabel: 'Scolarité — Collège',
    amount: 150000,
    currency: 'EUR',
    method: 'bank_transfer',
    date: DateTime(2026, 1, 10),
  ),
];

final _defaultMessages = [
  MockMessage(
    id: 'm1',
    title: 'Rentrée scolaire 2025',
    body:
        'La rentrée des classes aura lieu le lundi 15 septembre à 7h30. Merci de vérifier les fournitures.',
    sentAt: DateTime(2026, 7, 15),
    read: true,
  ),
  MockMessage(
    id: 'm2',
    title: 'Réunion parents-professeurs',
    body: 'La réunion se tiendra le 20 octobre à 18h en salle polyvalente.',
    sentAt: DateTime(2026, 1, 28),
    read: false,
  ),
];

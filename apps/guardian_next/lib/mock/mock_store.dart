import 'package:edaya_shared/edaya_shared.dart' show RevisionController;

part 'models.dart';
part 'fixtures.dart';

class MockStore extends RevisionController {
  MockStore() {
    _schools.addAll(_defaultSchools);
    _students.addAll(_defaultStudents);
    for (final school in _schools) {
      _selectedYearBySchool[school.id] = school.years.first;
    }
    _sessions.addAll(_buildDefaultSessions());
    _events.addAll(_defaultEvents);
    _events.addAll(_homeCalendarSeedEvents());
    _attendance.addAll(_defaultAttendance);
    _topics.addAll(_defaultTopics);
    _academicPeriods.addAll(_defaultAcademicPeriods);
    _logbook.addAll(_buildDefaultLogbook());
    _assessmentDetails.addAll(_buildDefaultAssessmentDetails());
    _grades.addAll(_defaultGrades);
    _feeLines.addAll(_defaultFees);
    _feeInstallments.addAll(_defaultFeeInstallments);
    _payments.addAll(_defaultPayments);
    _messages.addAll(_defaultMessages);
    _calendarWeekStart = mondayOf(DateTime.now());
  }

  bool isAuthenticated = false;

  static const guardianFirstName = 'Moussa';
  static const guardianLastName = 'Koné';
  static const guardianEmail = 'parent@demo.ci';

  String get guardianFullName => '$guardianFirstName $guardianLastName';
  String get guardianInitials =>
      '${guardianFirstName[0]}${guardianLastName[0]}';

  final List<MockSchool> _schools = [];
  final List<MockStudent> _students = [];
  final Map<String, String> _selectedYearBySchool = {};
  String activeStudentId = 'amina';

  final List<MockSession> _sessions = [];
  final List<MockEvent> _events = [];
  final List<MockAttendance> _attendance = [];
  final List<MockTopic> _topics = [];
  final List<MockLogbookEntry> _logbook = [];
  final List<MockAssessmentDetail> _assessmentDetails = [];
  final List<MockAcademicPeriod> _academicPeriods = [];
  final List<MockGrade> _grades = [];
  final List<MockFeeLine> _feeLines = [];
  final List<MockFeeInstallment> _feeInstallments = [];
  final List<MockPayment> _payments = [];
  final List<MockMessage> _messages = [];

  int selectedDayIndex = DateTime.now().weekday - 1;

  String selectedPeriodId = 't1';
  late DateTime _calendarWeekStart;

  static DateTime mondayOf(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    return normalized.subtract(
      Duration(days: normalized.weekday - DateTime.monday),
    );
  }

  List<MockStudent> get students => List.unmodifiable(_students);

  MockStudent get activeStudent =>
      _students.firstWhere((s) => s.id == activeStudentId);

  MockSchool get activeSchool =>
      _schools.firstWhere((s) => s.id == activeStudent.schoolId);

  String get selectedYear => selectedYearForSchool(activeStudent.schoolId);

  String selectedYearForSchool(String schoolId) {
    final stored = _selectedYearBySchool[schoolId];
    if (stored != null) return stored;
    return _schools.firstWhere((school) => school.id == schoolId).years.first;
  }

  List<SchoolStudentGroup> get studentsBySchool {
    return [
      for (final school in _schools)
        SchoolStudentGroup(
          school: school,
          students: _students
              .where((student) => student.schoolId == school.id)
              .toList(),
        ),
    ].where((group) => group.students.isNotEmpty).toList();
  }

  List<MockAttendance> get attendance => List.unmodifiable(_attendance);

  List<MockAcademicPeriod> get academicPeriods =>
      List.unmodifiable(_academicPeriods);

  List<String> get subjects => const [
    'Anglais',
    'Français',
    'Mathématiques',
    'Sciences',
    'Histoire-Géographie',
  ];

  List<MockTopic> topicsForSubject(String subject) =>
      _topics.where((topic) => topic.subject == subject).toList();

  List<MockLogbookEntry> logbookForSubject(String subject) =>
      _logbook.where((entry) => entry.subject == subject).toList();

  double progressForSubject(String subject) {
    final topics = topicsForSubject(subject);
    if (topics.isEmpty) return 0;
    return topics.map((topic) => topic.progress).reduce((a, b) => a + b) /
        topics.length;
  }

  String statusForSubject(String subject) {
    final progress = progressForSubject(subject);
    if (progress <= 0) return 'Non commencé';
    if (progress >= 1) return 'Terminé';
    return 'En cours';
  }

  List<SubjectProgressSummary> get subjectProgressSummaries => [
    for (final subject in subjects)
      SubjectProgressSummary(
        subject: subject,
        progress: progressForSubject(subject),

        topicCount: topicsForSubject(subject).length,
      ),
  ];

  List<MockGrade> gradesForPeriod(String periodLabel) {
    return _grades.where((grade) => grade.period == periodLabel).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  List<MockGrade> gradesForSubjectAndPeriod(
    String subject,
    String periodLabel,
  ) {
    return _grades
        .where(
          (grade) => grade.subject == subject && grade.period == periodLabel,
        )
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  MockAcademicPeriod? periodById(String periodId) {
    try {
      return _academicPeriods.firstWhere((period) => period.id == periodId);
    } on Object {
      return null;
    }
  }

  List<MockSubjectPeriodResults> subjectResultsForPeriod(String periodLabel) {
    final subjects = _subjectsByPeriod[periodLabel] ?? const <String>[];
    return subjects.map((subject) {
      final grades = gradesForSubjectAndPeriod(subject, periodLabel);
      return MockSubjectPeriodResults(
        subject: subject,

        average: grades.isEmpty ? null : _weightedAverage(grades),
      );
    }).toList()..sort((a, b) => a.subject.compareTo(b.subject));
  }

  static double _weightedAverage(List<MockGrade> grades) {
    var total = 0.0;
    var coefficientSum = 0.0;
    for (final grade in grades) {
      final normalized = (grade.score / grade.maxScore) * 20;
      total += normalized * grade.coefficient;
      coefficientSum += grade.coefficient;
    }
    if (coefficientSum == 0) return 0;
    return total / coefficientSum;
  }

  List<MockFeeLine> get feeLines => List.unmodifiable(_feeLines);

  List<MockPayment> get payments => List.unmodifiable(_payments);

  MockFeeLine? feeById(String id) {
    try {
      return _feeLines.firstWhere((fee) => fee.id == id);
    } on Object {
      return null;
    }
  }

  List<MockFeeInstallment> installmentsForFee(String feeLineId) {
    return _feeInstallments
        .where((installment) => installment.feeLineId == feeLineId)
        .toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
  }

  List<MockMessage> get messages => List.unmodifiable(_messages);

  DateTime get selectedCalendarDate =>
      _calendarWeekStart.add(Duration(days: selectedDayIndex));

  DateTime dateForWeekDay(int dayIndex) =>
      _calendarWeekStart.add(Duration(days: dayIndex));

  List<MockEvent> get eventsForSelectedDay =>
      _events.where((event) => event.occursOn(selectedCalendarDate)).toList();

  List<MockSession> sessionsForDay(DateTime day) {
    return _sessions
        .where((session) => _isSameCalendarDay(session.date, day))
        .toList()
      ..sort((a, b) => a.startHour.compareTo(b.startHour));
  }

  void selectCalendarDate(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    _calendarWeekStart = mondayOf(normalized);
    selectedDayIndex = normalized.weekday - DateTime.monday;
    refresh();
  }

  void goToPreviousWeek() {
    _calendarWeekStart = _calendarWeekStart.subtract(const Duration(days: 7));
    refresh();
  }

  void goToNextWeek() {
    _calendarWeekStart = _calendarWeekStart.add(const Duration(days: 7));
    refresh();
  }

  int get unreadCount => _messages.where((m) => !m.read).length;
  int get overdueFeeCount =>
      _feeLines.where((f) => f.status == 'En retard').length;

  double get feeExpected => _feeLines.fold(0, (s, f) => s + f.expected);
  double get feePaid => _feeLines.fold(0, (s, f) => s + f.paid);
  double get feeBalance => (feeExpected - feePaid).clamp(0, feeExpected);

  void signIn() {
    isAuthenticated = true;
    refresh();
  }

  void signOut() {
    isAuthenticated = false;
    refresh();
  }

  void selectStudent(String id) {
    activeStudentId = id;
    refresh();
  }

  static const _subjectSlugs = <String, String>{
    'anglais': 'Anglais',
    'francais': 'Français',
    'mathematiques': 'Mathématiques',
    'sciences': 'Sciences',
    'histoire-geographie': 'Histoire-Géographie',
  };

  static String subjectFromRouteParam(String param) =>
      _subjectSlugs[param] ?? param;

  MockSession? sessionById(String id) {
    try {
      return _sessions.firstWhere((s) => s.id == id);
    } on Object {
      return null;
    }
  }

  MockLogbookEntry? logbookEntryById(String id) {
    try {
      return _logbook.firstWhere((entry) => entry.id == id);
    } on Object {
      return null;
    }
  }

  MockLogbookEntry? logbookForSession(String sessionId) {
    final session = sessionById(sessionId);
    final entryId = session?.logbookEntryId;
    if (entryId == null) return null;
    return logbookEntryById(entryId);
  }

  MockAssessmentDetail? assessmentForSession(String sessionId) {
    final session = sessionById(sessionId);
    final detailId = session?.assessmentDetailId;
    if (detailId == null) return null;
    return assessmentDetailById(detailId);
  }

  MockAssessmentDetail? assessmentDetailById(String id) {
    try {
      return _assessmentDetails.firstWhere((detail) => detail.id == id);
    } on Object {
      return null;
    }
  }

  MockPayment? paymentById(String id) {
    try {
      return _payments.firstWhere((p) => p.id == id);
    } on Object {
      return null;
    }
  }

  MockMessage? messageById(String id) {
    try {
      return _messages.firstWhere((m) => m.id == id);
    } on Object {
      return null;
    }
  }
}

bool _isSameCalendarDay(DateTime a, DateTime b) {
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

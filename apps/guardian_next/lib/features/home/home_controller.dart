import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../common/utils/entity_filters.dart';
import '../calendar/models/calendar_session.dart';
import '../calendar/models/school_event.dart';
import '../context/academic_year_controller.dart';
import '../context/student_context_controller.dart';
import '../fees/models/student_charge_line.dart';
import '../scolarite/grades_data.dart';
import '../scolarite/models/grade_entry.dart';
import '../scolarite/models/report_card_summary.dart';

class HomeFinanceAlert {
  const HomeFinanceAlert({
    required this.id,
    required this.label,
    required this.amount,
    required this.currency,
    required this.dueDate,
    required this.isOverdue,
  });

  final String id;
  final String label;
  final int amount;
  final String currency;
  final DateTime dueDate;
  final bool isOverdue;
}

class HomeDayPlan {
  const HomeDayPlan({
    required this.dayOffset,
    required this.sessions,
    required this.events,
    required this.noSchoolDay,
  });

  final int dayOffset;
  final List<CalendarSession> sessions;
  final List<SchoolEvent> events;
  final SchoolEvent? noSchoolDay;

  bool get hasContent =>
      noSchoolDay != null || events.isNotEmpty || sessions.isNotEmpty;

  int get lessonCount => sessions.where((s) => s.kind == 'lesson').length;
  int get assessmentCount =>
      sessions.where((s) => s.kind == 'assessment').length;
}

class HomeController extends LevitController with LevitTasksMixin {
  HomeController({
    required StudentContextController studentContext,
    required AcademicYearController academicYear,
    required AppSessionController session,
    required SchoolClientFactory schoolClient,
  }) : _studentContext = studentContext,
       _academicYear = academicYear,
       _session = session,
       _schoolClient = schoolClient;

  final StudentContextController _studentContext;
  final AcademicYearController _academicYear;
  final AppSessionController _session;
  final SchoolClientFactory _schoolClient;

  int _dayPlanGeneration = 0;

  @override
  Future<void> onClose() async {
    _dayPlanGeneration++;
    await super.onClose();
  }

  final _overdueFeeCount = LxVar(0);
  late final overdueFeeCount = _overdueFeeCount.asReadable;
  final _loadWarnings = LxVar<Set<String>>(const {});
  late final loadWarnings = _loadWarnings.asReadable;
  final _feeBalance = LxVar(0);
  late final feeBalance = _feeBalance.asReadable;
  final _feeCurrency = LxVar('XOF');
  late final feeCurrency = _feeCurrency.asReadable;
  final _unreadCount = LxVar(0);
  late final unreadCount = _unreadCount.asReadable;
  final _openCampaigns = LxVar<List<GuardianFamilyFeedbackCampaign>>(const []);
  late final openCampaigns = _openCampaigns.asReadable;
  final _photoNeedsAttention = LxVar(false);
  late final photoNeedsAttention = _photoNeedsAttention.asReadable;
  final _leftoverPapers = LxVar<List<DocumentIssuanceRecord>>(const []);
  late final leftoverPapers = _leftoverPapers.asReadable;
  final _financeAlerts = LxVar<List<HomeFinanceAlert>>(const []);
  late final financeAlerts = _financeAlerts.asReadable;
  final _latestBulletin = LxVar<ReportCardSummary?>(null);
  late final latestBulletin = _latestBulletin.asReadable;
  final _latestGrades = LxVar<List<GradeEntry>>(const []);
  late final latestGrades = _latestGrades.asReadable;
  final _todayPlan = LxVar<HomeDayPlan?>(null);
  late final todayPlan = _todayPlan.asReadable;
  final _tomorrowPlan = LxVar<HomeDayPlan?>(null);
  late final tomorrowPlan = _tomorrowPlan.asReadable;
  final _errorMessage = LxVar('');
  late final errorMessage = _errorMessage.asReadable;
  final _selectedDayOffset = LxVar(0);
  late final selectedDayOffset = _selectedDayOffset.asReadable;

  @override
  void onInit() {
    super.onInit();

    for (final subscription in [
      _studentContext.classGroupId.stream,
      _studentContext.activeStudent.stream,
      _academicYear.selectedYearId.stream,
      _session.user.stream,
    ]) {
      own(subscription.listen((_) => unawaited(load())));
    }

    own(
      _studentContext.isLoading.stream.listen((loading) {
        if (!loading) unawaited(_loadCampaigns());
      }),
    );
    unawaited(load());
  }

  void openCalendarDay(int dayOffset) {
    _selectedDayOffset.value = dayOffset;
  }

  Future<void> load() async {
    await runLatestOrNull('load', (task) async {
      await Future.wait([
        _loadFees(),
        _loadInbox(),
        _loadCampaigns(),
        _loadChildAttention(),
        _loadAcademicHighlights(),
        _loadDayPlans(),
      ]);
      task.throwIfCancelled();
    });
  }

  Future<void> _loadFees() async {
    final studentId = _studentContext.activeStudentId;
    final yearId = _academicYear.selectedYearId.value;
    if (studentId == null || yearId == null) {
      _overdueFeeCount.value = 0;
      _feeBalance.value = 0;
      return;
    }

    try {
      final rows = await _schoolClient().studentCharges.list(
        studentChargesForStudent(studentId: studentId, academicYearId: yearId),
      );
      final lines = rows
          .where((row) => row['status'] != 'cancelled')
          .map(StudentChargeLine.fromJson)
          .toList();
      _overdueFeeCount.value = lines
          .where((line) => line.status == ChargeStatus.overdue)
          .length;
      _feeBalance.value = lines.fold<int>(
        0,
        (sum, line) => sum + line.remainingObligation,
      );
      _clearWarn('fees');
      if (lines.isNotEmpty) {
        _feeCurrency.value = lines.first.currency;
      }
      _financeAlerts.value =
          lines
              .where(
                (line) =>
                    line.dueDate != null &&
                    line.remainingObligation > 0 &&
                    (line.status == ChargeStatus.overdue ||
                        line.status == ChargeStatus.pending ||
                        line.status == ChargeStatus.partial),
              )
              .map(
                (line) => HomeFinanceAlert(
                  id: line.id,
                  label: line.label,
                  amount: line.remainingObligation,
                  currency: line.currency,
                  dueDate: line.dueDate!,
                  isOverdue: line.status == ChargeStatus.overdue,
                ),
              )
              .toList()
            ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    } on Object {
      _warn('fees');
    }
  }

  void _warn(String key) {
    _loadWarnings.value = {...loadWarnings.value, key};
  }

  void _clearWarn(String key) {
    if (!loadWarnings.value.contains(key)) {
      return;
    }
    _loadWarnings.value = {...loadWarnings.value}..remove(key);
  }

  Future<void> _loadInbox() async {
    final subjectId = _session.user.value?.id;
    if (subjectId == null) {
      _unreadCount.value = 0;
      return;
    }
    try {
      final rows = await _schoolClient().messageDeliveries.list(
        deliveriesForSubject(subjectId),
      );
      _unreadCount.value = rows.where((row) => row['status'] != 'read').length;
      _clearWarn('inbox');
    } on Object {
      _warn('inbox');
    }
  }

  int _campaignGeneration = 0;
  GuardianPupilSelection? _campaignSelection;

  Future<void> _loadCampaigns() async {
    final generation = ++_campaignGeneration;
    final selection = _studentContext.verifiedSelection;
    if (_campaignSelection != selection) _openCampaigns.value = const [];
    _campaignSelection = selection;
    if (selection == null) {
      _openCampaigns.value = const [];
      return;
    }
    bool current() =>
        !isClosed &&
        generation == _campaignGeneration &&
        selection == _studentContext.verifiedSelection;
    try {
      final items = await listGuardianFamilyFeedbackCampaigns(
        _schoolClient(),
        studentId: selection.studentId,
      );
      if (current())
        _openCampaigns.value = items
            .where((item) => item.hasOpenTargets)
            .toList();
    } on Object {
      if (current()) _openCampaigns.value = const [];
    }
  }

  Future<void> _loadChildAttention() async {
    final studentId = _studentContext.activeStudentId;
    final yearId = _academicYear.selectedYearId.value;
    if (studentId == null) {
      _photoNeedsAttention.value = false;
      _leftoverPapers.value = const [];
      return;
    }

    try {
      final rows = await optionalEntityList(
        _schoolClient().studentPhotoSubmissions.list({
          'studentId': studentId,
          r'$limit': 20,
        }),
      );
      _photoNeedsAttention.value = rows.any(
        (row) => row['status'] == 'pending' || row['status'] == 'rejected',
      );
    } on Object {
      _photoNeedsAttention.value = false;
    }

    if (yearId == null) {
      _leftoverPapers.value = const [];
      return;
    }

    try {
      final items = await listDocumentIssuances(
        _schoolClient(),
        studentId: studentId,
        academicYearId: yearId,
      );
      _leftoverPapers.value = items
          .where((item) => isLeftoverFamilyPaper(item.templateKey))
          .where((item) => item.isDownloadable || item.isPending)
          .toList();
    } on Object {
      _leftoverPapers.value = const [];
    }
  }

  Future<void> _loadAcademicHighlights() async {
    final studentId = _studentContext.activeStudentId;
    if (studentId == null) {
      _latestBulletin.value = null;
      _latestGrades.value = const [];
      return;
    }

    try {
      final client = _schoolClient();
      final reportRows = await client.results.list(
        publishedReportCardsForStudent(studentId),
      );
      if (reportRows.isEmpty) {
        _latestBulletin.value = null;
      } else {
        final cards =
            reportRows
                .map(
                  (row) => ReportCardSummary.fromJson(
                    row,
                    periodName:
                        row['periodId'] as String? ??
                        systemL10n().periodFallback,
                  ),
                )
                .toList()
              ..sort((a, b) {
                final aDate =
                    a.publishedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
                final bDate =
                    b.publishedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
                return bDate.compareTo(aDate);
              });
        _latestBulletin.value = cards.first;
      }
    } on Object {
      _latestBulletin.value = null;
    }

    final classGroupId = _studentContext.classGroupId.value;
    if (classGroupId == null) {
      _latestGrades.value = const [];
      return;
    }

    try {
      final client = _schoolClient();
      final sources = await fetchStudentGradeSources(
        client: client,
        studentId: studentId,
        classGroupId: classGroupId,
        subjectFallback: systemL10n().subjectFallback,
      );
      final entries = <GradeEntry>[];
      for (final result in sources.results) {
        final assessment =
            sources.assessmentById[result['assessmentId'] as String?];
        if (assessment == null) continue;
        entries.add(
          GradeEntry.fromMaps(
            result: result,
            assessment: assessment,
            subjectName:
                sources.subjectNameByClassSubjectId[assessment['classSubjectId']
                    as String?] ??
                systemL10n().subjectFallback,
            periodName:
                assessment['periodId'] as String? ??
                systemL10n().periodFallback,
          ),
        );
      }
      entries.sort((a, b) {
        final aDate = a.date ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bDate = b.date ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bDate.compareTo(aDate);
      });
      _latestGrades.value = entries
          .where((entry) => entry.hasScore)
          .take(3)
          .toList();
    } on Object {
      _latestGrades.value = const [];
    }
  }

  Future<void> _loadDayPlans() async {
    final generation = ++_dayPlanGeneration;
    final studentId = _studentContext.activeStudentId;
    final yearId = _academicYear.selectedYearId.value;
    bool isCurrent() =>
        generation == _dayPlanGeneration &&
        studentId == _studentContext.activeStudentId &&
        yearId == _academicYear.selectedYearId.value;
    _todayPlan.value = null;
    _tomorrowPlan.value = null;
    if (studentId == null || yearId == null) {
      _todayPlan.value = null;
      _tomorrowPlan.value = null;
      return;
    }

    try {
      final client = _schoolClient();
      final today = defaultCalendarDay(SchoolClock.of(this.scope).read());
      final weekStart = startOfWeek(today);
      final range = planningDateRangeForWeek(weekStart);
      final occurrences = await fetchStudentTimetableOccurrences(
        client,
        studentId,
        range: range,
      );
      if (!isCurrent()) return;
      final sessions = occurrences
          .map(
            (occurrence) => CalendarSession.fromOccurrence(
              occurrence,
              timeZone: _studentContext.schoolTimeZone.value,
            ),
          )
          .toList(growable: false);

      List<SchoolEvent> events = const [];
      try {
        final eventRows = await client.calendarEvents.list(
          academicYearScope(yearId),
        );
        events = eventRows.map(SchoolEvent.fromJson).toList(growable: false);
      } on Object {
        events = const [];
      }

      if (!isCurrent()) return;
      _todayPlan.value = _planForOffset(0, today, sessions, events);
      _tomorrowPlan.value = _planForOffset(1, today, sessions, events);
    } on Object {
      if (!isCurrent()) return;
      _todayPlan.value = null;
      _tomorrowPlan.value = null;
    }
  }

  HomeDayPlan _planForOffset(
    int offset,
    DateTime today,
    List<CalendarSession> sessions,
    List<SchoolEvent> events,
  ) {
    final day = DateTime(
      today.year,
      today.month,
      today.day,
    ).add(Duration(days: offset));
    final daySessions = sessions.where((s) => s.occursOn(day)).toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    final dayEvents = events.where((e) => e.occursOn(day)).toList();
    final noSchool = dayEvents.where((e) => e.isNonSchoolDay).firstOrNull;
    return HomeDayPlan(
      dayOffset: offset,
      sessions: daySessions,
      events: dayEvents.where((e) => !e.isNonSchoolDay).toList(),
      noSchoolDay: noSchool,
    );
  }
}

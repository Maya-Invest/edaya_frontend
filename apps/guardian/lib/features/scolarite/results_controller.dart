import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../common/utils/academic_period.dart';
import '../../common/utils/entity_filters.dart';
import '../context/academic_year_controller.dart';
import '../context/student_context_controller.dart';
import 'grades_data.dart';
import 'models/grade_entry.dart';
import 'models/report_card_summary.dart';

class ResultsPeriod {
  const ResultsPeriod({
    required this.id,
    required this.label,
    required this.isCurrent,
  });

  final String id;
  final String label;
  final bool isCurrent;
}

class SubjectPeriodResult {
  const SubjectPeriodResult({
    required this.subject,
    required this.periodId,
    required this.periodLabel,
    required this.gradeCount,
    this.average,
    this.maxScore = 20,
    this.policy,
  });

  final String subject;
  final String periodId;
  final String periodLabel;
  final int gradeCount;
  final double? average;
  final double maxScore;
  final GradingPolicyView? policy;

  bool get hasAverage => average != null;

  String get averageLabel {
    if (policy != null) return policy!.display(average);
    if (average == null) return '—';
    final formatted = average! % 1 == 0
        ? average!.toInt().toString()
        : average!.toStringAsFixed(2).replaceAll('.', ',');
    return '$formatted / ${maxScore.toInt()}';
  }

  String get stateLabel => gradeCount == 0
      ? systemL10n().noMarks
      : systemL10n().reportCardStatusPublished;
}

/// Notes + bulletins for the Scolarité list tab (from EvaluationsController).
class ResultsController extends LevitController with LevitReactiveTasksMixin {
  ResultsController({
    required StudentContextController studentContext,
    required AcademicYearController academicYear,
    required SchoolClientFactory schoolClient,
  }) : _studentContext = studentContext,
       _academicYear = academicYear,
       _schoolClient = schoolClient;

  final StudentContextController _studentContext;
  final AcademicYearController _academicYear;
  final SchoolClientFactory _schoolClient;
  int _progressGeneration = 0;

  @override
  Future<void> onClose() async {
    _progressGeneration++;
    await super.onClose();
  }

  GradingPolicyView? _gradingPolicy;
  final _periods = LxVar<List<ResultsPeriod>>(const []);
  late final periods = _periods.asReadable;
  final _gradeGroups = LxVar<List<SubjectGradeGroup>>(
    const [],
    isSensitive: true,
  );
  late final gradeGroups = _gradeGroups.asReadable;
  final _reportCards = LxVar<List<ReportCardSummary>>(
    const [],
    isSensitive: true,
  );
  late final reportCards = _reportCards.asReadable;
  final _expandedPeriodIds = LxVar<Set<String>>({});
  late final expandedPeriodIds = _expandedPeriodIds.asReadable;
  final _overallProgramProgress = LxVar(0.0);
  late final overallProgramProgress = _overallProgramProgress.asReadable;
  final _subjectsWithProgrammeCount = LxVar(0);
  late final subjectsWithProgrammeCount =
      _subjectsWithProgrammeCount.asReadable;
  final _errorMessage = LxVar('');
  late final errorMessage = _errorMessage.asReadable;

  @override
  void onInit() {
    super.onInit();

    for (final subscription in [
      _studentContext.classGroupId.stream,
      _studentContext.activeStudent.stream,
      _studentContext.isEnrolled.stream,
      _academicYear.selectedYearId.stream,
    ]) {
      own(subscription.listen((_) => unawaited(reloadData())));
    }

    unawaited(reloadData());
  }

  DataStatus get dataStatus {
    if (isBusy.value &&
        gradeGroups.value.isEmpty &&
        reportCards.value.isEmpty) {
      return DataStatus.loading;
    }
    if (errorMessage.value.isNotEmpty &&
        gradeGroups.value.isEmpty &&
        reportCards.value.isEmpty) {
      return DataStatus.error;
    }
    if (_studentContext.activeStudent.value == null) {
      return DataStatus.empty;
    }
    return DataStatus.ready;
  }

  void togglePeriod(String periodId) {
    final next = {...expandedPeriodIds.value};
    if (!next.add(periodId)) {
      next.remove(periodId);
    }
    _expandedPeriodIds.value = next;
  }

  ReportCardSummary? reportCardForPeriod(String periodId) {
    for (final card in reportCards.value) {
      if (card.periodId == periodId) return card;
    }
    return null;
  }

  List<SubjectPeriodResult> subjectResultsForPeriod(String periodId) {
    final period = periods.value.where((p) => p.id == periodId).firstOrNull;
    if (period == null) return const [];

    return gradeGroups.value
        .map((group) {
          final entries = group.entries
              .where((e) => e.periodId == periodId)
              .toList();
          return SubjectPeriodResult(
            subject: group.subjectName,
            periodId: periodId,
            periodLabel: period.label,
            gradeCount: entries.length,
            policy: _gradingPolicy,
            maxScore: _gradingPolicy?.maximum ?? 20,
            average: _weightedAverage(entries.where((e) => e.hasScore)),
          );
        })
        .where((r) => r.gradeCount > 0 || true)
        .toList()
      ..sort((a, b) => a.subject.compareTo(b.subject));
  }

  static String subjectRouteParam(String subject) =>
      Uri.encodeComponent(subject);

  Future<void> reloadData() async {
    await loadPeriods();
    await Future.wait([loadEvaluationsData(), loadProgressSummary()]);
  }

  Future<void> loadPeriods() async {
    final yearId = _academicYear.selectedYearId.value;
    if (yearId == null) {
      _periods.value = const [];
      return;
    }

    try {
      final client = _schoolClient();
      final rows = sortAcademicPeriods(
        await client.academicPeriods.list(academicYearScope(yearId)),
      );
      final currentId = currentAcademicPeriodId(
        rows,
        onDate: SchoolClock.of(this.scope).read(),
      );
      final parsed = rows
          .map(
            (row) => ResultsPeriod(
              id: row['id'] as String,
              label: academicPeriodLabel(row),
              isCurrent: row['id'] == currentId,
            ),
          )
          .toList();
      _periods.value = parsed;

      if (expandedPeriodIds.value.isEmpty && parsed.isNotEmpty) {
        final openId = currentId ?? parsed.first.id;
        _expandedPeriodIds.value = {openId};
      }
    } on Object catch (error) {
      _errorMessage.value = systemL10n().couldNotLoadAcademicData(
        error.toString(),
      );
      _periods.value = const [];
    }
  }

  Future<void> loadEvaluationsData() async {
    final studentId = _studentContext.activeStudentId;
    final classGroupId = _studentContext.classGroupId.value;
    final yearId = _academicYear.selectedYearId.value;

    if (studentId == null || yearId == null) {
      _gradeGroups.value = const [];
      _reportCards.value = const [];
      return;
    }

    _errorMessage.value = '';
    await runLatestOrNull('loadEvaluationsData', (task) async {
      try {
        final client = _schoolClient();
        final periodNameById = {
          for (final period in periods.value) period.id: period.label,
        };

        if (classGroupId == null) {
          _gradeGroups.value = const [];
        } else {
          final sources = await fetchStudentGradeSources(
            client: client,
            studentId: studentId,
            classGroupId: classGroupId,
            subjectFallback: systemL10n().subjectFallback,
          );
          task.throwIfCancelled();

          _gradingPolicy = sources.gradingPolicy;
          final entries = <GradeEntry>[];
          for (final result in sources.results) {
            final assessmentId = result['assessmentId'] as String?;
            final assessment = assessmentId == null
                ? null
                : sources.assessmentById[assessmentId];
            if (assessment == null) continue;
            final classSubjectId = assessment['classSubjectId'] as String?;
            entries.add(
              GradeEntry.fromMaps(
                result: result,
                assessment: assessment,
                subjectName:
                    sources.subjectNameByClassSubjectId[classSubjectId] ??
                    systemL10n().subjectFallback,
                periodName:
                    periodNameById[assessment['periodId'] as String?] ??
                    assessment['periodId'] as String? ??
                    systemL10n().periodFallback,
              ),
            );
          }
          entries.sort((a, b) {
            final aDate = a.date;
            final bDate = b.date;
            if (aDate == null && bDate == null) {
              return a.title.compareTo(b.title);
            }
            if (aDate == null) return 1;
            if (bDate == null) return -1;
            return bDate.compareTo(aDate);
          });

          final grouped = <String, List<GradeEntry>>{};
          for (final entry in entries) {
            grouped.putIfAbsent(entry.subjectName, () => []).add(entry);
          }
          final groups =
              grouped.entries
                  .map(
                    (entry) => SubjectGradeGroup(
                      subjectName: entry.key,
                      entries: entry.value,
                      average: _weightedAverage(
                        entry.value.where((grade) => grade.hasScore),
                      ),
                    ),
                  )
                  .toList()
                ..sort((a, b) => a.subjectName.compareTo(b.subjectName));
          _gradeGroups.value = groups;
        }

        final reportCardRows = await client.results.list(
          publishedReportCardsForStudent(studentId),
        );
        task.throwIfCancelled();
        final cards = _dedupeReportCardsByPeriod(
          reportCardRows
              .map(
                (row) => ReportCardSummary.fromJson(
                  row,
                  periodName:
                      periodNameById[row['periodId'] as String?] ??
                      row['periodId'] as String? ??
                      systemL10n().periodFallback,
                ),
              )
              .toList(),
        );
        _reportCards.value = cards;
      } on api.ApiError catch (error) {
        _errorMessage.value = systemL10n().couldNotLoadAcademicData(
          error.toString(),
        );
        _gradeGroups.value = const [];
        _reportCards.value = const [];
      } on Object catch (error) {
        _errorMessage.value = systemL10n().couldNotLoadAcademicData(
          error.toString(),
        );
        _gradeGroups.value = const [];
        _reportCards.value = const [];
      }
    });
  }

  Future<void> loadProgressSummary() async {
    final generation = ++_progressGeneration;
    final studentId = _studentContext.activeStudentId;
    final classGroupId = _studentContext.classGroupId.value;
    _overallProgramProgress.value = 0;
    _subjectsWithProgrammeCount.value = 0;
    if (studentId == null || classGroupId == null) {
      _overallProgramProgress.value = 0;
      _subjectsWithProgrammeCount.value = 0;
      return;
    }

    try {
      final client = _schoolClient();
      final participation = await StudentSubjectParticipation.load(
        client,
        studentId,
      );
      if (generation != _progressGeneration ||
          studentId != _studentContext.activeStudentId ||
          classGroupId != _studentContext.classGroupId.value) {
        return;
      }
      final classSubjects = participation
          .currentSubjects()
          .where((row) => row['classGroupId'] == classGroupId)
          .toList();
      if (classSubjects.isEmpty) {
        _overallProgramProgress.value = 0;
        _subjectsWithProgrammeCount.value = 0;
        return;
      }
      var total = 0.0;
      var withProgramme = 0;
      for (final cs in classSubjects) {
        final pct = (cs['completedPercentage'] as num?)?.toDouble() ?? 0;
        total += pct;
        if (pct > 0 || true) withProgramme++;
      }
      _overallProgramProgress.value = (total / classSubjects.length / 100)
          .clamp(0, 1);
      _subjectsWithProgrammeCount.value = withProgramme;
    } on Object {
      // Non-fatal for results tab.
    }
  }

  double? _weightedAverage(Iterable<GradeEntry> entries) =>
      averageGrades(entries, _gradingPolicy);

  List<ReportCardSummary> _dedupeReportCardsByPeriod(
    List<ReportCardSummary> cards,
  ) {
    final bestByPeriod = <String, ReportCardSummary>{};
    for (final card in cards) {
      final existing = bestByPeriod[card.periodId];
      if (existing == null) {
        bestByPeriod[card.periodId] = card;
        continue;
      }
      final cardDate =
          card.publishedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final existingDate =
          existing.publishedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      if (cardDate.isAfter(existingDate)) {
        bestByPeriod[card.periodId] = card;
      }
    }
    return bestByPeriod.values.toList()..sort((a, b) {
      final aDate = a.publishedAt;
      final bDate = b.publishedAt;
      if (aDate == null && bDate == null) {
        return b.periodName.compareTo(a.periodName);
      }
      if (aDate == null) return 1;
      if (bDate == null) return -1;
      return bDate.compareTo(aDate);
    });
  }
}

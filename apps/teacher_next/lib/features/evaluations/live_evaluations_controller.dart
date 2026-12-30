import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../live/entity_queries.dart';
import '../context/academic_year_controller.dart';
import '../context/teacher_context_controller.dart';

class LiveEvaluationSummary {
  const LiveEvaluationSummary({
    required this.id,
    required this.title,
    required this.classGroupId,
    required this.classSubjectId,
    required this.periodId,
    required this.classLabel,
    required this.subjectLabel,
    required this.gradedCount,
    required this.totalStudents,
    this.maxScore = 20,
    this.kind = 'quiz',
    this.coefficient,
    this.date,
    this.submitted,
  });

  final String id;
  final String title;
  final String classGroupId;
  final String classSubjectId;
  final String periodId;
  final String classLabel;
  final String subjectLabel;
  final int gradedCount;
  final int totalStudents;
  final double maxScore;
  final String kind;
  final String? date;
  final num? coefficient;

  /// Whether the marks were handed in; null when the list does not say.
  final bool? submitted;

  bool get needsMarks => totalStudents > 0 && gradedCount < totalStudents;

  LiveEvaluationSummary copyWith({int? gradedCount}) {
    return LiveEvaluationSummary(
      id: id,
      title: title,
      classGroupId: classGroupId,
      classSubjectId: classSubjectId,
      periodId: periodId,
      classLabel: classLabel,
      subjectLabel: subjectLabel,
      gradedCount: gradedCount ?? this.gradedCount,
      totalStudents: totalStudents,
      maxScore: maxScore,
      kind: kind,
      date: date,
      coefficient: coefficient,
      submitted: submitted,
    );
  }
}

class ClassSubjectOption {
  const ClassSubjectOption({
    required this.id,
    required this.classGroupId,
    required this.label,
  });

  final String id;
  final String classGroupId;
  final String label;
}

class LiveEvaluationsController extends LevitController with LevitTasksMixin {
  LiveEvaluationsController({
    required TeacherContextController teacherContext,
    required AcademicYearController academicYear,
    required SchoolClientFactory schoolClient,
  }) : _teacherContext = teacherContext,
       _academicYear = academicYear,
       _schoolClient = schoolClient;

  final TeacherContextController _teacherContext;
  final AcademicYearController _academicYear;
  final SchoolClientFactory _schoolClient;

  final _read = LxVar<LxStatus<List<LiveEvaluationSummary>>>(
    LxIdle(),
    isSensitive: true,
  );
  late final LxReadable<List<LiveEvaluationSummary>> evaluations = lxComputed(
    () => _read.value.lastValue ?? const <LiveEvaluationSummary>[],
    isSensitive: true,
  );
  late final loading = lxComputed(() => _read.value.isWaiting);
  late final errorMessage = lxComputed(
    () => _read.value.failure(systemL10n().couldNotLoadEvaluations),
  );
  final _periods = LxVar<List<Map<String, dynamic>>>(const []);
  late final periods = _periods.asReadable;
  final _selectedPeriodId = LxVar<String?>(null);
  late final selectedPeriodId = _selectedPeriodId.asReadable;
  final _classSubjects = LxVar<List<ClassSubjectOption>>(const []);
  late final classSubjects = _classSubjects.asReadable;
  final _selectedEvaluationId = LxVar<String?>(null);
  late final selectedEvaluationId = _selectedEvaluationId.asReadable;
  void changeSelectedEvaluationId(String? next) =>
      _selectedEvaluationId.value = next;
  String? _contextKey;

  @override
  void onInit() {
    super.onInit();

    LxWorker(
      lxComputed(
        () => (
          _selectionKey,
          _teacherContext.assignedClasses.value,
          _teacherContext.taughtClassSubjectIds.value,
        ),
        isSensitive: true,
      ),
      (_) => unawaited(reload()),
    );
    unawaited(reload());
  }

  List<LiveEvaluationSummary> get needingMarks =>
      evaluations.value.where((item) => item.needsMarks).toList();

  LiveEvaluationSummary? evaluationById(String id) {
    for (final item in evaluations.value) {
      if (item.id == id) {
        return item;
      }
    }
    return null;
  }

  void selectPeriod(String periodId) {
    if (periodId != selectedPeriodId.value) _read.value = LxIdle();
    _selectedEvaluationId.value = null;
    _selectedPeriodId.value = periodId;
    unawaited(loadEvaluations());
  }

  bool get _useEvaluationQuery =>
      const bool.fromEnvironment('EDAYA_TEACHER_EVALUATIONS_QUERY') &&
      !SchoolClock.of(scope).demo;

  String get _selectionKey =>
      '${_teacherContext.selection?.schoolId}/${_teacherContext.teacherId.value}/${_academicYear.selectedYearId.value}/${_teacherContext.activeAssignmentId.value}';

  Future<void> reload() async {
    final key = _selectionKey;
    if (_contextKey != key) {
      _contextKey = key;
      _classSubjects.value = const [];
      cancelTask('loadEvaluations');
      _selectedEvaluationId.value = null;
      _read.value = LxIdle();
    }
    // The list waits for the periods and subjects it is read from.
    _read.value = LxWaiting.fromPrevious(_read.value);
    await loadPeriods();
    if (isClosed || key != _selectionKey) return;
    if (!_useEvaluationQuery ||
        selectedPeriodId.value == null ||
        _teacherContext.activeAssignment?.classSubjectId == null) {
      await loadClassSubjects();
    }
    if (!isClosed && key == _selectionKey) await loadEvaluations();
  }

  Future<void> loadPeriods() async {
    final context = _contextKey;
    bool stale() => isClosed || context != _contextKey;
    if (stale()) return;
    final yearId = _academicYear.selectedYearId.value;
    if (yearId == null) {
      _periods.value = const [];
      _selectedPeriodId.value = null;
      return;
    }
    try {
      final rows = sortAcademicPeriods(
        await _schoolClient().academicPeriods.list(
          academicPeriodsForYear(yearId),
        ),
      );
      if (stale()) return;
      _periods.value = rows;
      final currentId = selectedPeriodId.value;
      if (currentId == null || !rows.any((row) => row['id'] == currentId)) {
        _selectedPeriodId.value = currentAcademicPeriodId(
          rows,
          onDate: SchoolClock.of(this.scope).read(),
        );
      }
    } on Object {
      if (stale()) return;
      _periods.value = const [];
      _selectedPeriodId.value = null;
    }
  }

  Future<void> loadClassSubjects() async {
    final context = _contextKey;
    bool stale() => isClosed || context != _contextKey;
    if (stale()) return;
    final selected = _teacherContext.activeAssignment?.classSubjectId;
    final taughtIds = selected == null ? <String>{} : {selected};
    if (taughtIds.isEmpty) {
      _classSubjects.value = const [];
      return;
    }
    try {
      final client = _schoolClient();
      final classLabelById = {
        for (final assigned in _teacherContext.assignedClasses.value)
          assigned.id: assigned.label,
      };
      final rows = await client.classSubjects.list(
        entitiesByIds(taughtIds.toList()),
      );
      if (stale()) return;
      final subjectIds = rows
          .map((row) => row['subjectId'] as String?)
          .whereType<String>()
          .toSet()
          .toList();
      final subjectRows = subjectIds.isEmpty
          ? <Map<String, dynamic>>[]
          : await client.subjects.list(entitiesByIds(subjectIds));
      if (stale()) return;
      final subjectNameById = {
        for (final subject in subjectRows)
          subject['id'] as String:
              subject['name'] as String? ?? systemL10n().subjectFallback,
      };
      final options = rows.map((row) {
        final classGroupId = row['classGroupId'] as String;
        final subjectId = row['subjectId'] as String?;
        final subjectName = subjectId == null
            ? systemL10n().subjectFallback
            : subjectNameById[subjectId] ?? systemL10n().subjectFallback;
        final classLabel = classLabelById[classGroupId] ?? classGroupId;
        return ClassSubjectOption(
          id: row['id'] as String,
          classGroupId: classGroupId,
          label: '$classLabel · $subjectName',
        );
      }).toList()..sort((a, b) => a.label.compareTo(b.label));
      _classSubjects.value = options;
    } on Object {
      if (stale()) return;
      _classSubjects.value = const [];
    }
  }

  Future<void> loadEvaluations() async {
    final context = _contextKey;
    cancelTask('loadEvaluations');
    final selectedPeriod = selectedPeriodId.value;
    bool stale() =>
        isClosed ||
        context != _contextKey ||
        context != _selectionKey ||
        selectedPeriod != selectedPeriodId.value;
    if (stale()) return;
    final yearId = _academicYear.selectedYearId.value;
    final selected = _teacherContext.activeAssignment?.classSubjectId;
    final taughtSubjectIds = selected == null ? <String>{} : {selected};
    final classGroupIds = _teacherContext.visibleClassGroupIds;
    final periodId = selectedPeriodId.value;
    if (yearId == null ||
        taughtSubjectIds.isEmpty ||
        classGroupIds.isEmpty ||
        periodId == null) {
      _read.value = const LxSuccess([]);
      return;
    }

    _read.value = LxWaiting.fromPrevious(_read.value);
    await runLatestOrNull('loadEvaluations', (task) async {
      try {
        final client = _schoolClient().cancelledBy(task.cancelled);
        final classLabelById = {
          for (final assigned in _teacherContext.assignedClasses.value)
            assigned.id: assigned.label,
        };
        LiveEvaluationSummary summary(
          Map<String, dynamic> assessment,
          String classGroupId,
          String classSubjectId,
          String subjectLabel,
          int totalStudents,
          int gradedCount,
        ) {
          final assessmentId = assessment['id'] as String;
          return LiveEvaluationSummary(
            id: assessmentId,
            title: assessment['title'] as String? ?? assessmentId,
            classGroupId: classGroupId,
            classSubjectId: classSubjectId,
            periodId: periodId,
            classLabel: classLabelById[classGroupId] ?? classGroupId,
            subjectLabel: subjectLabel,
            gradedCount: gradedCount,
            totalStudents: totalStudents,
            maxScore: (assessment['maxScore'] as num?)?.toDouble() ?? 20,
            coefficient: assessment['coefficient'] as num?,
            kind: assessment['kind'] as String? ?? 'quiz',
            submitted: switch (assessment['marksStatus']) {
              final String status => status == 'submitted',
              _ => null,
            },
            date:
                assessment['startsAt'] as String? ??
                assessment['dueAt'] as String?,
          );
        }

        if (_useEvaluationQuery) {
          final id = taughtSubjectIds.single;
          // The list does not say which marks were handed in.
          final sheets = client.assessments
              .list(assessmentsForClassSubjectPeriod(id, periodId))
              .then<List<Map<String, dynamic>>>(
                (rows) => rows,
                onError: (_) => const <Map<String, dynamic>>[],
              );
          final page = await client.getTeacherEvaluationList({
            'classSubjectId': id,
            'periodId': periodId,
            'academicYearId': yearId,
          });
          final status = {
            for (final row in await sheets) row['id']: row['marksStatus'],
          };
          task.throwIfCancelled();
          if (stale()) return;
          final group = page['classGroupId'] as String;
          if (!classGroupIds.contains(group)) {
            _classSubjects.value = const [];
            _read.value = const LxSuccess([]);
            return;
          }
          final subject =
              page['subjectName'] as String? ?? systemL10n().subjectFallback;
          final label = classLabelById[group] ?? group;
          final students = page['totalStudents'] as int;
          final assessments = (page['assessments'] as List)
              .cast<Map<String, dynamic>>();
          _classSubjects.value = [
            ClassSubjectOption(
              id: id,
              classGroupId: group,
              label: '$label · $subject',
            ),
          ];
          _read.value = LxSuccess([
            for (final row in assessments)
              summary(
                {...row, 'marksStatus': status[row['id']]},
                group,
                id,
                subject,
                students,
                row['gradedCount'] as int,
              ),
          ]);
          return;
        }
        final classSubjectRows = await client.classSubjects.list(
          entitiesByIds(taughtSubjectIds.toList()),
        );
        task.throwIfCancelled();
        if (stale()) return;
        final subjectIds = classSubjectRows
            .map((row) => row['subjectId'] as String?)
            .whereType<String>()
            .toSet()
            .toList();
        final subjectRows = subjectIds.isEmpty
            ? <Map<String, dynamic>>[]
            : await client.subjects.list(entitiesByIds(subjectIds));
        task.throwIfCancelled();
        if (stale()) return;
        final subjectNameById = {
          for (final subject in subjectRows)
            subject['id'] as String:
                subject['name'] as String? ?? systemL10n().subjectFallback,
        };

        final enrollmentCountByClass = <String, int>{};
        final summaries = <LiveEvaluationSummary>[];
        for (final classSubjectRow in classSubjectRows) {
          final classSubjectId = classSubjectRow['id'] as String;
          final classGroupId = classSubjectRow['classGroupId'] as String;
          if (!classGroupIds.contains(classGroupId)) {
            continue;
          }
          final assessmentRows = await client.assessments.list(
            assessmentsForClassSubjectPeriod(classSubjectId, periodId),
          );
          task.throwIfCancelled();
          if (stale()) return;
          if (assessmentRows.isEmpty) {
            continue;
          }
          var totalStudents = enrollmentCountByClass[classGroupId];
          if (totalStudents == null) {
            final enrollmentRows = await client.enrollments.list(
              activeEnrollmentsForClass(classGroupId, academicYearId: yearId),
            );
            task.throwIfCancelled();
            if (stale()) return;
            totalStudents = enrollmentRows.length;
            enrollmentCountByClass[classGroupId] = totalStudents;
          }
          final assessmentIds = assessmentRows
              .map((row) => row['id'] as String)
              .toList();
          final allResults = await client.assessmentResults.list(
            resultsForAssessments(assessmentIds),
          );
          task.throwIfCancelled();
          if (stale()) return;
          final gradedByAssessment = <String, int>{};
          for (final result in allResults) {
            if (result['score'] == null &&
                result['designation'] != 'absent' &&
                result['designation'] != 'exempt') {
              continue;
            }
            final assessmentId = result['assessmentId'] as String?;
            if (assessmentId == null) {
              continue;
            }
            gradedByAssessment[assessmentId] =
                (gradedByAssessment[assessmentId] ?? 0) + 1;
          }
          final subjectId = classSubjectRow['subjectId'] as String?;
          final subjectLabel = subjectId == null
              ? systemL10n().subjectFallback
              : subjectNameById[subjectId] ?? systemL10n().subjectFallback;
          for (final assessment in assessmentRows) {
            final assessmentId = assessment['id'] as String;
            summaries.add(
              summary(
                assessment,
                classGroupId,
                classSubjectId,
                subjectLabel,
                totalStudents,
                gradedByAssessment[assessmentId] ?? 0,
              ),
            );
          }
        }
        if (stale()) return;
        _read.value = LxSuccess(summaries);
      } on Object catch (error, stack) {
        task.throwIfCancelled();
        if (stale()) return;
        if (_useEvaluationQuery) _classSubjects.value = const [];
        _read.value = LxError(error, stack);
      }
    }, metadata: personalTask);
  }

  void patchGradedCount(String evaluationId, int gradedCount) {
    if (_read.value is! LxSuccess) return;
    _read.value = LxSuccess([
      for (final item in evaluations.value)
        if (item.id == evaluationId)
          item.copyWith(gradedCount: gradedCount)
        else
          item,
    ]);
  }

  Future<String?> createEvaluation({
    required String classGroupId,
    required String classSubjectId,
    required String periodId,
    required String title,
    required double maxScore,
    required DateTime assessmentDate,
    DateTime? homeworkDueDate,
    String kind = 'quiz',
    double coefficient = 1,
  }) async {
    final trimmedTitle = title.trim();
    if (trimmedTitle.isEmpty) {
      return systemL10n().titleRequired;
    }
    if (maxScore <= 0) {
      return systemL10n().maxScoreMustBePositive;
    }
    try {
      final createdId = 'asm-${DateTime.now().millisecondsSinceEpoch}';
      await _schoolClient().createAssessment(
        createAssessmentPayload(
          id: createdId,
          classGroupId: classGroupId,
          classSubjectId: classSubjectId,
          periodId: periodId,
          title: trimmedTitle,
          maxScore: maxScore,
          kind: kind,
          coefficient: coefficient,
          assessmentDate: assessmentDate,
          homeworkDueDate: homeworkDueDate,
        ),
      );
      selectPeriod(periodId);
      await loadEvaluations();
      _selectedEvaluationId.value = createdId;
      return null;
    } on Object catch (error) {
      return systemL10n().couldNotCreateEvaluation('$error');
    }
  }

  Future<String?> duplicateEvaluation(LiveEvaluationSummary evaluation) async {
    try {
      final source = await _schoolClient().assessments.get(evaluation.id);
      final createdId = 'asm-${DateTime.now().millisecondsSinceEpoch}';
      await _schoolClient().createAssessment(
        createAssessmentPayload(
          id: createdId,
          classGroupId: evaluation.classGroupId,
          classSubjectId: evaluation.classSubjectId,
          periodId: evaluation.periodId,
          title: systemL10n().duplicateTitle(evaluation.title),
          maxScore: evaluation.maxScore,
          kind: source['kind'] as String? ?? 'quiz',
          assessmentDate: SchoolClock.of(scope).read(),
          coefficient: (source['coefficient'] as num?)?.toDouble() ?? 1,
        ),
      );
      await loadEvaluations();
      _selectedEvaluationId.value = createdId;
      return null;
    } on Object catch (error) {
      return systemL10n().couldNotCreateEvaluation('$error');
    }
  }
}

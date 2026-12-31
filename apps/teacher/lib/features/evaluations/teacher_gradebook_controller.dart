import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart' show ApiError;
import 'package:edaya_auth/edaya_auth.dart' show AuthClient;
import '../../di/prototype_module.dart';
import '../context/academic_year_controller.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../context/teacher_context_controller.dart';
import 'live_evaluations_controller.dart';

class TeacherGradebookController extends LevitController {
  TeacherGradebookController(
    this.teacher,
    this.evaluations,
    this.client,
    this.dependencies, {
    this.initialAssessmentId,
  });
  final String? initialAssessmentId;
  final TeacherContextController teacher;
  final LiveEvaluationsController evaluations;
  final SchoolClientFactory client;
  final LevitScope dependencies;

  /// Finding a mark sheet opened from a link: its school, year and class.
  final _opening = LxVar<LxStatus<void>>(LxIdle());
  late final assessmentError = lxComputed(
    () => _opening.value.failure(
      (_) => systemL10n().thisAssessmentIsUnavailableOrYourAccessHas,
    ),
  );
  final _read = LxVar<LxStatus<List<Map<String, dynamic>>>>(
    LxIdle(),
    isSensitive: true,
  );
  late final students = lxComputed(
    () => _read.value.valueOrNull ?? const <Map<String, dynamic>>[],
    isSensitive: true,
  );
  late final loading = lxComputed(() => _read.value.isWaiting);
  late final error = lxComputed(
    () => _read.value.failure((_) => systemL10n().couldNotLoadResultsTryAgain),
  );
  int generation = 0;
  @override
  void onInit() {
    super.onInit();

    LxWorker(
      lxComputed(
        () => (
          teacher.activeAssignmentId.value,
          evaluations.selectedPeriodId.value,
        ),
      ),
      (_) => unawaited(load()),
    );
    if (initialAssessmentId == null) {
      evaluations.changeSelectedEvaluationId(null);
      unawaited(load());
    } else if (evaluations.selectedEvaluationId.value != initialAssessmentId ||
        evaluations.evaluationById(initialAssessmentId!) == null) {
      unawaited(openAssessment(initialAssessmentId!));
    }
  }

  Future<void> openAssessment(String id) async {
    _opening.value = LxWaiting();
    try {
      final session = dependencies.find<AppSessionController>();
      final year = dependencies.find<AcademicYearController>();
      final auth = dependencies.find<AuthClient>();
      if (teacher.activeAssignment == null) {
        await initializeTeacherAuthenticatedContext(dependencies);
      }
      if (isClosed) return;
      final profiles = session.availableProfiles.value
          .where((p) => p.kind == 'teacher')
          .toList();
      // The active school wins if two schools happen to use the same record ID.
      final active = profiles
          .where(
            (p) =>
                p.schoolId == session.schoolIdHeader &&
                p.actorId == session.actorIdHeader,
          )
          .firstOrNull;
      final candidates = [?active, ...profiles.where((p) => p != active)];
      Map? assessment;
      for (final profile in candidates) {
        if (isClosed) return;
        final here = profile == active;
        final reader = here
            ? client()
            : createEdayaSchoolClient(
                auth,
                getSchoolId: () => profile.schoolId,
                getActorId: () => profile.actorId,
                getActorKind: () => 'teacher',
              );
        try {
          final data = await reader.runQuery('get-assessment-marks-review', {
            'assessmentId': id,
          });
          if (isClosed) return;
          final target = data['assessment'] as Map;
          if (!here) {
            year.clearSelection();
            final failure = await session.selectProfile(profile);
            if (failure != null) throw StateError(failure);
            await initializeTeacherAuthenticatedContext(
              dependencies,
              findEligibleSchool: false,
            );
          }
          if (isClosed) return;
          if (!teacher.assignments.value.any(
            (a) => a.classSubjectId == target['classSubjectId'],
          )) {
            continue;
          }
          assessment = target;
          break;
        } on ApiError catch (e) {
          if (e.status != 403 && e.status != 404) rethrow;
        }
      }
      if (assessment == null) throw StateError('Unavailable assessment');
      await teacher.selectAssignment(assessment['classSubjectId'] as String);
      if (isClosed) return;
      evaluations.selectPeriod(assessment['periodId'] as String);
      await evaluations.loadEvaluations();
      if (isClosed) return;
      evaluations.changeSelectedEvaluationId(id);
      _opening.value = const LxSuccess(null);
    } on Object catch (error, stack) {
      if (!isClosed) _opening.value = LxError(error, stack);
    }
  }

  Future<void> load() async {
    final request = ++generation;
    final subject = teacher.activeAssignment?.classSubjectId;
    final period = evaluations.selectedPeriodId.value;
    if (subject == null || period == null) {
      _read.value = LxIdle();
      return;
    }
    _read.value = LxWaiting();
    try {
      final data = await client().runQuery(
        'get-teacher-subject-period-summary',
        {'classSubjectId': subject, 'periodId': period},
      );
      if (isClosed || request != generation) return;
      _read.value = LxSuccess(
        withOfficialRanks(
          (data['students'] as List)
              .map((r) => (r as Map).cast<String, dynamic>())
              .toList(),
          complete: data['cohortComplete'] == true,
          averages: true,
        ),
      );
    } on Object catch (error, stack) {
      if (!isClosed && request == generation) {
        _read.value = LxError(error, stack);
      }
    }
  }
}

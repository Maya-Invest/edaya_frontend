import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_shared/edaya_shared.dart' hide PersonAvatar;
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/words.dart';
import '../../design/components/person_avatar.dart';
import '../../design/components/sheet_body.dart';
import '../../live/entity_queries.dart';
import '../context/academic_year_controller.dart';
import '../context/teacher_context_controller.dart';
import '../evaluations/period_averages.dart';
import 'live_roster_controller.dart';

/// How one pupil is doing in the teacher's own subject this period.
class PupilMarksController extends LevitController {
  PupilMarksController({
    required this.classId,
    required this.studentId,
    required this.teacher,
    required this.year,
    required this.client,
    required this.now,
  });

  final String classId, studentId;
  final TeacherContextController teacher;
  final AcademicYearController year;
  final SchoolClientFactory client;
  final DateTime Function() now;

  final _summary = LxVar<LxStatus<Map<String, dynamic>?>>(
    LxIdle(),
    isSensitive: true,
  );
  late final summary = _summary.asReadable;

  String period = '';

  /// The subject taught in this class, or null for a titulaire only.
  TeacherAssignmentOption? get subject =>
      teacher.assignments.value
          .where(
            (a) =>
                a.id == teacher.activeAssignmentId.value &&
                a.classGroupId == classId &&
                a.classSubjectId != null,
          )
          .firstOrNull ??
      teacher.assignments.value
          .where((a) => a.classGroupId == classId && a.classSubjectId != null)
          .firstOrNull;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  Future<void> load() async {
    final offering = subject?.classSubjectId;
    final yearId = year.selectedYearId.value;
    if (offering == null || yearId == null) return;
    _summary.value = LxWaiting();
    try {
      final api = client();
      final periods = sortAcademicPeriods(
        await api.academicPeriods.list(academicPeriodsForYear(yearId)),
      );
      final id = currentAcademicPeriodId(periods, onDate: now());
      if (id == null) {
        if (!isClosed) _summary.value = LxSuccess(null);
        return;
      }
      final data = await api.getTeacherSubjectPeriodSummary({
        'classSubjectId': offering,
        'periodId': id,
      });
      if (isClosed) return;
      period = academicPeriodLabel(periods.firstWhere((p) => p['id'] == id));
      _summary.value = LxSuccess(
        withOfficialRanks(
          [
            for (final row in data['students'] as List)
              (row as Map).cast<String, dynamic>(),
          ],
          complete: data['cohortComplete'] == true,
          averages: true,
        ).where((row) => row['studentId'] == studentId).firstOrNull,
      );
    } on Object catch (error, stack) {
      if (!isClosed) _summary.value = LxError(error, stack);
    }
  }
}

/// A pupil as a teacher needs them: who they are, how they are doing in the
/// subject, and how to reach the family.
class PupilPage extends LScopedView<LiveRosterController> {
  const PupilPage({super.key, required this.classId, required this.studentId});

  final String classId, studentId;

  @override
  void onConfigureScope(LevitScope scope) {
    final teacher = scope.find<TeacherContextController>();
    final year = scope.find<AcademicYearController>();
    final client = scope.find<SchoolClientFactory>();
    scope.put<LiveRosterController>(
      () => LiveRosterController(
        classGroupId: classId,
        studentId: studentId,
        academicYear: year,
        teacherContext: teacher,
        schoolClient: client,
      ),
    );
    scope.put<PupilMarksController>(
      () => PupilMarksController(
        classId: classId,
        studentId: studentId,
        teacher: teacher,
        year: year,
        client: client,
        now: () => teacher.schoolTime(SchoolClock.of(scope).read()),
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, LiveRosterController controller) {
    controller.students.value;
    final pupil = controller.selectedStudent;
    if (pupil == null) {
      return SheetBody(
        children: [
          if (controller.loading.value)
            const LinearProgressIndicator()
          else
            MobileNote(
              icon: Icons.person_off_outlined,
              text: controller.errorMessage.value.isEmpty
                  ? context.tr.studentNotFound
                  : words(
                      context,
                      'Cet élève est indisponible pour le moment.',
                      'This student is unavailable for now.',
                    ),
              action: controller.errorMessage.value.isEmpty
                  ? null
                  : context.tr.retry,
              onAction: controller.load,
            ),
        ],
      );
    }
    final marks = context.levit.find<PupilMarksController>();
    final text = Theme.of(context).textTheme;
    final query = Uri(
      queryParameters: {'class': classId, 'pupil': studentId},
    ).query;
    return SheetBody(
      children: [
        Row(
          spacing: 14,
          children: [
            ExcludeSemantics(
              child: PersonAvatar(
                initials: pupil.initials,
                photoUrl: pupil.photoUrl,
                radius: 30,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(pupil.fullName, style: text.titleLarge),
                  Text(
                    controller.classLabel,
                    style: text.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        MobileRows(
          children: [
            MobileRow(
              key: const ValueKey('pupil-write'),
              icon: Icons.edit_outlined,
              title: words(
                context,
                'Écrire à la famille',
                'Write to the family',
              ),
              onTap: () => context.push('/inbox/new?$query'),
            ),
            MobileRow(
              key: const ValueKey('pupil-incident'),
              icon: Icons.report_outlined,
              title: context.tr.reportAnIncident,
              onTap: () => context.push('/incidents/new?$query'),
            ),
          ],
        ),
        if (marks.subject case final subject?) ...[
          const SizedBox(height: 20),
          LWatch(() => _marks(context, marks, subject)),
        ],
      ],
    );
  }

  Widget _marks(
    BuildContext context,
    PupilMarksController controller,
    TeacherAssignmentOption subject,
  ) {
    final status = controller.summary.value;
    final row = status.valueOrNull;
    final results = ((row?['contributions'] as List?) ?? const []).cast<Map>();
    final average = (row?['average'] as num?)?.toDouble();
    final comment = (row?['comment'] as Map?)?['text'] as String?;
    final theme = Theme.of(context);
    return MobileSection(
      title: [
        subject.subjectLabel,
        if (controller.period.isNotEmpty) controller.period,
      ].join(' · '),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          if (status.isWaiting) const LinearProgressIndicator(),
          if (status.hasError)
            MobileNote(
              icon: Icons.cloud_off_outlined,
              text: context.tr.couldNotLoadResultsTryAgain,
              action: context.tr.retry,
              onAction: controller.load,
            ),
          if (status is LxSuccess && results.isEmpty)
            MobileNote(
              icon: Icons.grading_outlined,
              text: words(
                context,
                'Pas encore de note cette période.',
                'No marks yet this period.',
              ),
            ),
          if (average != null)
            MobileCard(
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      context.tr.periodAverage,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  GradeValue(
                    averageText(context, average, row!['grading'] as Map?),
                    row,
                    style: theme.textTheme.headlineSmall,
                  ),
                ],
              ),
            ),
          if (results.isNotEmpty)
            MobileRows(
              children: [
                for (final result in results)
                  MobileRow(
                    title: result['title'] as String,
                    below: GradeLine(result),
                  ),
              ],
            ),
          if (comment != null && comment.isNotEmpty)
            MobileNote(icon: Icons.format_quote, text: comment),
        ],
      ),
    );
  }
}

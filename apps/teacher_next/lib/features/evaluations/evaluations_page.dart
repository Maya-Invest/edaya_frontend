import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/teacher_page.dart';
import '../../app/when.dart';
import '../../app/words.dart';
import '../../design/components/action_bar.dart';
import '../../live/entity_queries.dart' show academicPeriodLabel;
import '../context/academic_year_controller.dart';
import '../context/teacher_context_controller.dart';
import 'gradebook_marks_view.dart';
import 'live_evaluations_controller.dart';
import 'live_marks_controller.dart';
import 'period_averages.dart';
import 'teacher_gradebook_controller.dart';

/// The marks of one class: its evaluations and what they add up to. With an
/// [assessmentId], the marks of that evaluation.
class EvaluationsPage extends LScopedView<TeacherGradebookController> {
  EvaluationsPage({this.assessmentId}) : super(key: ValueKey(assessmentId));

  final String? assessmentId;

  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<TeacherGradebookController>(
        () => TeacherGradebookController(
          scope.find<TeacherContextController>(),
          scope.find<LiveEvaluationsController>(),
          scope.find<SchoolClientFactory>(),
          scope,
          initialAssessmentId: assessmentId,
        ),
      );

  @override
  Widget buildView(
    BuildContext context,
    TeacherGradebookController controller,
  ) => assessmentId == null
      ? _gradebook(context, controller)
      : _marks(context, controller, assessmentId!);

  Widget _marks(
    BuildContext context,
    TeacherGradebookController controller,
    String id,
  ) {
    final failed = controller.assessmentError.value;
    if (failed.isEmpty &&
        controller.evaluations.evaluations.value.any((e) => e.id == id)) {
      return EvaluationMarksPane(key: ValueKey(id), evaluationId: id);
    }
    return TeacherPage(
      title: context.tr.marks,
      parent: '/evaluations',
      child: MobilePage(
        children: [
          if (failed.isEmpty)
            const Center(child: CircularProgressIndicator())
          else
            MobileNote(
              icon: Icons.lock_outline,
              text: failed,
              action: context.tr.workspaceEvaluations,
              onAction: () => context.replace('/evaluations'),
            ),
        ],
      ),
    );
  }

  Widget _gradebook(BuildContext context, TeacherGradebookController c) {
    final ev = c.evaluations;
    final active = c.teacher.activeAssignment;
    final periods = ev.periods.value;
    final parent = active == null
        ? '/home'
        : '/classes/${Uri.encodeComponent(active.classGroupId)}';
    if (active?.classSubjectId == null) {
      return TeacherPage(
        title: context.tr.marks,
        aboutClass: true,
        parent: parent,
        child: MobilePage(
          children: [
            if (c.teacher.isLoading.value)
              const Center(child: CircularProgressIndicator())
            else
              MobileNote(
                icon: Icons.fact_check_outlined,
                text: context.tr.noTeachingAssignmentSelected,
              ),
          ],
        ),
      );
    }
    return TeacherPage(
      title: context.tr.marks,
      aboutClass: true,
      parent: parent,
      child: Column(
        children: [
          if (periods.isNotEmpty)
            MobileWidth(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: MobileOnFrame(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: PeriodChoices(evaluations: ev),
                  ),
                ),
              ),
            ),
          Expanded(
            child: WorkspaceTabs(
              parameter: 'view',
              values: const ['evaluations', 'average'],
              labels: [
                context.tr.workspaceEvaluations,
                words(context, 'Moyennes', 'Averages'),
              ],
              children: [
                _EvaluationList(controller: c),
                PeriodAverages(controller: c),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The periods of the year on the frame, one tap each.
class PeriodChoices extends StatelessWidget {
  const PeriodChoices({super.key, required this.evaluations});

  final LiveEvaluationsController evaluations;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final periods = evaluations.periods.value;
    return MobileChoices<String>(
      values: [for (final p in periods) p['id'] as String],
      selected: evaluations.selectedPeriodId.value,
      labelOf: (id) =>
          academicPeriodLabel(periods.firstWhere((p) => p['id'] == id)),
      onSelected: evaluations.selectPeriod,
    );
  });
}

class _EvaluationList extends StatelessWidget {
  const _EvaluationList({required this.controller});

  final TeacherGradebookController controller;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final ev = controller.evaluations;
    final rows = [...ev.evaluations.value]
      ..sort((a, b) => (b.date ?? '').compareTo(a.date ?? ''));
    final open = [
      for (final e in rows)
        if (e.submitted != true) e,
    ];
    final done = [
      for (final e in rows)
        if (e.submitted == true) e,
    ];
    final error = ev.errorMessage.value;
    return Column(
      children: [
        Expanded(
          child: MobilePage(
            storageKey: PageStorageKey((
              'evaluations',
              controller.teacher.activeAssignmentId.value,
              ev.selectedPeriodId.value,
            )),
            onRefresh: ev.reload,
            children: [
              if (error.isNotEmpty)
                MobileNote(
                  icon: Icons.cloud_off_outlined,
                  text: error,
                  action: context.tr.retry,
                  onAction: ev.reload,
                )
              else if (rows.isEmpty && ev.loading.value)
                const LinearProgressIndicator()
              else if (rows.isEmpty)
                MobileNote(
                  icon: Icons.fact_check_outlined,
                  text: words(
                    context,
                    'Aucune évaluation sur cette période.',
                    'No assessment in this period.',
                  ),
                ),
              if (open.isNotEmpty)
                MobileSection(
                  title: words(context, 'À terminer', 'To finish'),
                  child: MobileRows(
                    children: [for (final e in open) _row(context, e)],
                  ),
                ),
              if (open.isNotEmpty && done.isNotEmpty)
                const SizedBox(height: 20),
              if (done.isNotEmpty)
                MobileSection(
                  title: words(context, 'Notes rendues', 'Marks submitted'),
                  child: MobileRows(
                    children: [for (final e in done) _row(context, e)],
                  ),
                ),
            ],
          ),
        ),
        ActionBar(
          child: FilledButton.icon(
            key: const ValueKey('new-evaluation'),
            onPressed: ev.selectedPeriodId.value == null
                ? null
                : () async {
                    await context.push('/evaluations/create');
                    if (!controller.isClosed) await controller.load();
                  },
            icon: const Icon(Icons.add),
            label: Text(context.tr.workspaceNewEvaluation),
          ),
        ),
      ],
    );
  });

  Widget _row(BuildContext context, LiveEvaluationSummary e) {
    final finished = e.submitted == true;
    return MobileRow(
      key: ValueKey('evaluation-${e.id}'),
      icon: finished ? Icons.task_alt : Icons.edit_note,
      iconColor: finished ? MobileColors.of(context).ok : null,
      title: e.title,
      subtitle: evaluationFacts(context, e, controller.teacher.schoolTime),
      below: finished || e.totalStudents == 0
          ? null
          : e.needsMarks
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 6,
              children: [
                Text(
                  words(
                    context,
                    '${e.gradedCount} sur ${e.totalStudents} notés',
                    '${e.gradedCount} of ${e.totalStudents} marked',
                  ),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                MobileBar(value: e.gradedCount / e.totalStudents),
              ],
            )
          : e.submitted == null
          ? null
          : Align(
              alignment: AlignmentDirectional.centerStart,
              child: MobileStatus(
                tone: MobileTone.warning,
                icon: Icons.outbox_outlined,
                label: words(
                  context,
                  'Tout est noté, à soumettre',
                  'All marked, to submit',
                ),
              ),
            ),
      onTap: () async {
        controller.evaluations.changeSelectedEvaluationId(e.id);
        await context.push(
          Uri(
            path: '/evaluations',
            queryParameters: {'assessment': e.id},
          ).toString(),
        );
        if (controller.isClosed) return;
        await controller.evaluations.loadEvaluations();
        await controller.load();
      },
    );
  }
}

String evaluationKindLabel(BuildContext context, String kind) => switch (kind) {
  'quiz' => context.tr.evaluationKindQuiz,
  'homework' => context.tr.evaluationKindHomework,
  'project' => context.tr.evaluationKindProject,
  'other' => context.tr.evaluationKindOther,
  _ => words(context, 'Évaluation', 'Assessment'),
};

/// Its kind, its day, out of how much and how much it counts.
String evaluationFacts(
  BuildContext context,
  LiveEvaluationSummary e,
  DateTime Function(DateTime) schoolTime, {
  bool scale = true,
}) => [
  evaluationKindLabel(context, e.kind),
  if (DateTime.tryParse(e.date ?? '') case final date?)
    dayText(context, schoolTime(date)),
  if (scale)
    words(
      context,
      'sur ${formatGradeNumber(e.maxScore)}',
      'out of ${formatGradeNumber(e.maxScore)}',
    ),
  if (e.coefficient case final num c when c != 1)
    words(context, 'coef. ${formatGradeNumber(c)}', '×${formatGradeNumber(c)}'),
].join(' · ');

class EvaluationMarksPane extends LScopedView<LiveMarksController> {
  const EvaluationMarksPane({super.key, required this.evaluationId});

  final String evaluationId;

  @override
  void onConfigureScope(LevitScope scope) => scope.put<LiveMarksController>(
    () => LiveMarksController(
      evaluationId: evaluationId,
      evaluations: scope.find<LiveEvaluationsController>(),
      academicYear: scope.find<AcademicYearController>(),
      teacherContext: scope.find<TeacherContextController>(),
      schoolClient: scope.find<SchoolClientFactory>(),
      outboxStore: scope.find<TeacherOutboxStore>(),
      outboxContext: () => teacherOutboxContextForSession(
        session: scope.find<AppSessionController>(),
        academicYearId: scope
            .find<AcademicYearController>()
            .selectedYearId
            .value,
      ),
    ),
  );

  @override
  Widget buildView(BuildContext context, LiveMarksController controller) =>
      GradebookMarksView(controller: controller);
}

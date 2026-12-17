import '../../design/workspace_layout.dart';
import '../../live/entity_queries.dart' show academicPeriodLabel;
import '../../app/workspace_navigation.dart';
import 'teacher_gradebook_page.dart';
import 'package:edaya_shared/edaya_shared.dart' hide PersonAvatar;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/formatters.dart';
import '../../design/colors.dart';
import '../../design/components/components.dart';
import '../../design/spacing.dart';
import '../../live/runtime.dart';
import '../../mock/mock_store.dart';
import '../context/academic_year_controller.dart';
import '../context/store_bound_controller.dart';
import '../context/teacher_context_controller.dart';
import '../report_cards/live_report_cards_controller.dart';
import '../report_cards/report_card_comment_logic.dart';
import 'live_evaluations_controller.dart';
import 'live_marks_controller.dart';
import 'marks_corrections_panel.dart';

class EvaluationsPage extends StatelessWidget {
  const EvaluationsPage({super.key, this.assessmentId});
  final String? assessmentId;

  @override
  Widget build(BuildContext context) {
    if (prototypeIsLive(context)) {
      final id = assessmentId;
      return TeacherGradebookPage(key: ValueKey(id), initialAssessmentId: id);
    }
    return const _MockEvaluationsPage();
  }
}

class _MockEvaluationsPage extends LScopedView<StoreBoundController> {
  const _MockEvaluationsPage();

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<StoreBoundController>(
      () => StoreBoundController(scope.find<MockStore>()),
    );
  }

  @override
  Widget buildView(BuildContext context, StoreBoundController controller) {
    controller.storeTick.value;
    final store = controller.store;

    return AdaptiveContent(
      child: ListView(
        padding: const EdgeInsets.all(PrototypeSpacing.md),
        children: [
          SectionHeader(title: context.tr.assessmentWorkspace),
          const SizedBox(height: PrototypeSpacing.sm),
          for (final e in store.evaluations) ...[
            ListRow(
              title: e.title,
              subtitle: context.tr.gradedLabel(
                e.classLabel,
                e.period,
                e.gradedCount,
                e.totalCount,
              ),
              badge: e.needsMarks
                  ? context.tr.notRecorded
                  : context.tr.complete,
              badgeTone: e.needsMarks
                  ? SemanticTone.warning
                  : SemanticTone.info,
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.go('/evaluations/${e.id}/marks'),
            ),
            const SizedBox(height: PrototypeSpacing.xs),
          ],
          const SizedBox(height: PrototypeSpacing.xl),
          SectionHeader(title: context.tr.teacherTaskFamilyFeedback),
          const SizedBox(height: PrototypeSpacing.sm),
          ListRow(
            title: context.tr.campaignsAndArchives,
            subtitle: context.tr.newFeedbackFromHomePastFeedbackHere,
            leading: Icon(
              Icons.campaign_outlined,
              color: Theme.of(context).colorScheme.primary,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go('/evaluations/avis'),
          ),
          const SizedBox(height: PrototypeSpacing.xl),
          SectionHeader(title: context.tr.navReportCards),
          const SizedBox(height: PrototypeSpacing.sm),
          for (final rc in store.reportCardClasses) ...[
            ListRow(
              title: '${rc.classLabel} · ${rc.period}',
              subtitle: context.tr.pendingCommentCount(rc.pendingComments),
              leading: Icon(
                Icons.description_outlined,
                color: Theme.of(context).colorScheme.primary,
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.go(
                '/evaluations/report-cards/${rc.classId}/${rc.periodId}',
              ),
            ),
            const SizedBox(height: PrototypeSpacing.xs),
          ],
        ],
      ),
    );
  }
}

class MarksEntryPage extends StatelessWidget {
  const MarksEntryPage({super.key, required this.evaluationId});

  final String evaluationId;

  @override
  Widget build(BuildContext context) {
    if (prototypeIsLive(context)) {
      return _LiveMarksEntryPage(evaluationId: evaluationId);
    }
    return _MockMarksEntryPage(evaluationId: evaluationId);
  }
}

class _MockMarksEntryPage extends LScopedView<StoreBoundController> {
  const _MockMarksEntryPage({required this.evaluationId});

  final String evaluationId;

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<StoreBoundController>(
      () => StoreBoundController(scope.find<MockStore>()),
    );
  }

  @override
  Widget buildView(BuildContext context, StoreBoundController controller) {
    controller.storeTick.value;
    final store = controller.store;
    final evaluation = store.evaluationById(evaluationId);
    if (evaluation == null) {
      return PrototypeDetailScaffold(
        title: context.tr.marks,
        body: EmptyState(title: context.tr.assessmentNotFound),
      );
    }

    final marks = store.marksFor(evaluationId);

    return PrototypeDetailScaffold(
      title: evaluation.title,
      fallbackRoute: '/evaluations',
      body: ListView(
        padding: const EdgeInsets.all(PrototypeSpacing.md),
        children: [
          Text(
            '${evaluation.classLabel} · max ${formatGradeNumber(evaluation.maxScore)} · coeff ${formatGradeNumber(evaluation.coefficient)}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          Text(context.tr.due(formatDate(evaluation.dueDate))),
          const SizedBox(height: PrototypeSpacing.md),
          for (final mark in marks) ...[
            Builder(
              builder: (context) {
                final student = store.studentById(mark.studentId);
                if (student == null) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(bottom: PrototypeSpacing.xs),
                  child: SurfaceCard(
                    child: Row(
                      children: [
                        PersonAvatar(initials: student.initials, radius: 18),
                        const SizedBox(width: PrototypeSpacing.sm),
                        Expanded(child: Text(student.fullName)),
                        SizedBox(
                          width: 72,
                          child: TextFormField(
                            initialValue: mark.score?.toString() ?? '',
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              isDense: true,
                              border: OutlineInputBorder(),
                              hintText: '—',
                            ),
                            onChanged: (value) {
                              final parsed = double.tryParse(
                                value.replaceAll(',', '.'),
                              );
                              store.setMark(evaluationId, student.id, parsed);
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

class ReportCardRosterPage extends StatelessWidget {
  const ReportCardRosterPage({
    super.key,
    required this.classId,
    required this.periodId,
  });

  final String classId;
  final String periodId;

  @override
  Widget build(BuildContext context) {
    if (prototypeIsLive(context)) {
      return _LiveReportCardRosterPage(
        key: ValueKey((classId, periodId)),
        classId: classId,
        periodId: periodId,
      );
    }
    return _MockReportCardRosterPage(classId: classId, periodId: periodId);
  }
}

class _MockReportCardRosterPage extends LScopedView<StoreBoundController> {
  const _MockReportCardRosterPage({
    required this.classId,
    required this.periodId,
  });

  final String classId;
  final String periodId;

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<StoreBoundController>(
      () => StoreBoundController(scope.find<MockStore>()),
    );
  }

  @override
  Widget buildView(BuildContext context, StoreBoundController controller) {
    controller.storeTick.value;
    final store = controller.store;
    final roster = store.rosterFor(classId, periodId);
    final label =
        store.reportCardClasses
            .where((c) => c.classId == classId && c.periodId == periodId)
            .firstOrNull
            ?.classLabel ??
        classId;

    return PrototypeDetailScaffold(
      title: context.tr.reportCardLabel(label),
      fallbackRoute: '/evaluations',
      body: ListView.separated(
        padding: const EdgeInsets.all(PrototypeSpacing.md),
        itemCount: roster.length,
        separatorBuilder: (_, _) => const SizedBox(height: PrototypeSpacing.xs),
        itemBuilder: (context, i) {
          final row = roster[i];
          final pending = !row.hasHomeroomComment && !row.hasSubjectComment;
          return ListRow(
            title: row.studentName,
            subtitle: context.tr.avgRank(
              formatGradeNumber(row.average, precision: 2),
              row.rank,
            ),
            badge: pending ? context.tr.comment : 'OK',
            badgeTone: pending ? SemanticTone.warning : SemanticTone.info,
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go(
              '/evaluations/report-cards/$classId/$periodId/${row.id}',
            ),
          );
        },
      ),
    );
  }
}

class ReportCardCommentPage extends StatelessWidget {
  const ReportCardCommentPage({
    super.key,
    required this.classId,
    required this.periodId,
    required this.rosterId,
    this.subjectId,
  });

  final String classId;
  final String periodId;
  final String rosterId;
  final String? subjectId;

  @override
  Widget build(BuildContext context) {
    if (prototypeIsLive(context)) {
      return _LiveReportCardCommentPage(
        key: ValueKey((classId, periodId, rosterId, subjectId)),
        classId: classId,
        periodId: periodId,
        studentId: rosterId,
        subjectId: subjectId,
      );
    }
    return _MockReportCardCommentPage(
      classId: classId,
      periodId: periodId,
      rosterId: rosterId,
    );
  }
}

class _MockReportCardCommentPage extends LScopedView<StoreBoundController> {
  const _MockReportCardCommentPage({
    required this.classId,
    required this.periodId,
    required this.rosterId,
  });

  final String classId;
  final String periodId;
  final String rosterId;

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<StoreBoundController>(
      () => StoreBoundController(scope.find<MockStore>()),
    );
  }

  @override
  Widget buildView(BuildContext context, StoreBoundController controller) {
    controller.storeTick.value;
    final row = controller.store.reportCardStudentById(rosterId);
    if (row == null) {
      return PrototypeDetailScaffold(
        title: context.tr.comment,
        body: EmptyState(title: context.tr.studentNotFound),
      );
    }

    return _CommentForm(
      classId: classId,
      periodId: periodId,
      row: row,
      onSave: (homeroom, subject) {
        controller.store.saveComment(
          rosterId: rosterId,
          homeroomComment: homeroom,
          subjectComment: subject,
        );
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.tr.commentSaved)));
      },
    );
  }
}

class _CommentForm extends StatefulWidget {
  const _CommentForm({
    required this.classId,
    required this.periodId,
    required this.row,
    required this.onSave,
  });

  final String classId;
  final String periodId;
  final MockReportCardStudent row;
  final void Function(String homeroom, String subject) onSave;

  @override
  State<_CommentForm> createState() => _CommentFormState();
}

class _CommentFormState extends State<_CommentForm> {
  late final TextEditingController _homeroom;
  late final TextEditingController _subject;

  @override
  void initState() {
    super.initState();
    _homeroom = TextEditingController(text: widget.row.homeroomComment);
    _subject = TextEditingController(text: widget.row.subjectComment);
  }

  @override
  void dispose() {
    _homeroom.dispose();
    _subject.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PrototypeDetailScaffold(
      title: widget.row.studentName,
      fallbackRoute:
          '/evaluations/report-cards/${widget.classId}/${widget.periodId}',
      body: ListView(
        padding: const EdgeInsets.all(PrototypeSpacing.md),
        children: [
          Text(
            context.tr.averageRank(
              formatGradeNumber(widget.row.average, precision: 2),
              widget.row.rank,
            ),
          ),
          const SizedBox(height: PrototypeSpacing.sm),
          TextField(
            controller: _homeroom,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: context.tr.homeroomTeacherComment,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: PrototypeSpacing.sm),
          TextField(
            controller: _subject,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: context.tr.subjectCommentLabel,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: PrototypeSpacing.sm),
          FilledButton(
            onPressed: () => widget.onSave(_homeroom.text, _subject.text),
            child: Text(context.tr.save),
          ),
        ],
      ),
    );
  }
}

class _LiveMarksEntryPage extends LScopedView<LiveMarksController> {
  const _LiveMarksEntryPage({required this.evaluationId});

  final String evaluationId;

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<LiveMarksController>(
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
  }

  @override
  Widget buildView(BuildContext context, LiveMarksController controller) {
    controller.evaluation.value;
    controller.students.value;
    controller.ungradedOnly.value;
    controller.errorMessage.value;
    controller.saveMessage.value;
    final evaluation = controller.evaluation.value;
    if (evaluation == null) {
      return PrototypeDetailScaffold(
        title: context.tr.marks,
        body: EmptyState(
          title: context.tr.assessmentNotFound,
          message: controller.errorMessage.value,
        ),
      );
    }
    final rows = controller.visibleStudents;
    return PopScope(
      canPop:
          !controller.writing.value &&
          !controller.submitting.value &&
          controller.pendingScoreInputs.value.isEmpty,
      onPopInvokedWithResult: (popped, _) async {
        if (popped || controller.writing.value || controller.submitting.value) {
          return;
        }
        if (!await confirmWorkspaceDiscard(context) || !context.mounted) {
          return;
        }
        controller.discardScoreInputs();
        await WidgetsBinding.instance.endOfFrame;
        if (context.mounted && ModalRoute.of(context)?.isCurrent == true) {
          await closeWorkspaceSheet(context);
        }
      },
      child: PrototypeDetailScaffold(
        title: evaluation.title,
        fallbackRoute: '/evaluations',
        body: ListView(
          padding: const EdgeInsets.all(PrototypeSpacing.md),
          children: [
            Text(
              '${evaluation.classLabel} · ${evaluation.subjectLabel} · max ${formatGradeNumber(evaluation.maxScore)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            Text(
              controller.marksStatus.value == 'submitted'
                  ? context.tr.marksOfficial
                  : context.tr.reportCardStatusDraft,
            ),
            if (controller.marksStatus.value == 'submitted')
              MarksCorrectionsPanel(controller: controller),
            if (controller.marksStatus.value == 'draft') ...[
              Text(context.tr.confirmEachMarkWithEnterOrNext),
              FilledButton(
                onPressed:
                    !controller.writing.value &&
                        controller.pendingScoreInputs.value.isEmpty &&
                        controller.students.value.isNotEmpty &&
                        controller.students.value.every(
                          (r) =>
                              r.score != null ||
                              ['absent', 'exempt'].contains(r.designation),
                        )
                    ? controller.submitMarks
                    : null,
                child: Text(context.tr.gradebookSubmit),
              ),
            ],
            if (controller.saveMessage.value.isNotEmpty)
              Text(controller.saveMessage.value),
            if (controller.marksStatus.value == 'draft') ...[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(context.tr.ungradedOnlyFilter),
                value: controller.ungradedOnly.value,
                onChanged: (value) => controller.changeUngradedOnly(value),
              ),
              Wrap(
                spacing: PrototypeSpacing.sm,
                children: [
                  OutlinedButton(
                    onPressed: () =>
                        controller.fillUngraded(evaluation.maxScore),
                    child: Text(context.tr.fillWithMaximumScore),
                  ),
                  OutlinedButton(
                    onPressed: controller.clearUnlocked,
                    child: Text(context.tr.teacherSignatureClear),
                  ),
                ],
              ),
              const SizedBox(height: PrototypeSpacing.md),
              for (final mark in rows) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: PrototypeSpacing.xs),
                  child: SurfaceCard(
                    child: Row(
                      children: [
                        PersonAvatar(
                          initials: mark.initials,
                          photoUrl: mark.photoUrl,
                          radius: 18,
                        ),
                        const SizedBox(width: PrototypeSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                mark.published
                                    ? '${mark.fullName} · ${context.tr.marksPublishedLock}'
                                    : mark.fullName,
                              ),
                              if (mark.score == null &&
                                  ![
                                    'absent',
                                    'exempt',
                                  ].contains(mark.designation))
                                Text(
                                  context.tr.gradebookMissing,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                            ],
                          ),
                        ),
                        PopupMenuButton<String>(
                          enabled:
                              !mark.marksLocked && !controller.submitting.value,
                          tooltip: context.tr.marksDesignation,
                          onSelected: (value) => controller.saveScore(
                            mark.studentId,
                            null,
                            designation: value,
                          ),
                          itemBuilder: (_) => [
                            PopupMenuItem(
                              value: 'absent',
                              child: Text(context.tr.marksAbsent),
                            ),
                            PopupMenuItem(
                              value: 'exempt',
                              child: Text(context.tr.marksExempt),
                            ),
                          ],
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(
                              mark.designation == 'absent'
                                  ? context.tr.marksAbsent
                                  : mark.designation == 'exempt'
                                  ? context.tr.marksExempt
                                  : '⋮',
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 72,
                          child: TextFormField(
                            key: ValueKey('${mark.studentId}-${mark.score}'),
                            initialValue:
                                controller.pendingScoreInputs.value[mark
                                    .studentId] ??
                                mark.score?.toString() ??
                                '',
                            enabled:
                                !mark.marksLocked &&
                                !controller.submitting.value,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            textInputAction: TextInputAction.next,
                            decoration: InputDecoration(
                              isDense: true,
                              border: const OutlineInputBorder(),
                              hintText: '—',
                              helperText: mark.mentionCode,
                            ),
                            onChanged: (value) => controller.trackScoreInput(
                              mark.studentId,
                              value,
                            ),
                            onFieldSubmitted: (value) {
                              controller.saveScoreText(mark.studentId, value);
                            },
                            onEditingComplete: () {},
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class EvaluationCreatePage extends LView<LiveEvaluationsController> {
  const EvaluationCreatePage({super.key, this.source});
  final Map<String, dynamic>? source;

  @override
  Widget buildView(BuildContext context, LiveEvaluationsController controller) {
    return _EvaluationCreateForm(source: source);
  }
}

class _EvaluationCreateForm extends StatefulWidget {
  const _EvaluationCreateForm({this.source});
  final Map<String, dynamic>? source;

  @override
  State<_EvaluationCreateForm> createState() => _EvaluationCreateFormState();
}

class _EvaluationCreateFormDraft {
  _EvaluationCreateFormDraft(this.date);
  String kind = 'quiz';
  String? classSubjectId;
  DateTime date;
  DateTime? dueDate;
  String? error;
  bool saving = false;
  bool dirty = false;
  bool confirming = false;
}

class _EvaluationCreateFormState
    extends
        ScopedEditorState<_EvaluationCreateForm, _EvaluationCreateFormDraft> {
  @override
  _EvaluationCreateFormDraft createDraft() =>
      _EvaluationCreateFormDraft(SchoolClock.of(LScope.of(context)).read());

  final _title = TextEditingController();
  final _maxScore = TextEditingController(text: '20');

  @override
  void initState() {
    super.initState();
    if (widget.source case final source?) {
      _title.text = systemL10n().duplicateTitle(source['title'].toString());
      _maxScore.text = formatGradeNumber(source['maxScore'] as num? ?? 20);
      draft.kind = source['kind'] as String? ?? 'quiz';
      draft.classSubjectId = source['classSubjectId'] as String?;
      final due = DateTime.tryParse('${source['dueAt']}');
      if (draft.kind == 'homework') {
        draft.dueDate = due != null && due.isAfter(draft.date)
            ? due
            : draft.date;
      }
    }
    _title.addListener(_changed);
    _maxScore.addListener(_changed);
  }

  void _changed() {
    if (mounted && editor.isCurrent) editor.edit((draft) => draft.dirty = true);
  }

  Future<void> _close(bool popped) async {
    if (popped || draft.saving || draft.confirming) return;
    draft.confirming = true;
    final discard = await confirmWorkspaceDiscard(context);
    if (!mounted || !editor.isCurrent) return;
    draft.confirming = false;
    if (!discard) return;
    editor.edit((draft) => draft.dirty = false);
    await WidgetsBinding.instance.endOfFrame;
    if ((mounted && editor.isCurrent) &&
        ModalRoute.of(context)?.isCurrent == true) {
      closeWorkspaceSheet(context);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _maxScore.dispose();
    super.dispose();
  }

  @override
  Widget buildEditor(BuildContext context) {
    final controller = context.levit.find<LiveEvaluationsController>();
    return LWatch(() {
      controller.classSubjects.value;
      controller.periods.value;
      controller.selectedPeriodId.value;
      final subjects = controller.classSubjects.value;
      draft.classSubjectId ??= subjects.isEmpty ? null : subjects.first.id;
      return PopScope(
        canPop: !draft.dirty && !draft.saving,
        onPopInvokedWithResult: (popped, _) => _close(popped),
        child: PrototypeDetailScaffold(
          title: context.tr.newAssessment,
          fallbackRoute: '/evaluations',
          body: ListView(
            padding: const EdgeInsets.all(PrototypeSpacing.md),
            children: [
              Text(
                context.tr.period(
                  controller.periods.value
                          .where(
                            (p) => p['id'] == controller.selectedPeriodId.value,
                          )
                          .map(academicPeriodLabel)
                          .firstOrNull ??
                      '—',
                ),
              ),
              const SizedBox(height: PrototypeSpacing.sm),
              DropdownButtonFormField<String>(
                initialValue: draft.classSubjectId,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: context.tr.classSubjectLabel,
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final subject in subjects)
                    DropdownMenuItem(
                      value: subject.id,
                      child: Text(
                        subject.label,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) => editor.edit((draft) {
                  draft.classSubjectId = value;
                  draft.dirty = true;
                }),
              ),
              const SizedBox(height: PrototypeSpacing.sm),
              TextField(
                controller: _title,
                decoration: InputDecoration(
                  labelText: context.tr.titleLabel,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: PrototypeSpacing.sm),
              DropdownButtonFormField<String>(
                initialValue: draft.kind,
                decoration: InputDecoration(
                  labelText: context.tr.paymentKind,
                  border: OutlineInputBorder(),
                ),
                items: [
                  DropdownMenuItem(
                    value: 'quiz',
                    child: Text(context.tr.evaluationKindQuiz),
                  ),
                  DropdownMenuItem(
                    value: 'homework',
                    child: Text(context.tr.evaluationKindHomework),
                  ),
                  DropdownMenuItem(
                    value: 'project',
                    child: Text(context.tr.evaluationKindProject),
                  ),
                  DropdownMenuItem(
                    value: 'other',
                    child: Text(context.tr.paymentMethodOther),
                  ),
                  if (![
                    'quiz',
                    'homework',
                    'project',
                    'other',
                  ].contains(draft.kind))
                    DropdownMenuItem(
                      value: draft.kind,
                      child: Text(draft.kind),
                    ),
                ],
                onChanged: (value) => editor.edit((draft) {
                  draft.kind = value ?? 'quiz';
                  draft.dirty = true;
                }),
              ),
              const SizedBox(height: PrototypeSpacing.sm),
              TextField(
                controller: _maxScore,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: context.tr.maximumScore,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: PrototypeSpacing.sm),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '${context.tr.date} · ${context.formatShortDate(draft.date)}',
                ),
                trailing: const Icon(Icons.event),
                onTap: () async {
                  final picked = await showWorkspaceDatePicker(
                    context: context,
                    initialDate: draft.date,
                    firstDate: DateTime(2018),
                    lastDate: DateTime(2030),
                  );
                  if (picked != null) {
                    editor.edit((draft) {
                      draft.date = picked;
                      draft.dirty = true;
                    });
                  }
                },
              ),
              if (draft.kind == 'homework')
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    draft.dueDate == null
                        ? context.tr.dueDateRequired
                        : context.tr.dueDate(
                            context.formatShortDate(draft.dueDate!),
                          ),
                  ),
                  trailing: const Icon(Icons.event),
                  onTap: () async {
                    final picked = await showWorkspaceDatePicker(
                      context: context,
                      initialDate: draft.dueDate ?? draft.date,
                      firstDate: DateTime(2018),
                      lastDate: DateTime(2030),
                    );
                    if (picked != null) {
                      editor.edit((draft) {
                        draft.dueDate = picked;
                        draft.dirty = true;
                      });
                    }
                  },
                ),
              if (draft.error != null) Text(draft.error!),
              const SizedBox(height: PrototypeSpacing.sm),
              FilledButton(
                onPressed: draft.saving
                    ? null
                    : () async {
                        final subject = subjects
                            .where((item) => item.id == draft.classSubjectId)
                            .firstOrNull;
                        final periodId = controller.selectedPeriodId.value;
                        if (subject == null || periodId == null) {
                          editor.edit(
                            (draft) =>
                                draft.error = context.tr.selectAClassAndAPeriod,
                          );
                          return;
                        }
                        if (draft.kind == 'homework' && draft.dueDate == null) {
                          editor.edit(
                            (draft) => draft.error = context.tr.dueDateRequired,
                          );
                          return;
                        }
                        editor.edit((draft) {
                          draft.saving = true;
                          draft.error = null;
                        });
                        final error = await controller.createEvaluation(
                          classGroupId: subject.classGroupId,
                          classSubjectId: subject.id,
                          periodId: periodId,
                          title: _title.text,
                          maxScore:
                              double.tryParse(
                                _maxScore.text.trim().replaceAll(',', '.'),
                              ) ??
                              0,
                          assessmentDate: draft.date,
                          homeworkDueDate: draft.dueDate,
                          kind: draft.kind,
                          coefficient:
                              (widget.source?['coefficient'] as num?)
                                  ?.toDouble() ??
                              1,
                        );
                        if (!context.mounted) return;
                        editor.edit((draft) {
                          draft.saving = false;
                          draft.error = error;
                          if (error == null) draft.dirty = false;
                        });
                        if (error == null) {
                          await WidgetsBinding.instance.endOfFrame;
                          if (context.mounted) {
                            final router = GoRouter.of(context);
                            final id = controller.selectedEvaluationId.value;
                            await closeWorkspaceSheet(context);
                            if (id != null) {
                              router.replace('/evaluations?assessment=$id');
                            }
                          }
                        }
                      },
                child: Text(context.tr.create),
              ),
            ],
          ),
        ),
      );
    });
  }
}

class _LiveReportCardRosterPage
    extends LScopedView<LiveReportCardRosterController> {
  const _LiveReportCardRosterPage({
    super.key,
    required this.classId,
    required this.periodId,
  });

  final String classId;
  final String periodId;

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<LiveReportCardRosterController>(
      () => LiveReportCardRosterController(
        classGroupId: classId,
        periodId: periodId,
        teacherContext: scope.find<TeacherContextController>(),
        academicYear: scope.find<AcademicYearController>(),
        schoolClient: scope.find<SchoolClientFactory>(),
      ),
    );
  }

  @override
  Widget buildView(
    BuildContext context,
    LiveReportCardRosterController controller,
  ) {
    final rows = controller.students.value;
    final loading = controller.loading.value;
    final error = controller.errorMessage.value;
    final more = controller.nextCursor.value != null;
    if (rows.isEmpty && loading)
      return const Center(child: CircularProgressIndicator());
    if (rows.isEmpty && error.isNotEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(error),
            TextButton(
              onPressed: controller.load,
              child: Text(context.tr.retry),
            ),
          ],
        ),
      );
    }
    return rows.isEmpty
        ? EmptyState(title: context.tr.noStudents)
        : ListView.separated(
            padding: const EdgeInsets.all(PrototypeSpacing.md),
            itemCount: rows.length + 1 + (more || error.isNotEmpty ? 1 : 0),
            separatorBuilder: (_, _) =>
                const SizedBox(height: PrototypeSpacing.xs),
            itemBuilder: (context, i) {
              if (i == 0) {
                return ComparisonHeading([
                  context.tr.student,
                  context.tr.reportCard,
                  context.tr.gradebookResult,
                  context.tr.generalComment,
                ]);
              }
              if (i > rows.length) {
                return Column(
                  children: [
                    if (error.isNotEmpty) Text(error),
                    TextButton(
                      onPressed: loading
                          ? null
                          : () => controller.load(more: more),
                      child: Text(
                        error.isNotEmpty
                            ? context.tr.retry
                            : context.tr.showMore,
                      ),
                    ),
                  ],
                );
              }
              final row = rows[i - 1];
              Future<void> open() async {
                await context.push(
                  '/report-cards/$classId/$periodId/${row.studentId}',
                );
                if (!controller.isClosed) await controller.load();
              }

              final grade = GradeValue(row.averageLabel, {
                'grading': row.grading,
                'rank': row.rank,
                'classSize': row.classSize,
              }, allowHistoricalOverallRank: true);
              return LayoutBuilder(
                builder: (context, box) {
                  if (useComparisonRows(context, box.maxWidth)) {
                    return ComparisonRow(
                      cellWidgets: {if (row.hasReportCard) 2: grade},
                      cells: [
                        row.studentName,
                        row.hasReportCard
                            ? context.tr.reportCardPrepared
                            : context.tr.reportCardNotGenerated,
                        row.hasReportCard ? row.averageLabel : '—',
                        row.hasReportCard
                            ? (row.hasComment
                                  ? context.tr.commentEntered
                                  : context.tr.gradebookMissing)
                            : '—',
                      ],
                      onTap: row.hasReportCard ? open : null,
                    );
                  }
                  return ListTile(
                    title: Text(row.studentName),
                    subtitle: row.hasReportCard
                        ? grade
                        : Text(context.tr.reportCardNotGenerated),
                    trailing: row.hasReportCard
                        ? Text(row.hasComment ? 'OK' : context.tr.comment)
                        : null,
                    onTap: row.hasReportCard ? open : null,
                  );
                },
              );
            },
          );
  }
}

class _LiveReportCardCommentPage
    extends LScopedView<LiveReportCardCommentController> {
  const _LiveReportCardCommentPage({
    super.key,
    required this.classId,
    required this.periodId,
    required this.studentId,
    this.subjectId,
  });

  final String classId;
  final String periodId;
  final String studentId;
  final String? subjectId;

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<LiveReportCardCommentController>(
      () => LiveReportCardCommentController(
        classGroupId: classId,
        periodId: periodId,
        studentId: studentId,
        subjectId: subjectId,
        homeroomOnly: subjectId == null,
        teacherContext: scope.find<TeacherContextController>(),
        session: scope.find<AppSessionController>(),
        schoolClient: scope.find<SchoolClientFactory>(),
        outboxStore: scope.find<TeacherOutboxStore>(),
      ),
    );
  }

  @override
  Widget buildView(
    BuildContext context,
    LiveReportCardCommentController controller,
  ) {
    controller.fields.value;
    controller.studentName.value;
    controller.errorMessage.value;
    controller.saveMessage.value;
    controller.isReadOnly.value;
    final fields = controller.fields.value;
    if (fields.isEmpty) {
      return PrototypeDetailScaffold(
        title: context.tr.comment,
        fallbackRoute: '/evaluations/report-cards/$classId/$periodId',
        body: EmptyState(
          title: context.tr.comment,
          message: controller.errorMessage.value.isEmpty
              ? context.tr.noEditableFields
              : controller.errorMessage.value,
        ),
      );
    }
    return _LiveCommentForm(
      classId: classId,
      periodId: periodId,
      report: subjectId == null ? controller.report : null,
      studentName: controller.studentName.value,
      fields: fields,
      readOnly: controller.isReadOnly.value,
      correctionRequired: controller.correctionRequired.value,
      official: controller.publishedFields,
      proposals: controller.activeProposals,
      onDraft: controller.persistDraft,
      message: controller.saveMessage.value,
      onSave: (comments, reason) =>
          controller.save(comments, correctionReason: reason),
    );
  }
}

class _LiveCommentForm extends StatefulWidget {
  const _LiveCommentForm({
    required this.classId,
    required this.periodId,
    required this.studentName,
    required this.fields,
    required this.readOnly,
    required this.official,
    required this.proposals,
    required this.onDraft,
    this.correctionRequired = false,
    required this.message,
    required this.onSave,
    this.report,
  });

  final String classId;
  final String periodId;
  final Map<String, dynamic>? report;
  final String studentName;
  final List<ReportCardCommentField> fields;
  final bool readOnly;
  final Map<String, String> official;
  final Map<String, ({String text, String status})> proposals;
  final Future<void> Function(Map<String, String>) onDraft;
  final bool correctionRequired;
  final String message;
  final Future<bool> Function(Map<String, String>, String?) onSave;

  @override
  State<_LiveCommentForm> createState() => _LiveCommentFormState();
}

class _LiveCommentFormState
    extends ScopedEditorState<_LiveCommentForm, String> {
  @override
  String createDraft() => '';
  final _reason = TextEditingController();
  late final Map<String, TextEditingController> _controllers;

  @override
  void initState() {
    super.initState();
    _controllers = {
      for (final field in widget.fields)
        field.sectionId: TextEditingController(text: field.initialComment),
    };
  }

  @override
  void dispose() {
    _reason.dispose();
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget buildEditor(BuildContext context) {
    return PrototypeDetailScaffold(
      title: widget.studentName,
      fallbackRoute:
          '/evaluations/report-cards/${widget.classId}/${widget.periodId}',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                Text(
                  context.levit
                          .find<LiveEvaluationsController>()
                          .periods
                          .value
                          .where((p) => p['id'] == widget.periodId)
                          .map(academicPeriodLabel)
                          .firstOrNull ??
                      widget.periodId,
                ),
                if (widget.report case final report?)
                  Text(
                    report['status'] == 'published'
                        ? context.tr.reportCardStatusPublished
                        : context.tr.reportCardStatusDraft,
                  ),
                if (widget.report?['calculationStale'] == true)
                  Text(context.tr.reportCardNeedsUpdating),
                for (final status
                    in widget.proposals.values.map((p) => p.status).toSet())
                  Text(status),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(PrototypeSpacing.md),
              children: [
                WorkspaceColumns(
                  firstFraction: 2 / 3,
                  first: [
                    if (widget.report case final report?) ...[
                      if (report['overallAverage'] is num)
                        GradeValue(
                          formatCalculatedGrade(
                            (report['overallAverage'] as num).toDouble(),
                            (report['grading'] as Map?)
                                ?.cast<String, dynamic>(),
                          ),
                          report,
                          allowHistoricalOverallRank: true,
                        ),

                      if (report['calculationStale'] == true)
                        Text(
                          context
                              .tr
                              .theseResultsReflectTheMostRecentCalculation,
                        ),
                      for (final section in _bulletinSubjectSections(
                        report['sectionResults'],
                      ))
                        GradeRecordRow(
                          title:
                              section['name'] as String? ??
                              context.tr.teachingSelectSubject,
                          result: section,
                          details: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 12,
                            children: [
                              if (section['coefficient'] is num)
                                Text(
                                  context.tr.coefficient(
                                    formatGradeNumber(
                                      section['coefficient'] as num,
                                    ),
                                  ),
                                ),
                              Text(
                                section['comment'] as String? ??
                                    context.tr.commentNeeded,
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: PrototypeSpacing.listGap),
                    ],
                  ],
                  second: [
                    for (final field in widget.fields) ...[
                      if (widget.correctionRequired)
                        Text(
                          context.tr.publishedComment(
                            widget.official[field.sectionId] ?? "",
                          ),
                        ),
                      if (widget.proposals[field.sectionId]
                          case final proposal?)
                        Text('${proposal.status} · ${proposal.text}'),
                      TextField(
                        controller: _controllers[field.sectionId],
                        enabled:
                            !widget.readOnly &&
                            !widget.proposals.values.any(
                              (p) => p.status.startsWith(context.tr.approved),
                            ),
                        onChanged: (_) => widget.onDraft({
                          for (final e in _controllers.entries)
                            e.key: e.value.text,
                        }),
                        maxLines: 3,
                        decoration: InputDecoration(
                          labelText: field.isHomeroom
                              ? context.tr.homeroomTeacherComment
                              : field.label,
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: PrototypeSpacing.sm),
                    ],
                    if (widget.correctionRequired)
                      TextField(
                        controller: _reason,
                        decoration: InputDecoration(
                          labelText: context.tr.marksCorrectionReason,
                        ),
                        onChanged: editor.replace,
                      ),
                    if (widget.message.isNotEmpty) Text(widget.message),
                    if (!widget.readOnly)
                      FilledButton(
                        onPressed:
                            widget.correctionRequired && draft.trim().isEmpty
                            ? null
                            : () async {
                                final comments = {
                                  for (final entry in _controllers.entries)
                                    entry.key: entry.value.text,
                                };
                                if (!editor.isCurrent) return;
                                final saved = await widget.onSave(
                                  comments,
                                  widget.correctionRequired
                                      ? draft.trim()
                                      : null,
                                );
                                if (!context.mounted || !editor.isCurrent)
                                  return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      saved
                                          ? (widget.correctionRequired
                                                ? context
                                                      .tr
                                                      .workflowCorrectionPending
                                                : context.tr.commentSaved)
                                          : context.tr.couldNotSaveChanges,
                                    ),
                                  ),
                                );
                              },
                        child: Text(
                          widget.correctionRequired
                              ? context.tr.workflowRequestCorrection
                              : context.tr.save,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Iterable<Map> _bulletinSubjectSections(dynamic rows) sync* {
  for (final row in (rows as List? ?? []).whereType<Map>()) {
    if (row['classSubjectId'] != null) yield row;
    yield* _bulletinSubjectSections(row['subResults']);
  }
}

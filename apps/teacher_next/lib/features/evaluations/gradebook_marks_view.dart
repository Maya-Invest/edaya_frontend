import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/teacher_page.dart';
import '../../app/words.dart';
import '../../app/workspace_navigation.dart';
import '../../design/components/action_bar.dart';
import '../../design/components/frame_status.dart';
import '../context/teacher_context_controller.dart';
import 'evaluation_form.dart';
import 'period_averages.dart';
import 'live_marks_controller.dart';
import 'pupil_mark_correction_sheet.dart';
import 'evaluations_page.dart';
import 'package:edaya_api_client/edaya_api_client.dart'
    show GeneratedSchoolClientEntities;

/// The marks of one evaluation: typed down the list, saved, handed in, and
/// corrected one pupil at a time after that.
class GradebookMarksView extends StatefulWidget {
  const GradebookMarksView({super.key, required this.controller});
  final LiveMarksController controller;
  @override
  State<GradebookMarksView> createState() => _GradebookMarksState();
}

class _GradebookMarksState extends State<GradebookMarksView> {
  GoRouter? router;
  Future<bool>? pendingGuard;
  LiveMarksController get c => widget.controller;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    router = GoRouter.maybeOf(context);
    if (router != null) WorkspaceNavigation.of(router!).change = leave;
  }

  @override
  void dispose() {
    if (router != null && WorkspaceNavigation.of(router!).change == leave) {
      WorkspaceNavigation.of(router!).change = null;
    }
    super.dispose();
  }

  Future<bool> leave() async {
    if (pendingGuard != null) return pendingGuard!;
    if (c.writing.value || c.submitting.value) return false;
    if (!c.hasUnsaved) return true;
    pendingGuard = _askLeave();
    try {
      return await pendingGuard!;
    } finally {
      pendingGuard = null;
    }
  }

  Future<bool> _askLeave() async {
    final tr = context.tr;
    final action = await showLevitDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(tr.gradebookUnsaved),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, 'continue'),
            child: Text(tr.gradebookContinue),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, 'discard'),
            child: Text(tr.gradebookDiscard),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, 'save'),
            child: Text(tr.gradebookSave),
          ),
        ],
      ),
    );
    if (!mounted) return false;
    if (action == 'discard') {
      c.discardEdits();
      return true;
    }
    return action == 'save' && await c.saveDraft();
  }

  Future<void> edit(LiveMarkRow row) => showWorkspaceEditor<void>(
    context: context,
    ownerUri: _uri,
    title: row.fullName,
    builder: (_, close) => PupilMarkCorrectionSheet(
      controller: c,
      studentId: row.studentId,
      close: () => close(null),
    ),
  );

  Uri get _uri => Uri(
    path: '/evaluations',
    queryParameters: {'assessment': c.evaluationId},
  );

  Future<void> duplicate() async {
    if (!await leave() || !mounted) return;
    try {
      final source = await context.levit
          .find<SchoolClientFactory>()()
          .assessments
          .get(c.evaluationId);
      if (!mounted) return;
      await showWorkspaceEditor<void>(
        context: context,
        ownerUri: _uri,
        title: context.tr.duplicateEvaluation,
        builder: (_, close) => EvaluationCreatePage(source: source),
      );
    } on Object catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) => LWatch(() {
    final tr = context.tr;
    final rows = c.students.value;
    final evaluation = c.evaluation.value;
    final submitted = c.marksStatus.value == 'submitted';
    final teacher = context.levit.find<TeacherContextController>();
    return PopScope(
      canPop: !c.hasUnsaved && !c.writing.value && !c.submitting.value,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop && await leave() && context.mounted) {
          await WidgetsBinding.instance.endOfFrame;
          if (context.mounted) await backFromWorkspace(context);
        }
      },
      child: TeacherPage(
        title: evaluation?.title ?? tr.marks,
        subtitle: evaluation == null
            ? null
            : [
                evaluation.classLabel,
                evaluationFacts(
                  context,
                  evaluation,
                  teacher.schoolTime,
                  scale: false,
                ),
              ].join(' · '),
        parent: '/evaluations',
        actions: [
          IconButton(
            key: const ValueKey('duplicate-evaluation'),
            tooltip: tr.duplicateEvaluation,
            onPressed: duplicate,
            icon: const Icon(Icons.copy_all_outlined),
          ),
        ],
        child: Column(
          children: [
            Expanded(
              child: FocusTraversalGroup(
                policy: OrderedTraversalPolicy(),
                child: MobilePage(
                  storageKey: PageStorageKey(('marks', c.evaluationId)),
                  top: rows.isEmpty
                      ? null
                      : MobileOnFrame(
                          child: _Progress(
                            marked: c.completedCount,
                            total: rows.length,
                            submitted: submitted,
                          ),
                        ),
                  children: [
                    if (c.errorMessage.value.isNotEmpty) ...[
                      MobileNote(
                        icon: Icons.cloud_off_outlined,
                        text: c.errorMessage.value,
                        action: tr.retry,
                        onAction: c.load,
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (rows.isEmpty && c.isBusy.value)
                      const Center(child: CircularProgressIndicator()),
                    if (rows.isNotEmpty)
                      MobileRows(
                        children: [
                          for (final row in rows)
                            submitted
                                ? _OfficialMarkRow(
                                    key: ValueKey(row.studentId),
                                    row: row,
                                    controller: c,
                                    open: () => edit(row),
                                  )
                                : DraftMarkRow(
                                    key: ValueKey(row.studentId),
                                    row: row,
                                    controller: c,
                                  ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            if (!submitted && rows.isNotEmpty) _DraftActions(controller: c),
          ],
        ),
      ),
    );
  });
}

/// How many pupils have a result, and whether the marks were handed in.
class _Progress extends StatelessWidget {
  const _Progress({
    required this.marked,
    required this.total,
    required this.submitted,
  });

  final int marked, total;
  final bool submitted;

  @override
  Widget build(BuildContext context) => submitted
      ? Align(
          alignment: AlignmentDirectional.centerStart,
          child: FrameStatus(
            icon: Icons.task_alt,
            color: MobileFrameTone.ok,
            label: words(context, 'Notes rendues', 'Marks submitted'),
          ),
        )
      : Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Text(
              words(
                context,
                '$marked sur $total notés',
                '$marked of $total marked',
              ),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: MobileColors.of(context).onFrame,
              ),
            ),
            MobileBar(value: marked / total, onFrame: true),
          ],
        );
}

class _DraftActions extends StatelessWidget {
  const _DraftActions({required this.controller});

  final LiveMarksController controller;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final c = controller, tr = context.tr;
    final busy = c.writing.value || c.submitting.value;
    final unsaved = c.hasUnsaved;
    final complete =
        c.students.value.isNotEmpty &&
        c.completedCount == c.students.value.length;
    final failed = c.students.value.any(
      (r) => r.syncState == MarkSyncState.failed,
    );
    final queued = c.students.value.any(
      (r) => r.syncState == MarkSyncState.pending,
    );
    final save = !busy && (unsaved || queued) ? c.saveDraft : null;
    final submit = !busy && complete ? c.saveAndSubmit : null;
    final (icon, state) = unsaved
        ? (Icons.edit_outlined, tr.gradebookUnsaved)
        : failed
        ? (Icons.error_outline, tr.marksResolveConflicts)
        : queued
        ? (Icons.cloud_upload_outlined, tr.gradebookQueued)
        : (Icons.cloud_done_outlined, tr.gradebookSaved);
    return ActionBar(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Semantics(
            liveRegion: true,
            child: Row(
              spacing: 8,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                Expanded(
                  child: Text(
                    [
                      state,
                      if (c.saveMessage.value.isNotEmpty) c.saveMessage.value,
                    ].join(' · '),
                  ),
                ),
                if (failed || (unsaved && c.saveMessage.value.isNotEmpty))
                  TextButton(
                    onPressed: busy ? null : c.reviewSaveFailure,
                    child: Text(tr.retry),
                  ),
              ],
            ),
          ),
          // One filled button: what comes next.
          ActionPair(
            secondary: unsaved && !complete
                ? FilledButton(
                    key: const ValueKey('marks-save'),
                    onPressed: save,
                    child: Text(tr.gradebookSave),
                  )
                : OutlinedButton(
                    key: const ValueKey('marks-save'),
                    onPressed: save,
                    child: Text(tr.gradebookSave),
                  ),
            primary: complete
                ? FilledButton(
                    key: const ValueKey('marks-submit'),
                    onPressed: submit,
                    child: Text(tr.gradebookSubmit),
                  )
                : OutlinedButton(
                    key: const ValueKey('marks-submit'),
                    onPressed: submit,
                    child: Text(tr.gradebookSubmit),
                  ),
          ),
        ],
      ),
    );
  });
}

/// One pupil and the box for their mark. Next moves down the list.
class DraftMarkRow extends StatefulWidget {
  const DraftMarkRow({super.key, required this.row, required this.controller});

  final LiveMarkRow row;
  final LiveMarksController controller;

  @override
  State<DraftMarkRow> createState() => _DraftMarkRowState();
}

class _DraftMarkRowState extends State<DraftMarkRow> {
  late final text = TextEditingController(
    text: widget.controller.draftFor(widget.row).text,
  );
  final focus = FocusNode();

  @override
  void dispose() {
    text.dispose();
    focus.dispose();
    super.dispose();
  }

  void _designate(String? value) {
    text.clear();
    widget.controller.editMark(
      widget.row.studentId,
      MarkDraft(designation: value),
    );
  }

  @override
  Widget build(BuildContext context) => LWatch(() {
    final c = widget.controller, row = widget.row, tr = context.tr;
    final draft = c.draftFor(row);
    if (text.text != draft.text && !focus.hasFocus) {
      text.value = TextEditingValue(
        text: draft.text,
        selection: TextSelection.collapsed(offset: draft.text.length),
      );
    }
    final enabled =
        !row.marksLocked &&
        !row.published &&
        !c.writing.value &&
        !c.submitting.value;
    final error =
        c.entryErrors.value[row.studentId] ?? c.recoveryPrompt(row.studentId);
    final index = c.students.value.indexWhere(
      (r) => r.studentId == row.studentId,
    );
    final theme = Theme.of(context);
    final quiet = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final name = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(row.fullName, style: theme.textTheme.titleMedium),
        if (row.published) Text(tr.gradebookLocked, style: quiet),
        if (row.syncState != MarkSyncState.synced)
          Text(tr.gradebookQueued, style: quiet),
        if (error != null)
          Text(
            error,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
      ],
    );
    final entry = draft.exceptional
        ? Align(
            alignment: AlignmentDirectional.centerEnd,
            child: MobileStatus(
              icon: draft.designation == 'absent'
                  ? Icons.person_off_outlined
                  : Icons.do_not_disturb_on_outlined,
              label: draft.designation == 'absent'
                  ? tr.marksAbsent
                  : tr.marksExempt,
            ),
          )
        : FocusTraversalOrder(
            order: NumericFocusOrder(index.toDouble()),
            child: TextField(
              key: ValueKey('score-${row.studentId}'),
              controller: text,
              focusNode: focus,
              enabled: enabled,
              textAlign: TextAlign.end,
              style: theme.textTheme.titleMedium,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                isDense: true,
                hintText: '—',
                suffixText:
                    ' / ${formatGradeNumber(c.evaluation.value?.maxScore ?? 20)}',
                error: error == null ? null : const SizedBox.shrink(),
                semanticCounterText: '${tr.gradebookResult} ${row.fullName}',
              ),
              onTap: () => text.selection = TextSelection(
                baseOffset: 0,
                extentOffset: text.text.length,
              ),
              onChanged: (value) =>
                  c.editMark(row.studentId, MarkDraft(text: value)),
              onEditingComplete: () {},
              onSubmitted: (_) => FocusScope.of(context).nextFocus(),
            ),
          );
    final options = FocusTraversalOrder(
      order: NumericFocusOrder((c.students.value.length + index).toDouble()),
      child: PopupMenuButton<String>(
        key: ValueKey('mark-options-${row.studentId}'),
        tooltip: '${tr.gradebookOptions}, ${row.fullName}',
        enabled: enabled,
        icon: const Icon(Icons.more_vert),
        onSelected: (value) => _designate(value == 'clear' ? null : value),
        itemBuilder: (_) => [
          PopupMenuItem(value: 'absent', child: Text(tr.marksAbsent)),
          PopupMenuItem(value: 'exempt', child: Text(tr.marksExempt)),
          PopupMenuItem(value: 'clear', child: Text(tr.gradebookClear)),
        ],
      ),
    );
    final large = mobileLargeText(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 6, 2, 6),
      child: large
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                name,
                Row(
                  children: [
                    Expanded(child: entry),
                    options,
                  ],
                ),
              ],
            )
          : Row(
              children: [
                Expanded(child: name),
                const SizedBox(width: 10),
                SizedBox(width: 108, child: entry),
                options,
              ],
            ),
    );
  });
}

/// A mark already handed in. A tap tells more and asks for a correction.
class _OfficialMarkRow extends StatelessWidget {
  const _OfficialMarkRow({
    super.key,
    required this.row,
    required this.controller,
    required this.open,
  });

  final LiveMarkRow row;
  final LiveMarksController controller;
  final VoidCallback open;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final c = controller;
    final proposed = proposedMark(c, row);
    return MobileRow(
      title: row.fullName,
      below: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          GradeLine(row.official, key: ValueKey('official-${row.studentId}')),
          if (proposed != null)
            MobileStatus(
              tone: MobileTone.warning,
              icon: Icons.hourglass_empty,
              label:
                  '${context.tr.gradebookPending} · ${pupilResultLabel(context, c, proposed)}',
            ),
        ],
      ),
      onTap: open,
    );
  });
}

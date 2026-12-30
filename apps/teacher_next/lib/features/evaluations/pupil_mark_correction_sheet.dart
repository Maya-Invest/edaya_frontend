import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/leave_guard.dart';
import '../../app/when.dart';
import '../../app/words.dart';
import '../../design/components/action_bar.dart';
import '../context/teacher_context_controller.dart';
import 'live_marks_controller.dart';

String pupilResultLabel(
  BuildContext context,
  LiveMarksController c,
  Map value,
) {
  if (value['designation'] == 'absent') return context.tr.marksAbsent;
  if (value['designation'] == 'exempt') return context.tr.marksExempt;
  return value['score'] == null
      ? '—'
      : markText(
          context,
          '${formatGradeNumber(value['score'] as num?)} / ${formatGradeNumber(c.evaluation.value?.maxScore ?? 20)}',
        );
}

/// What was asked for in place of the official mark, if anything.
Map? proposedMark(LiveMarksController c, LiveMarkRow row) {
  final changes = c.pendingFor(row)?['changes'] as List?;
  return changes?.cast<Map>().firstWhere(
        (v) => v['resultId'] == row.resultId,
      )['proposed']
      as Map?;
}

/// A mark already handed in: what it counts for, and asking to change it.
class PupilMarkCorrectionSheet extends StatefulWidget {
  const PupilMarkCorrectionSheet({
    super.key,
    required this.controller,
    required this.studentId,
    required this.close,
  });
  final LiveMarksController controller;
  final String studentId;
  final VoidCallback close;
  @override
  State<PupilMarkCorrectionSheet> createState() => _PupilMarkCorrectionState();
}

class _PupilMarkCorrectionDraft {
  late String designation;
  late Map<String, dynamic> initialValues;
  bool dirty = false;
  bool busy = false;
  String? error;
}

class _PupilMarkCorrectionState
    extends
        ScopedEditorState<PupilMarkCorrectionSheet, _PupilMarkCorrectionDraft> {
  @override
  _PupilMarkCorrectionDraft createDraft() => _PupilMarkCorrectionDraft();

  LiveMarksController get c => widget.controller;
  LiveMarkRow get row =>
      c.students.value.firstWhere((r) => r.studentId == widget.studentId);
  late final TextEditingController score, reason, notes;

  @override
  void initState() {
    super.initState();
    final pending = c.pendingFor(row);
    final proposed = proposedMark(c, row);
    draft.initialValues = proposed == null
        ? {
            ...MarkDraft.fromRow(row).values,
            'notes': row.notes,
            'status': row.deadlineStatus,
          }
        : Map<String, dynamic>.from(proposed);
    score = TextEditingController(
      text: draft.initialValues['score'] == null
          ? ''
          : formatGradeNumber(draft.initialValues['score'] as num),
    );
    notes = TextEditingController(
      text: draft.initialValues['notes'] as String? ?? '',
    );
    reason = TextEditingController(text: pending?['reason'] as String? ?? '');
    draft.designation =
        draft.initialValues['designation'] as String? ?? 'scored';
  }

  @override
  void dispose() {
    notes.dispose();
    score.dispose();
    reason.dispose();
    super.dispose();
  }

  void changed() => editor.edit((draft) {
    draft.dirty = true;
    draft.error = null;
  });
  Future<void> finish() async {
    editor.edit((draft) {
      draft.dirty = false;
      draft.busy = false;
    });
    await WidgetsBinding.instance.endOfFrame;
    if (mounted && editor.isCurrent) widget.close();
  }

  Future<void> send(Map<String, dynamic>? pending) async {
    final mark = MarkDraft(text: score.text, designation: draft.designation);
    if (!c.completeDraft(mark) || reason.text.trim().isEmpty) {
      editor.edit((draft) => draft.error = context.tr.gradebookInvalid);
      return;
    }
    editor.edit((draft) => draft.busy = true);
    final saved = await c.correctPupil(row, {
      ...draft.initialValues,
      ...mark.values,
      'notes': notes.text.trim().isEmpty ? null : notes.text.trim(),
    }, reason.text.trim());
    if (!mounted || !editor.isCurrent) return;
    if (saved) {
      await finish();
    } else {
      editor.edit((draft) => draft.busy = false);
    }
  }

  Future<void> withdraw() async {
    final tr = context.tr;
    final confirmed = await showLevitDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(tr.gradebookWithdrawConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(tr.gradebookContinue),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(tr.gradebookWithdraw),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || !editor.isCurrent) return;
    editor.edit((draft) => draft.busy = true);
    final saved = await c.withdrawPupil(row);
    if (!mounted || !editor.isCurrent) return;
    if (saved) {
      await finish();
    } else {
      editor.edit((draft) => draft.busy = false);
    }
  }

  @override
  Widget buildEditor(BuildContext context) => LWatch(() {
    final tr = context.tr;
    final text = Theme.of(context).textTheme;
    final pending = c.pendingFor(row);
    final grouped = pending != null && (pending['changes'] as List).length > 1;
    final allowed = c.canEditCorrection(row);
    final withdrawable =
        (pending?['allowedActions'] as Map?)?['withdraw'] == true;
    final evaluation = c.evaluation.value;
    final date = DateTime.tryParse(evaluation?.date ?? '');
    final proposed = proposedMark(c, row);
    final facts = [
      if (date != null)
        dayText(
          context,
          context.levit.find<TeacherContextController>().schoolTime(date),
        ),
      if (evaluation?.coefficient case final num coefficient)
        tr.coefficient(formatGradeNumber(coefficient)),
    ].join(' · ');
    final request = FilledButton(
      key: const ValueKey('correction-send'),
      onPressed: !allowed || draft.busy || !draft.dirty
          ? null
          : () => send(pending),
      child: Text(pending == null ? tr.gradebookSend : tr.gradebookUpdate),
    );
    return LeaveGuard(
      dirty: draft.dirty,
      busy: draft.busy,
      child: SheetForm(
        action: withdrawable
            ? ActionPair(
                secondary: OutlinedButton(
                  onPressed: draft.busy ? null : withdraw,
                  child: Text(tr.gradebookWithdraw),
                ),
                primary: request,
              )
            : request,
        children: [
          MobileCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(tr.gradebookOfficial, style: text.labelLarge),
                GradeValue(
                  row.official.isEmpty
                      ? pupilResultLabel(
                          context,
                          c,
                          MarkDraft.fromRow(row).values,
                        )
                      : markText(
                          context,
                          officialMarkLabel(context, row.official),
                        ),
                  row.official,
                  style: text.headlineSmall,
                ),
                if (facts.isNotEmpty) Text(facts, style: text.bodyMedium),
                if (row.notes?.isNotEmpty ?? false)
                  Text(row.notes!, style: text.bodyLarge),
              ],
            ),
          ),
          if (proposed != null)
            MobileNote(
              tone: MobileTone.warning,
              icon: Icons.hourglass_empty,
              text:
                  '${tr.gradebookPending} · ${pupilResultLabel(context, c, proposed)}',
            ),
          if (!allowed)
            MobileNote(icon: Icons.lock_outline, text: tr.gradebookLocked)
          else ...[
            MobileSectionTitle(title: tr.gradebookProposed),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final (value, label) in [
                  ('scored', tr.gradebookResult),
                  ('absent', tr.marksAbsent),
                  ('exempt', tr.marksExempt),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: draft.designation == value,
                    onSelected: draft.busy
                        ? null
                        : (_) {
                            draft.designation = value;
                            changed();
                          },
                  ),
              ],
            ),
            if (draft.designation == 'scored')
              TextField(
                key: const ValueKey('correction-score'),
                controller: score,
                enabled: !draft.busy,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: tr.gradebookProposed,
                  suffixText:
                      '/ ${formatGradeNumber(evaluation?.maxScore ?? 20)}',
                ),
                onChanged: (_) => changed(),
              ),
            TextField(
              controller: notes,
              readOnly: draft.busy,
              minLines: 1,
              maxLines: 5,
              decoration: InputDecoration(labelText: tr.marksComment),
              onChanged: (_) => changed(),
            ),
            if (grouped)
              MobileNote(icon: Icons.group_outlined, text: tr.gradebookGrouped),
            TextField(
              key: const ValueKey('correction-reason'),
              controller: reason,
              readOnly: grouped,
              enabled: !draft.busy,
              minLines: 2,
              maxLines: 5,
              decoration: InputDecoration(
                labelText: tr.gradebookReason,
                alignLabelWithHint: true,
              ),
              onChanged: (_) => changed(),
            ),
            Text(tr.gradebookApproval, style: text.bodyMedium),
          ],
          if (draft.error != null)
            MobileNote(
              tone: MobileTone.error,
              icon: Icons.error_outline,
              text: draft.error!,
            ),
          if (c.saveMessage.value.isNotEmpty)
            MobileNote(icon: Icons.info_outline, text: c.saveMessage.value),
        ],
      ),
    );
  });
}

import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../../app/workspace_navigation.dart';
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
      : '${formatGradeNumber(value['score'] as num?)} / ${formatGradeNumber(c.evaluation.value?.maxScore ?? 20)}';
}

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
    final proposed = pending == null
        ? null
        : (pending['changes'] as List).cast<Map>().firstWhere(
                (p) => p['resultId'] == row.resultId,
              )['proposed']
              as Map;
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

  @override
  Widget buildEditor(BuildContext context) => LWatch(() {
    final tr = context.tr;
    final pending = c.pendingFor(row);
    final grouped = pending != null && (pending['changes'] as List).length > 1;
    final allowed = c.canEditCorrection(row);
    return PopScope(
      canPop: !draft.dirty && !draft.busy,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop &&
            !draft.busy &&
            await confirmWorkspaceDiscard(context) &&
            (mounted && editor.isCurrent)) {
          await finish();
        }
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(row.fullName, style: Theme.of(context).textTheme.titleLarge),
          Text(c.evaluation.value?.title ?? ''),
          const SizedBox(height: 12),
          GradeValue(
            '${tr.gradebookOfficial} · ${row.official.isEmpty ? pupilResultLabel(context, c, MarkDraft.fromRow(row).values) : officialMarkLabel(context, row.official)}',
            row.official,
          ),
          Text(tr.gradebookApproval),
          if (pending != null) Text(tr.gradebookPending),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: draft.designation,
            decoration: InputDecoration(labelText: tr.gradebookProposed),
            items: [
              DropdownMenuItem(
                value: 'scored',
                child: Text(tr.gradebookResult),
              ),
              DropdownMenuItem(value: 'absent', child: Text(tr.marksAbsent)),
              DropdownMenuItem(value: 'exempt', child: Text(tr.marksExempt)),
            ],
            onChanged: allowed && !draft.busy
                ? (value) {
                    draft.designation = value!;
                    changed();
                  }
                : null,
          ),
          const SizedBox(height: 12),
          if (draft.designation == 'scored') ...[
            TextField(
              key: const ValueKey('correction-score'),
              controller: score,
              enabled: allowed && !draft.busy,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: tr.gradebookProposed,
                suffixText:
                    '/ ${formatGradeNumber(c.evaluation.value?.maxScore ?? 20)}',
              ),
              onChanged: (_) => changed(),
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: notes,
            readOnly: !allowed || draft.busy,
            minLines: 1,
            maxLines: 5,
            decoration: InputDecoration(labelText: tr.marksComment),
            onChanged: (_) => changed(),
          ),
          if (grouped) Text(tr.gradebookGrouped),
          TextField(
            controller: reason,
            readOnly: grouped,
            enabled: allowed && !draft.busy,
            minLines: 2,
            maxLines: 5,
            decoration: InputDecoration(labelText: tr.gradebookReason),
            onChanged: (_) => changed(),
          ),
          if (!allowed) Text(tr.gradebookLocked),
          if (draft.error != null)
            Text(
              draft.error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          if (c.saveMessage.value.isNotEmpty) Text(c.saveMessage.value),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: !allowed || draft.busy || !draft.dirty
                ? null
                : () async {
                    final mark = MarkDraft(
                      text: score.text,
                      designation: draft.designation,
                    );
                    if (!c.completeDraft(mark) || reason.text.trim().isEmpty) {
                      editor.edit((draft) => draft.error = tr.gradebookInvalid);
                      return;
                    }
                    editor.edit((draft) => draft.busy = true);
                    final saved = await c.correctPupil(row, {
                      ...draft.initialValues,
                      ...mark.values,
                      'notes': notes.text.trim().isEmpty
                          ? null
                          : notes.text.trim(),
                    }, reason.text.trim());
                    if (!mounted || !editor.isCurrent) return;
                    if (saved) {
                      await finish();
                    } else {
                      editor.edit((draft) => draft.busy = false);
                    }
                  },
            child: Text(
              pending == null ? tr.gradebookSend : tr.gradebookUpdate,
            ),
          ),
          if ((pending?['allowedActions'] as Map?)?['withdraw'] == true)
            TextButton(
              onPressed: draft.busy
                  ? null
                  : () async {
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
                      if (confirmed != true || (!mounted || !editor.isCurrent))
                        return;
                      editor.edit((draft) => draft.busy = true);
                      final saved = await c.withdrawPupil(row);
                      if (!mounted || !editor.isCurrent) return;
                      if (saved) {
                        await finish();
                      } else {
                        editor.edit((draft) => draft.busy = false);
                      }
                    },
              child: Text(tr.gradebookWithdraw),
            ),
        ],
      ),
    );
  });
}

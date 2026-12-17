import '../../app/workspace_navigation.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:levit_flutter/levit_flutter.dart';

import 'live_marks_controller.dart';

/// Official marks and pending proposals are presented separately.
class MarksCorrectionsPanel extends StatefulWidget {
  const MarksCorrectionsPanel({super.key, required this.controller});
  final LiveMarksController controller;
  @override
  State<MarksCorrectionsPanel> createState() => _MarksCorrectionsState();
}

class _MarksCorrectionsDraft {
  String? selected;
}

class _MarksCorrectionsState
    extends ScopedEditorState<MarksCorrectionsPanel, _MarksCorrectionsDraft> {
  @override
  _MarksCorrectionsDraft createDraft() => _MarksCorrectionsDraft();

  @override
  Widget buildEditor(BuildContext context) => LWatch(() {
    final c = widget.controller;
    final pending = c.corrections.value
        .where((r) => r['status'] == 'pending')
        .toList();
    final id = draft.selected ?? pending.firstOrNull?['id'];
    final active = pending.where((r) => r['id'] == id).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (pending.isNotEmpty &&
            (pending.length > 1 || c.canRequestCorrection.value))
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: active?['id'] as String? ?? 'new',
            decoration: InputDecoration(labelText: context.tr.change),
            items: [
              if (c.canRequestCorrection.value || active == null)
                DropdownMenuItem(
                  value: 'new',
                  child: Text(context.tr.otherMarks),
                ),
              for (final r in pending)
                DropdownMenuItem(
                  value: r['id'] as String,
                  child: Text(
                    context.tr.pendingPupilCount((r["changes"] as List).length),
                  ),
                ),
            ],
            onChanged: (v) => editor.edit((draft) => draft.selected = v),
          ),
        _CorrectionForm(
          key: ValueKey((active?['id'], active?['version'])),
          controller: c,
          correction: active,
        ),
        if (active != null &&
            (active['allowedActions'] as Map?)?['withdraw'] == true)
          TextButton(
            onPressed: () => c.withdrawCorrection(active),
            child: Text(context.tr.marksWithdrawCorrection),
          ),
      ],
    );
  });
}

class _CorrectionDraft {
  _CorrectionDraft(this.row)
    : score = TextEditingController(
        text: row.score == null ? '' : formatGradeNumber(row.score),
      ),
      notes = TextEditingController(text: row.notes ?? ''),
      designation = row.designation ?? 'scored',
      deadlineStatus = row.deadlineStatus;
  final LiveMarkRow row;
  final TextEditingController score;
  final TextEditingController notes;
  String designation;
  String? deadlineStatus;
  bool selected = false;
  void dispose() {
    score.dispose();
    notes.dispose();
  }

  Map<String, dynamic> get official => {
    'score': row.score,
    'notes': row.notes,
    'designation': row.designation ?? 'scored',
    'status': row.deadlineStatus,
  };
  Map<String, dynamic> get proposed => {
    'score': designation == 'scored'
        ? double.tryParse(score.text.trim().replaceAll(',', '.'))
        : null,
    'designation': designation,
    'notes': notes.text.trim().isEmpty ? null : notes.text.trim(),
    'status': deadlineStatus,
  };
}

class _CorrectionForm extends StatefulWidget {
  const _CorrectionForm({super.key, required this.controller, this.correction});
  final Map<String, dynamic>? correction;
  final LiveMarksController controller;
  @override
  State<_CorrectionForm> createState() => _CorrectionFormState();
}

class _CorrectionFormDraft {
  bool busy = false;
  bool dirty = false;
  bool confirm = false;
}

class _CorrectionFormState
    extends ScopedEditorState<_CorrectionForm, _CorrectionFormDraft> {
  @override
  _CorrectionFormDraft createDraft() => _CorrectionFormDraft();

  late final rows = widget.controller.students.value
      .where(
        (row) =>
            !row.published &&
            row.resultId != null &&
            !widget.controller.corrections.value.any(
              (c) =>
                  c['status'] == 'pending' &&
                  c['id'] != widget.correction?['id'] &&
                  (c['changes'] as List).any(
                    (change) => (change as Map)['resultId'] == row.resultId,
                  ),
            ),
      )
      .map(_CorrectionDraft.new)
      .toList();
  final reason = TextEditingController();

  @override
  void dispose() {
    for (final row in rows) {
      row.dispose();
    }
    reason.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    final correction = widget.correction;
    if (correction == null) return;
    reason.text = correction['reason'] as String;
    for (final draft in rows) {
      final change = (correction['changes'] as List)
          .cast<Map>()
          .where((c) => c['resultId'] == draft.row.resultId)
          .firstOrNull;
      if (change == null) continue;
      final proposed = change['proposed'] as Map;
      draft.selected = true;
      draft.designation = proposed['designation'] as String;
      draft.score.text = proposed['score'] == null
          ? ''
          : formatGradeNumber(proposed['score'] as num);
      draft.notes.text = proposed['notes'] as String? ?? '';
      draft.deadlineStatus =
          proposed['status'] as String? ?? draft.row.deadlineStatus;
    }
  }

  String pendingValue(Map value) {
    if (value['designation'] == 'absent') return 'Absent';
    if (value['designation'] == 'exempt') return context.tr.marksExempt;
    return formatGradeNumber(value['score'] as num?);
  }

  void changed() => editor.edit((draft) {
    draft.dirty = true;
  });

  @override
  Widget buildEditor(BuildContext context) {
    final selected = rows
        .where((d) => d.selected && !mapEquals(d.proposed, d.official))
        .toList();
    final changes = (widget.correction?['changes'] as List? ?? []).cast<Map>();
    final different =
        widget.correction == null ||
        reason.text.trim() != widget.correction?['reason'] ||
        changes.length != selected.length ||
        selected.any((d) {
          final old =
              changes
                      .where((c) => c['resultId'] == d.row.resultId)
                      .firstOrNull?['proposed']
                  as Map?;
          return old == null ||
              !d.proposed.entries.every((e) => old[e.key] == e.value);
        });
    if (draft.confirm) {
      return Column(
        children: [
          Text(context.tr.guardianDiscardChanges),
          TextButton(
            onPressed: () => editor.edit((draft) => draft.confirm = false),
            child: Text(context.tr.gradebookContinue),
          ),
          TextButton(
            onPressed: () {
              editor.edit((draft) {
                draft.dirty = false;
                draft.confirm = false;
              });
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && editor.isCurrent) closeWorkspaceSheet(context);
              });
            },
            child: Text(context.tr.teacherSignatureDiscard),
          ),
        ],
      );
    }
    return PopScope(
      canPop: !draft.busy && !draft.dirty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !draft.busy)
          editor.edit((draft) => draft.confirm = true);
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.tr.marksCorrectionHint),
          for (final locked in widget.controller.students.value.where(
            (r) => !rows.any((d) => d.row.studentId == r.studentId),
          ))
            ListTile(
              title: Text(locked.fullName),
              subtitle: Text(
                context.tr.officialMark(
                  pendingValue({
                    'designation': locked.designation,
                    'score': locked.score,
                  }),
                ),
              ),
            ),
          for (final draft in rows) ...[
            if (widget.correction != null)
              for (final change
                  in (widget.correction!['changes'] as List).cast<Map>().where(
                    (c) => c['resultId'] == draft.row.resultId,
                  ))
                Text(
                  context.tr.pendingApproval(
                    draft.row.fullName,
                    pendingValue(change["proposed"] as Map),
                  ),
                ),

            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: draft.selected,
              title: Text(draft.row.fullName),
              subtitle: Text(
                context.tr.officialMark(
                  draft.row.designation == 'absent'
                      ? context.tr.marksAbsent
                      : draft.row.designation == 'exempt'
                      ? context.tr.marksExempt
                      : draft.row.formattedScore,
                ),
              ),
              onChanged: this.draft.busy
                  ? null
                  : (value) {
                      draft.selected = value ?? false;
                      changed();
                    },
            ),
            if (draft.selected) ...[
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: draft.designation,
                decoration: InputDecoration(
                  labelText: context.tr.marksDesignation,
                ),
                items: [
                  DropdownMenuItem(
                    value: 'scored',
                    child: Text(context.tr.marksProposed),
                  ),
                  DropdownMenuItem(
                    value: 'absent',
                    child: Text(context.tr.marksAbsent),
                  ),
                  DropdownMenuItem(
                    value: 'exempt',
                    child: Text(context.tr.marksExempt),
                  ),
                ],
                onChanged: this.draft.busy
                    ? null
                    : (value) {
                        draft.designation = value!;
                        changed();
                      },
              ),
              if (draft.designation == 'scored')
                TextField(
                  controller: draft.score,
                  enabled: !this.draft.busy,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: context.tr.marksProposed,
                  ),
                  onChanged: (_) => changed(),
                ),
              if (widget.controller.evaluation.value?.kind == 'homework')
                DropdownButtonFormField<String>(
                  initialValue: draft.deadlineStatus,
                  decoration: InputDecoration(
                    labelText: context.tr.deadlineCompliance,
                  ),
                  items: [
                    for (final status in ['met', 'late', 'missed', 'excused'])
                      DropdownMenuItem(
                        value: status,
                        child: Text(switch (status) {
                          'met' => context.tr.deadlineMet,
                          'late' => context.tr.deadlineLate,
                          'missed' => context.tr.deadlineMissed,
                          _ => context.tr.deadlineExcused,
                        }),
                      ),
                  ],
                  onChanged: this.draft.busy
                      ? null
                      : (value) {
                          draft.deadlineStatus = value;
                          changed();
                        },
                ),
              TextField(
                controller: draft.notes,
                enabled: !this.draft.busy,
                decoration: InputDecoration(labelText: context.tr.marksComment),
                onChanged: (_) => changed(),
              ),
            ],
          ],
          TextField(
            controller: reason,
            enabled: !draft.busy,
            decoration: InputDecoration(
              labelText: context.tr.marksCorrectionReason,
            ),
            onChanged: (_) => changed(),
          ),
          for (final draft in selected)
            Text(
              '${draft.row.fullName}: ${(draft.row.designation == 'absent'
                  ? context.tr.marksAbsent
                  : draft.row.designation == 'exempt'
                  ? context.tr.marksExempt
                  : draft.row.formattedScore)} → ${draft.designation == 'scored'
                  ? draft.score.text
                  : draft.designation == 'absent'
                  ? context.tr.marksAbsent
                  : context.tr.marksExempt} · ${draft.notes.text}',
            ),
          LWatch(() => Text(widget.controller.saveMessage.value)),
          FilledButton(
            onPressed:
                draft.busy ||
                    !different ||
                    selected.isEmpty ||
                    reason.text.trim().isEmpty
                ? null
                : () async {
                    editor.edit((draft) => draft.busy = true);
                    final saved = await widget.controller.requestCorrection(
                      selected
                          .map(
                            (draft) => {
                              'resultId': draft.row.resultId,
                              'proposed': draft.proposed,
                            },
                          )
                          .toList(),
                      reason.text,
                      correction: widget.correction,
                    );
                    if (!context.mounted) return;
                    editor.edit((draft) {
                      draft.busy = false;
                      if (saved) draft.dirty = false;
                    });
                  },
            child: Text(context.tr.gradebookSubmit),
          ),
        ],
      ),
    );
  }
}

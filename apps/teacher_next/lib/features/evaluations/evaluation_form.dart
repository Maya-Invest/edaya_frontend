import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/leave_guard.dart';
import '../../app/when.dart';
import '../../app/words.dart';
import '../../app/workspace_navigation.dart';
import '../../design/components/action_bar.dart';
import '../../live/entity_queries.dart' show academicPeriodLabel;
import 'evaluations_page.dart';
import 'live_evaluations_controller.dart';

/// A new evaluation, or a copy of [source].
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
      _title.text = context.tr.duplicateTitle(source['title'].toString());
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

  @override
  void dispose() {
    _title.dispose();
    _maxScore.dispose();
    super.dispose();
  }

  Future<void> _pick(DateTime initial, void Function(DateTime) set) async {
    final picked = await showWorkspaceDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2018),
      lastDate: DateTime(2030),
    );
    if (picked == null || !mounted || !editor.isCurrent) return;
    editor.edit((draft) {
      set(picked);
      draft.dirty = true;
    });
  }

  Future<void> _create(LiveEvaluationsController controller) async {
    final subject = controller.classSubjects.value
        .where((item) => item.id == draft.classSubjectId)
        .firstOrNull;
    final periodId = controller.selectedPeriodId.value;
    if (subject == null || periodId == null) {
      editor.edit((draft) => draft.error = context.tr.selectAClassAndAPeriod);
      return;
    }
    if (draft.kind == 'homework' && draft.dueDate == null) {
      editor.edit((draft) => draft.error = context.tr.dueDateRequired);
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
          double.tryParse(_maxScore.text.trim().replaceAll(',', '.')) ?? 0,
      assessmentDate: draft.date,
      homeworkDueDate: draft.dueDate,
      kind: draft.kind,
      coefficient: (widget.source?['coefficient'] as num?)?.toDouble() ?? 1,
    );
    if (!mounted || !editor.isCurrent) return;
    editor.edit((draft) {
      draft.saving = false;
      draft.error = error;
      if (error == null) draft.dirty = false;
    });
    if (error != null) return;
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final router = GoRouter.of(context);
    final id = controller.selectedEvaluationId.value;
    final copied = widget.source != null;
    await closeWorkspaceSheet(context);
    if (id == null) return;
    final location = Uri(
      path: '/evaluations',
      queryParameters: {'assessment': id},
    ).toString();
    // A copy takes the place of the marks it was made from; a new evaluation
    // opens above the list, which back returns to.
    if (copied) {
      router.replace<void>(location);
    } else {
      router.push<void>(location);
    }
  }

  @override
  Widget buildEditor(BuildContext context) {
    final controller = context.levit.find<LiveEvaluationsController>();
    return LWatch(() {
      final tr = context.tr;
      final subjects = controller.classSubjects.value;
      draft.classSubjectId ??= subjects.firstOrNull?.id;
      final periodId = controller.selectedPeriodId.value;
      final period = controller.periods.value
          .where((p) => p['id'] == periodId)
          .map(academicPeriodLabel)
          .firstOrNull;
      final subject = subjects
          .where((s) => s.id == draft.classSubjectId)
          .firstOrNull;
      const kinds = ['quiz', 'homework', 'project', 'other'];
      return LeaveGuard(
        dirty: draft.dirty,
        busy: draft.saving,
        child: SheetForm(
          action: FilledButton(
            key: const ValueKey('create-evaluation'),
            onPressed: draft.saving ? null : () => _create(controller),
            child: Text(tr.create),
          ),
          children: [
            MobileNote(
              icon: Icons.school_outlined,
              text: [?subject?.label, ?period].join(' · '),
            ),
            if (subjects.length > 1)
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final s in subjects)
                    ChoiceChip(
                      label: Text(s.label),
                      selected: s.id == draft.classSubjectId,
                      onSelected: (_) => editor.edit((draft) {
                        draft.classSubjectId = s.id;
                        draft.dirty = true;
                      }),
                    ),
                ],
              ),
            TextField(
              key: const ValueKey('evaluation-title'),
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: tr.titleLabel),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final kind in [
                  ...kinds,
                  if (!kinds.contains(draft.kind)) draft.kind,
                ])
                  ChoiceChip(
                    label: Text(evaluationKindLabel(context, kind)),
                    selected: kind == draft.kind,
                    onSelected: (_) => editor.edit((draft) {
                      draft.kind = kind;
                      draft.dirty = true;
                    }),
                  ),
              ],
            ),
            TextField(
              key: const ValueKey('evaluation-max'),
              controller: _maxScore,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(labelText: tr.maximumScore),
            ),
            MobileRows(
              children: [
                MobileRow(
                  icon: Icons.event_outlined,
                  title: tr.date,
                  subtitle: dayText(context, draft.date),
                  onTap: () => _pick(draft.date, (day) => draft.date = day),
                ),
                if (draft.kind == 'homework')
                  MobileRow(
                    icon: Icons.assignment_turned_in_outlined,
                    title: words(context, 'À rendre le', 'Due on'),
                    subtitle: draft.dueDate == null
                        ? tr.dueDateRequired
                        : dayText(context, draft.dueDate!),
                    onTap: () => _pick(
                      draft.dueDate ?? draft.date,
                      (day) => draft.dueDate = day,
                    ),
                  ),
              ],
            ),
            if (draft.error != null)
              MobileNote(
                tone: MobileTone.error,
                icon: Icons.error_outline,
                text: draft.error!,
              ),
          ],
        ),
      );
    });
  }
}

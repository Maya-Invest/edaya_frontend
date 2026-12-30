import 'dart:async';

import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/leave_guard.dart';
import '../../app/teacher_page.dart';
import '../../app/when.dart';
import '../../app/words.dart';
import '../../app/workspace_navigation.dart';
import '../../design/components/action_bar.dart';
import '../../design/components/sheet_body.dart';
import '../context/teacher_context_controller.dart';
import 'incidents_controller.dart';
import 'pupil_picker.dart';

/// The kinds a teacher can choose.
const incidentKinds = [
  'minor_infraction',
  'major_infraction',
  'positive',
  'emergency',
];

String incidentKindLabel(BuildContext context, Object? kind) => switch (kind) {
  'positive' => context.tr.workflowIncidentPositive,
  'minor_infraction' => context.tr.workflowIncidentMinor,
  'major_infraction' => context.tr.workflowIncidentMajor,
  'emergency' => context.tr.workflowIncidentEmergency,
  _ => context.tr.incident,
};

IconData incidentKindIcon(Object? kind) => switch (kind) {
  'positive' => Icons.thumb_up_outlined,
  'major_infraction' => Icons.report_outlined,
  'emergency' => Icons.emergency_outlined,
  _ => Icons.flag_outlined,
};

/// What happened, class by class.
class IncidentsPage extends StatefulWidget {
  const IncidentsPage({super.key, this.classId});

  /// The class to open on; otherwise the one the teacher last worked in.
  final String? classId;

  @override
  State<IncidentsPage> createState() => _IncidentsPageState();
}

class _IncidentsPageState extends State<IncidentsPage> {
  late String? _classId = widget.classId;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final teacher = context.levit.find<TeacherContextController>();
    final classes = teacher.assignedClasses.value;
    final wanted = _classId ?? teacher.activeAssignment?.classGroupId;
    final current =
        classes.where((c) => c.id == wanted).firstOrNull ?? classes.firstOrNull;
    final choices = classes.length < 2
        ? null
        : MobileOnFrame(
            child: MobileChoices<String>(
              values: [for (final c in classes) c.id],
              selected: current?.id,
              labelOf: (id) => classes.firstWhere((c) => c.id == id).label,
              onSelected: (id) => setState(() => _classId = id),
            ),
          );
    return TeacherPage(
      title: context.tr.workflowDiscipline,
      subtitle: classes.length == 1 ? classes.single.label : null,
      parent: widget.classId == null
          ? '/home'
          : '/classes/${Uri.encodeComponent(widget.classId!)}',
      child: current == null
          ? MobilePage(
              children: [
                if (teacher.isLoading.value)
                  const Center(child: CircularProgressIndicator())
                else
                  MobileNote(
                    icon: Icons.school_outlined,
                    text: context.tr.noAssignedClasses,
                  ),
              ],
            )
          : IncidentGroup(
              key: ValueKey(current.id),
              id: current.id,
              top: choices,
            ),
    );
  });
}

class IncidentGroup extends LScopedView<TeacherDisciplineController> {
  const IncidentGroup({super.key, required this.id, this.top});

  final String id;
  final Widget? top;

  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<TeacherDisciplineController>(
        () => TeacherDisciplineController(
          classId: id,
          client: scope.find<SchoolClientFactory>(),
          outbox: scope.find<TeacherOutboxStore>(),
        ),
      );

  @override
  Widget buildView(
    BuildContext context,
    TeacherDisciplineController controller,
  ) {
    final c = controller;
    final rows = c.incidents.value;
    Future<void> open(String path) async {
      await context.push(path);
      if (!c.isClosed) await c.load();
    }

    return Column(
      children: [
        Expanded(
          child: MobilePage(
            storageKey: PageStorageKey('incidents-$id'),
            onRefresh: c.load,
            top: top,
            children: [
              if (c.busy.value) const LinearProgressIndicator(),
              if (c.message.value.isNotEmpty) ...[
                MobileNote(
                  icon: c.readFailed.value
                      ? Icons.cloud_off_outlined
                      : Icons.info_outline,
                  text: c.message.value,
                  action: c.readFailed.value ? context.tr.retry : null,
                  onAction: () => c.load(more: c.failedContinuation),
                ),
                const SizedBox(height: 12),
              ],
              if (rows.isEmpty && !c.busy.value && !c.readFailed.value)
                MobileNote(
                  icon: Icons.sentiment_satisfied_outlined,
                  text: context.tr.noIncidents,
                ),
              if (rows.isNotEmpty)
                MobileRows(
                  children: [
                    for (final row in rows)
                      MobileRow(
                        key: ValueKey('incident-${row['id']}'),
                        icon: incidentKindIcon(row['kind']),
                        iconColor: row['kind'] == 'positive'
                            ? MobileColors.of(context).ok
                            : null,
                        title: row['title'] as String,
                        subtitle: [
                          if (DateTime.tryParse('${row['date']}')
                              case final date?)
                            dayText(context, date),
                          if ((row['description'] as String? ?? '').isNotEmpty)
                            row['description'] as String,
                        ].join(' · '),
                        below: _status(context, row),
                        onTap: () => open(
                          '/incidents/${Uri.encodeComponent(id)}/${Uri.encodeComponent(row['id'] as String)}',
                        ),
                      ),
                  ],
                ),
              if (!c.busy.value &&
                  !c.readFailed.value &&
                  c.nextCursor.value != null)
                TextButton(
                  onPressed: () => c.load(more: true),
                  child: Text(context.tr.showMore),
                ),
            ],
          ),
        ),
        ActionBar(
          child: FilledButton.icon(
            key: const ValueKey('new-incident'),
            onPressed: () => open(
              Uri(
                path: '/incidents/new',
                queryParameters: {'class': id},
              ).toString(),
            ),
            icon: const Icon(Icons.add),
            label: Text(context.tr.reportAnIncident),
          ),
        ),
      ],
    );
  }

  Widget? _status(BuildContext context, Map row) => switch (row['status']) {
    'resolved' => MobileStatus(
      tone: MobileTone.success,
      icon: Icons.check_circle_outline,
      label: context.tr.messagingResolved,
    ),
    'cancelled' => MobileStatus(
      icon: Icons.cancel_outlined,
      label: context.tr.feeStatusCancelled,
    ),
    'open' when row['locked'] == true => MobileStatus(
      tone: MobileTone.info,
      icon: Icons.account_balance_outlined,
      label: context.tr.workflowIncidentTakenOver,
    ),
    _ => null,
  };
}

/// One incident: the facts, who was there and what followed.
class IncidentPage extends LScopedView<TeacherDisciplineController> {
  const IncidentPage({
    super.key,
    required this.classId,
    required this.incidentId,
    this.mode,
  });

  final String classId, incidentId;

  /// `facts` corrects what was written, `follow` adds what came next.
  final String? mode;

  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<TeacherDisciplineController>(
        () => TeacherDisciplineController(
          classId: classId,
          client: scope.find<SchoolClientFactory>(),
          incidentId: incidentId,
          editFacts: mode == 'facts',
          outbox: scope.find<TeacherOutboxStore>(),
        ),
      );

  @override
  Widget buildView(
    BuildContext context,
    TeacherDisciplineController controller,
  ) {
    final c = controller;
    final incident = c.incidents.value
        .where((r) => r['id'] == incidentId)
        .firstOrNull;
    if (incident != null && mode == 'facts') {
      return _FactsForm(controller: c, incident: incident);
    }
    if (incident != null && mode == 'follow') {
      return _FollowUpForm(controller: c, incidentId: incidentId);
    }
    if (incident == null) {
      return SheetBody(
        children: [
          if (c.busy.value)
            const Center(child: CircularProgressIndicator())
          else
            MobileNote(
              icon: Icons.cloud_off_outlined,
              text: c.message.value,
              action: context.tr.retry,
              onAction: c.load,
            ),
        ],
      );
    }
    final eligibility = incident['eligibility'] as Map;
    final locked = eligibility['locked'] == true;
    final date = DateTime.tryParse('${incident['date']}');
    final pupils = [
      for (final id in (incident['proposal'] as Map)['studentIds'] as List)
        c.students.value
            .where((s) => s['id'] == id)
            .map((s) => '${s['firstName']} ${s['lastName']}'.trim())
            .firstOrNull,
    ].nonNulls.toList();
    final followUps = (eligibility['history'] as List)
        .cast<Map>()
        .where((e) => e['action'] == 'follow_up')
        .toList();
    Future<void> edit(String step) async {
      await context.push(
        '/incidents/${Uri.encodeComponent(classId)}/${Uri.encodeComponent(incidentId)}?mode=$step',
      );
      if (!c.isClosed) await c.load();
    }

    final text = Theme.of(context).textTheme;
    return SheetForm(
      action: ActionPair(
        secondary: OutlinedButton(
          key: const ValueKey('incident-facts'),
          onPressed: c.busy.value ? null : () => edit('facts'),
          child: Text(
            locked
                ? context.tr.workflowRequestCorrection
                : context.tr.featureEditFacts,
          ),
        ),
        primary: FilledButton(
          key: const ValueKey('incident-follow'),
          onPressed: c.busy.value ? null : () => edit('follow'),
          child: Text(context.tr.workflowFollowUp),
        ),
      ),
      children: [
        if (c.message.value.isNotEmpty)
          MobileNote(
            icon: Icons.info_outline,
            text: c.message.value,
            action: c.readFailed.value ? context.tr.retry : null,
            onAction: c.load,
          ),
        MobileCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  MobileStatus(
                    icon: incidentKindIcon(incident['kind']),
                    tone: incident['kind'] == 'positive'
                        ? MobileTone.success
                        : MobileTone.neutral,
                    label: incidentKindLabel(context, incident['kind']),
                  ),
                  if (locked)
                    MobileStatus(
                      tone: MobileTone.info,
                      icon: Icons.account_balance_outlined,
                      label: context.tr.workflowIncidentTakenOver,
                    ),
                ],
              ),
              Text(incident['title'] as String, style: text.titleLarge),
              if (date != null)
                Text(
                  dayText(context, date),
                  style: text.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              if ((incident['description'] as String? ?? '').isNotEmpty)
                Text(incident['description'] as String, style: text.bodyLarge),
            ],
          ),
        ),
        if (pupils.isNotEmpty)
          MobileSection(
            title: words(context, 'Élèves concernés', 'Students involved'),
            child: MobileRows(
              children: [
                for (final name in pupils)
                  MobileRow(icon: Icons.person_outline, title: name),
              ],
            ),
          ),
        MobileSection(
          title: context.tr.followUp,
          child: followUps.isEmpty
              ? MobileNote(
                  icon: Icons.history,
                  text: words(
                    context,
                    'Aucune suite pour l’instant.',
                    'Nothing has followed yet.',
                  ),
                )
              : MobileRows(
                  children: [
                    for (final event in followUps)
                      MobileRow(
                        icon: Icons.subdirectory_arrow_right,
                        title: (event['payload'] as Map)['text'] as String,
                        subtitle: switch (DateTime.tryParse(
                          '${event['createdAt'] ?? event['occurredAt'] ?? event['at']}',
                        )) {
                          final time? => dayText(context, time.toLocal()),
                          null => null,
                        },
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _FactsForm extends StatefulWidget {
  const _FactsForm({required this.controller, required this.incident});

  final TeacherDisciplineController controller;
  final Map<String, dynamic> incident;

  @override
  State<_FactsForm> createState() => _FactsFormState();
}

class _FactsDraft {
  _FactsDraft(this.kind, this.selected);
  String kind;
  final Set<String> selected;
  bool dirty = false;
}

class _FactsFormState extends ScopedEditorState<_FactsForm, _FactsDraft> {
  @override
  _FactsDraft createDraft() => _FactsDraft(
    widget.incident['kind'] as String,
    Set<String>.from(
      (widget.incident['proposal'] as Map)['studentIds'] as List,
    ),
  );

  final reason = TextEditingController();
  bool get locked => (widget.incident['eligibility'] as Map)['locked'] == true;
  late final title = TextEditingController(
    text: widget.incident['title'] as String,
  );
  late final description = TextEditingController(
    text: widget.incident['description'] as String? ?? '',
  );

  @override
  void dispose() {
    reason.dispose();
    title.dispose();
    description.dispose();
    super.dispose();
  }

  void changed(String _) => editor.edit((draft) => draft.dirty = true);

  Future<void> save() async {
    final proposal = <String, dynamic>{
      ...Map<String, dynamic>.from(widget.incident['proposal'] as Map),
      'title': title.text,
      'description': description.text.trim().isEmpty ? null : description.text,
      'kind': draft.kind,
      'studentIds': draft.selected.toList(),
    };
    final saved = await widget.controller.save(
      widget.incident,
      proposal,
      reason: locked ? reason.text.trim() : null,
    );
    if (!saved || !mounted || !editor.isCurrent) return;
    editor.edit((draft) => draft.dirty = false);
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) await closeWorkspaceSheet(context);
  }

  @override
  Widget buildEditor(BuildContext context) => LWatch(() {
    final c = widget.controller;
    final busy = c.busy.value;
    return LeaveGuard(
      dirty: draft.dirty,
      busy: busy,
      child: SheetForm(
        action: FilledButton(
          onPressed:
              busy ||
                  title.text.trim().isEmpty ||
                  (locked && reason.text.trim().isEmpty)
              ? null
              : save,
          child: Text(
            locked ? context.tr.workflowRequestCorrection : context.tr.save,
          ),
        ),
        children: [
          IncidentKindChoices(
            selected: draft.kind,
            onSelected: (kind) => editor.edit((draft) {
              draft.kind = kind;
              draft.dirty = true;
            }),
          ),
          TextField(
            controller: title,
            onChanged: changed,
            decoration: InputDecoration(
              labelText: context.tr.workflowIncidentTitle,
            ),
          ),
          TextField(
            controller: description,
            onChanged: changed,
            minLines: 3,
            maxLines: 8,
            decoration: InputDecoration(
              labelText: context.tr.workflowIncidentFacts,
              alignLabelWithHint: true,
            ),
          ),
          if (locked)
            TextField(
              controller: reason,
              onChanged: changed,
              minLines: 2,
              maxLines: 5,
              decoration: InputDecoration(
                labelText: context.tr.marksCorrectionReason,
                alignLabelWithHint: true,
              ),
            ),
          if (c.message.value.isNotEmpty)
            MobileNote(icon: Icons.info_outline, text: c.message.value),
          MobileSectionTitle(
            title: words(context, 'Élèves concernés', 'Students involved'),
          ),
          PupilPicker(
            pupils: c.students.value,
            selected: draft.selected,
            onChanged: busy
                ? null
                : (id) => editor.edit((draft) {
                    draft.dirty = true;
                    if (!draft.selected.remove(id)) draft.selected.add(id);
                  }),
          ),
        ],
      ),
    );
  });
}

class _FollowUpForm extends StatefulWidget {
  const _FollowUpForm({required this.controller, required this.incidentId});

  final TeacherDisciplineController controller;
  final String incidentId;

  @override
  State<_FollowUpForm> createState() => _FollowUpFormState();
}

class _FollowUpFormState extends ScopedEditorState<_FollowUpForm, String> {
  @override
  String createDraft() => '';
  final text = TextEditingController();

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  Future<void> save() async {
    final saved = await widget.controller.followUp(widget.incidentId, draft);
    if (!saved || !mounted || !editor.isCurrent) return;
    editor.replace('');
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) await closeWorkspaceSheet(context);
  }

  @override
  Widget buildEditor(BuildContext context) => LWatch(() {
    final busy = widget.controller.busy.value;
    return LeaveGuard(
      dirty: draft.trim().isNotEmpty,
      busy: busy,
      child: SheetForm(
        action: FilledButton(
          onPressed: busy || draft.trim().isEmpty ? null : save,
          child: Text(context.tr.save),
        ),
        children: [
          TextField(
            controller: text,
            autofocus: true,
            minLines: 4,
            maxLines: 10,
            onChanged: editor.replace,
            decoration: InputDecoration(
              labelText: context.tr.workflowFollowUp,
              alignLabelWithHint: true,
            ),
          ),
          if (widget.controller.message.value.isNotEmpty)
            MobileNote(
              icon: Icons.info_outline,
              text: widget.controller.message.value,
            ),
        ],
      ),
    );
  });
}

/// The four kinds of incident, all in view.
class IncidentKindChoices extends StatelessWidget {
  const IncidentKindChoices({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final String selected;
  final ValueChanged<String>? onSelected;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 4,
    children: [
      for (final kind in [
        ...incidentKinds,
        if (!incidentKinds.contains(selected)) selected,
      ])
        ChoiceChip(
          avatar: Icon(incidentKindIcon(kind), size: 18),
          showCheckmark: false,
          label: Text(incidentKindLabel(context, kind)),
          selected: kind == selected,
          onSelected: onSelected == null ? null : (_) => onSelected!(kind),
        ),
    ],
  );
}

import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/features/students/profile/student_profile_controller.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';

import 'package:levit_flutter/levit_flutter.dart';
import 'incidents_controller.dart';
import 'incident_editor_controller.dart';
part 'incident_editor.dart';

extension _IncidentLabels on StaffLabels {
  String label(String key) => switch (key) {
    'positive' => t('Positif', 'Positive'),
    'minor_infraction' => t('Infraction mineure', 'Minor violation'),
    'major_infraction' => t('Infraction majeure', 'Major violation'),
    'emergency' => t('Urgence', 'Emergency'),
    'Behavior' => t('Comportement', 'Behavior'),
    'Tardiness' => t('Retard', 'Tardiness'),
    'Conflict' => t('Conflit', 'Conflict'),
    'Other' => t('Autre', 'Other'),
    'high' => t('Élevée', 'High'),
    'medium' => t('Moyenne', 'Medium'),
    'low' => t('Faible', 'Low'),
    'class' => t('Classe', 'Class'),
    'severity' => t('Gravité', 'Severity'),
    'category' => t('Catégorie', 'Category'),
    'status' => t('Statut', 'Status'),
    'open' => t('Ouvert', 'Open'),
    'resolved' => t('Résolu', 'Resolved'),
    'cancelled' => t('Annulé', 'Cancelled'),
    'subject' => t('Auteur', 'Subject'),
    'witness' => t('Témoin', 'Witness'),
    'victim' => t('Victime', 'Victim'),
    'create' => t('Ajouter un incident', 'Add incident'),
    'edit' => t('Modifier l’incident', 'Edit incident'),
    'resolve' => t('Résoudre', 'Resolve'),
    'delete' => t('Supprimer', 'Delete'),
    'active' => t('En cours', 'Active'),
    'completed' => t('Terminé', 'Completed'),
    'expired' => t('Expiré', 'Expired'),
    _ => key,
  };
}

Widget _pick(
  String title,
  String? value,
  Map<String, String> options,
  void Function(String?)? change, {
  String? empty,
}) => DropdownButtonFormField<String>(
  key: ValueKey((title, value)),
  initialValue: options.containsKey(value) ? value : null,
  isExpanded: true,
  decoration: InputDecoration(labelText: title),
  items: [
    if (empty != null) DropdownMenuItem(child: Text(empty)),
    for (final e in options.entries)
      DropdownMenuItem(
        value: e.key,
        child: Text(e.value, overflow: TextOverflow.ellipsis),
      ),
  ],
  onChanged: change,
);

class IncidentsPage extends LScopedView<IncidentsController> {
  const IncidentsPage({super.key}) : student = false;
  const IncidentsPage.student({super.key}) : student = true;
  final bool student;
  @override
  void onConfigureScope(LevitScope scope) => scope.put<IncidentsController>(
    () => IncidentsController(
      scope.find<AppShellController>(),
      profile: student ? scope.find<StudentProfileController>() : null,
    ),
  );
  @override
  Widget buildView(BuildContext context, IncidentsController controller) {
    final c = controller, t = context.t, labels = context.labels;
    final action = c.action;
    final editing = action != null && action != 'delete';
    final title = editing
        ? labels.label(action)
        : c.record != null
        ? summary(c.record!)
        : t('Incidents scolaires', 'School incidents');
    final tools = !student && (editing || c.id != null)
        ? IconButton(
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            onPressed: c.busy ? null : c.close,
            icon: const Icon(Icons.close),
          )
        : null;
    Widget body(bool inspect) => result(
      context,
      c,
      (data) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.group,
        children: [
          if (c.busy) const LinearProgressIndicator(),
          if (c.failed)
            Text(
              t(
                'Opération impossible. Réessayez.',
                'Action failed. Try again.',
              ),
              style: TextStyle(color: context.colors.error),
            ),
          if (editing && (student || inspect || c.id == null))
            StaffDialog(
              wide: true,
              onDismiss: c.close,
              child: StaffScrollPage(
                child: DeskPage(
                  title: title,
                  body: _IncidentEditor(action, key: ValueKey(c.uri)),
                ),
              ),
            ),
          if (inspect && c.record != null)
            const _IncidentDetail()
          else ...[
            const _Filters(),
            if (student && data.records.isNotEmpty)
              DeskGroup([
                for (final e in c.counts.entries)
                  if (e.value > 0) Text('${labels.label(e.key)} · ${e.value}'),
              ]),
            if (c.matching.isEmpty)
              DeskEmpty(t('Aucun incident', 'No incidents'))
            else
              const _Records(),
          ],
        ],
      ),
    );
    if (student) return body(false);
    return StaffLayers(
      onClose: c.close,
      panel: c.id == null
          ? null
          : StaffScrollPage(
              child: DeskPage(
                title: c.record == null ? null : summary(c.record!),
                primary: tools,
                body: body(true),
              ),
            ),
      child: SingleChildScrollView(child: DeskPage(body: body(false))),
    );
  }
}

class _Filters extends LView<IncidentsController> {
  const _Filters();
  @override
  Widget buildView(BuildContext context, IncidentsController controller) {
    final c = controller, t = context.t, l = context.labels.label;
    final labels = {
      'class': c.classes,
      'category': {for (final k in categories) k: l(k)},
      'severity': {for (final k in severities) k: l(k)},
      'status': {for (final k in incidentStatuses) k: l(k)},
    };
    final student = c.profile != null;
    final count = c.filters.keys.where((key) => key != 'q').length;
    return DeskCollectionToolbar(
      primary: c.can('DISCIPLINE_CREATE')
          ? FilledButton.icon(
              onPressed: () => c.form('create'),
              icon: const Icon(Icons.add, size: Desk.icon),
              label: Text(l('create')),
            )
          : null,
      summary: context.labels.resultCount(c.matching.length),
      search: student
          ? null
          : DeskSearchField(
              field: c.search,
              onChanged: c.input,
              submit: c.commit,
              label: t('Élève ou incident', 'Student or incident'),
            ),
      resetLabel: t('Réinitialiser les filtres', 'Reset filters'),
      reset: count > 0 ? c.resetFacets : null,
      filter: student
          ? null
          : DeskFilterMenu(
              label: t('Filtrer', 'Filter'),
              active: count,
              children: [
                DeskFilterPanel(
                  child: DeskGroup([
                    for (final e in labels.entries)
                      if (e.value.isNotEmpty)
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 205),
                          child: _pick(
                            l(e.key),
                            c.filters[e.key],
                            e.value,
                            (v) => c.filter(e.key, v),
                            empty: t('Tous', 'All'),
                          ),
                        ),
                  ]),
                ),
              ],
            ),
      menu: student
          ? null
          : DeskCollectionMenu(
              label: t('Actions du tableau', 'Table actions'),
              commands: {
                t('Exporter les résultats CSV', 'Export matching CSV'):
                    c.matching.isEmpty ? null : c.export,
              },
            ),
    );
  }
}

class _Records extends LView<IncidentsController> {
  const _Records();
  @override
  Widget buildView(BuildContext context, IncidentsController controller) {
    final c = controller, t = context.t;
    final student = c.profile != null;
    final rows = c.matching;
    return DeskPanel(
      children: [
        for (final row in rows) ...[
          if (row != rows.first) const Divider(height: 1),
          InkWell(
            onTap: student ? null : () => c.open(row),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Desk.related,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        summary(row),
                        style: context.type.titleMedium,
                      ),
                    ),
                    if (!student) const Icon(Icons.chevron_right),
                  ],
                ),
                if (!student && c.names(row).isNotEmpty) Text(c.names(row)),
                _Summary(row),
                if (student)
                  DeskGroup([
                    TextButton.icon(
                      onPressed: c.busy
                          ? null
                          : () =>
                                c.perform('pdf', row, context.labels.language),
                      icon: const Icon(
                        Icons.picture_as_pdf_outlined,
                        size: Desk.icon,
                      ),
                      label: Text(t('Rapport PDF', 'PDF report')),
                    ),
                    if (c.issued == row['id'])
                      Text(t('Rapport demandé', 'Report requested')),
                  ]),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Summary extends LView<IncidentsController> {
  const _Summary(this.item);
  final Json item;
  @override
  Widget buildView(BuildContext context, IncidentsController controller) {
    final labels = context.labels;
    return DeskGroup([
      Text(SchoolDates.displayDate(incidentDate(item), labels.language)),
      Text(labels.label(category(item))),
      Text(labels.label(severity(item))),
      DeskStatus(
        labels.label(item['status']),
        tone: item['status'] == 'resolved'
            ? DeskTone.success
            : DeskTone.neutral,
      ),
    ]);
  }
}

class _IncidentDetail extends LView<IncidentsController> {
  const _IncidentDetail();
  @override
  Widget buildView(BuildContext context, IncidentsController controller) {
    final c = controller,
        r = controller.record!,
        t = context.t,
        l = context.labels.label;
    Widget button(String key) => OutlinedButton(
      onPressed: c.busy ? null : () => c.form(key),
      child: Text(l(key)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.group,
      children: [
        _Summary(r),
        if (c.action == 'delete')
          StaffDialog(
            scroll: true,
            onDismiss: c.close,
            child: DeskPanel(
              children: [
                Text(
                  t('Supprimer cet incident ?', 'Delete this incident?'),
                  style: context.type.titleMedium,
                ),
                DeskGroup([
                  TextButton(
                    onPressed: c.busy ? null : c.close,
                    child: Text(t('Annuler', 'Cancel')),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: context.colors.error,
                      foregroundColor: context.colors.onError,
                    ),
                    onPressed: c.busy
                        ? null
                        : () => c.perform('delete', r, context.labels.language),
                    child: Text(l('delete')),
                  ),
                ]),
              ],
            ),
          )
        else
          DeskGroup([
            if (c.can('DISCIPLINE_MANAGE')) button('edit'),
            if (!c.resolved && c.can('DISCIPLINE_VALIDATE')) ...[
              OutlinedButton(
                onPressed: c.busy
                    ? null
                    : () => c.perform('takeover', r, context.labels.language),
                child: Text(t('Prendre en charge', 'Take over')),
              ),
              button('resolve'),
            ],
            if (c.can('DISCIPLINE_MANAGE'))
              TextButton(
                onPressed: c.busy ? null : () => c.form('delete'),
                child: Text(l('delete')),
              ),
          ]),
        if (r['description'] != null && summary(r) != r['description'])
          Text(r['description']),
        DeskPanel(
          children: [
            DeskCollectionToolbar(
              heading: t('Élèves impliqués', 'Students involved'),
              summary: context.labels.resultCount(participants(r).length),
            ),
            if (participants(r).isEmpty)
              Text(t('Aucun élève associé.', 'No students linked.')),
            for (final link in participants(r))
              Text(
                [
                  c.student(link['studentId']),
                  l(link['role']),
                  if (link['notes'] != null) link['notes'],
                ].join(' · '),
              ),
            if (c.data!.sanctions.isNotEmpty) ...[
              DeskCollectionToolbar(
                heading: t('Mesures disciplinaires', 'Disciplinary actions'),
                summary: context.labels.resultCount(c.data!.sanctions.length),
              ),
              for (final s in c.data!.sanctions)
                Text(
                  [
                    s['actionName'] ?? s['disciplinaryActionId'],
                    c.student(s['studentId']),
                    if (s['status'] != null) l(s['status']),
                    if (s['startsAt'] != null) s['startsAt'],
                    if (s['endsAt'] != null) s['endsAt'],
                    if (s['notes'] != null) s['notes'],
                  ].join(' · '),
                ),
            ],
          ],
        ),
        DeskPanel(
          children: [
            Text(
              t('Historique et suivi', 'History and follow-up'),
              style: context.type.titleMedium,
            ),
            if (r['reporterId'] != null)
              Text(
                [t('Signalé par', 'Reported by'), r['reporterId']].join(' · '),
              ),
            if (r['lessonSessionId'] != null)
              Text([t('Séance', 'Lesson'), r['lessonSessionId']].join(' · ')),
            if (r['resolvedAt'] != null)
              Text(
                [
                  l('resolved'),
                  r['resolvedAt'],
                  if (r['resolvedByStaffId'] != null) r['resolvedByStaffId'],
                ].join(' · '),
              ),
            if (r['resolutionNotes'] != null) Text(r['resolutionNotes']),
          ],
        ),
      ],
    );
  }
}

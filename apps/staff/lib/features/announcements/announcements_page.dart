import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'announcement_action_controller.dart';
import 'announcement_records.dart';
import 'announcements_controller.dart';

part 'announcement_form.dart';
part 'announcement_detail.dart';

extension _Words on StaffLabels {
  String word(String value) => switch (value) {
    'all' => t('Tous', 'All'),
    'normal' => t('Normale', 'Normal'),
    'important' => t('Importante', 'Important'),
    'urgent' => t('Urgente', 'Urgent'),
    'priority' => t('Priorité', 'Priority'),
    'status' => t('Statut', 'Status'),
    'school' => t('Toute l’école', 'Entire school'),
    'all_students' => t('Tous les élèves', 'All students'),
    'all_staff' => t('Tout le personnel', 'All staff'),
    'all_guardians' => t('Tous les tuteurs', 'All guardians'),
    'staff_member' => t('Membre du personnel', 'Staff member'),
    'guardian' => t('Tuteur', 'Guardian'),
    'student' => t('Élève', 'Student'),
    'grade_level' => t('Niveau', 'Grade level'),
    'class_group' => t('Classe', 'Class'),
    'sent' => t('Envoyé', 'Sent'),
    'read' => t('Lu', 'Read'),
    'failed' => t('Échec', 'Failed'),
    'pending' => t('En attente', 'Pending'),
    'archived' => t('Archivée', 'Archived'),
    'draft' || 'published' => status(value),
    _ => value,
  };
  String date(String value) {
    final parsed = DateTime.tryParse(value)?.toLocal();
    return parsed == null
        ? '—'
        : DateFormat.yMMMd(language).add_Hm().format(parsed);
  }

  String targets(int n) => n == 1
      ? t('1 destinataire', '1 recipient')
      : t('$n destinataires', '$n recipients');
  String target(Json r, String? label) {
    final kind = word(r['targetKind']);
    return r['targetId'] == null ? kind : '$kind · ${label ?? r['targetId']}';
  }
}

class _Choice extends StatelessWidget {
  const _Choice(this.label, this.value, this.options, this.onChanged);
  final String label, value;
  final List<String> options;
  final ValueChanged<String?>? onChanged;
  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
    key: ValueKey((label, value)),
    decoration: InputDecoration(labelText: label),
    isExpanded: true,
    initialValue: value,
    items: [
      for (final v in options)
        DropdownMenuItem(
          value: v,
          child: Text(context.labels.word(v), overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: onChanged,
  );
}

class AnnouncementsPage extends LScopedView<AnnouncementsController> {
  const AnnouncementsPage({super.key});
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(() => AnnouncementsController(scope.find<AppShellController>()));
  }

  @override
  Widget buildView(BuildContext context, AnnouncementsController controller) {
    final c = controller;
    final t = context.t;
    return result(context, c, (_) {
      final request = c.request;
      if (request == null &&
          (c.modal != null || c.selected != null && c.item == null)) {
        return SingleChildScrollView(
          child: DeskPage(
            reading: true,
            title: t('Annonce indisponible', 'Announcement unavailable'),
            body: Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: c.modal == null ? c.back : c.closeAction,
                child: Text(t('Retour', 'Back')),
              ),
            ),
          ),
        );
      }
      final item = c.item;
      final items = c.matched;
      final n = items.length;
      return StaffLayers(
        panel: item == null ? null : _Detail(item, key: ValueKey(item)),
        onClose: c.back,
        dialog: request == null
            ? null
            : AnnouncementForm(request, key: ValueKey(request)),
        onCancel: c.closeAction,
        child: SingleChildScrollView(
          key: const PageStorageKey('announcements'),
          controller: c.scroll,
          child: DeskPage(
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Desk.inset,
              children: [
                DeskCollectionToolbar(
                  resetLabel: t('Réinitialiser les filtres', 'Reset filters'),
                  reset: c.additionalFilterCount > 0
                      ? () => c.filter(stage: 'all', level: 'all')
                      : null,
                  primary: c.manage
                      ? FilledButton.icon(
                          onPressed: () => c.open(AnnouncementAction.create),
                          icon: const Icon(Icons.add, size: Desk.icon),
                          label: Text(
                            t('Nouvelle annonce', 'New announcement'),
                          ),
                        )
                      : null,
                  search: DeskSearchField(
                    field: c.search,
                    label: t('Rechercher une annonce', 'Search announcements'),
                    onChanged: c.type,
                    submit: c.submit,
                  ),

                  filter: DeskFilterMenu(
                    label: t('Filtrer', 'Filter'),
                    active: c.additionalFilterCount,
                    children: [
                      DeskFilterChoice(
                        label: context.labels.word('status'),
                        value: c.status,
                        values: {
                          for (final k in ['all', ...stages])
                            k: context.labels.word(k),
                        },
                        onChanged: (v) => c.filter(stage: v),
                      ),
                      DeskFilterChoice(
                        label: context.labels.word('priority'),
                        value: c.priority,
                        values: {
                          for (final k in ['all', ...priorities])
                            k: context.labels.word(k),
                        },
                        onChanged: (v) => c.filter(level: v),
                      ),
                    ],
                  ),
                  summary: n == 1
                      ? t('1 annonce', '1 announcement')
                      : t('$n annonces', '$n announcements'),
                  menu: DeskCollectionMenu(
                    commands: {
                      t('Actualiser', 'Refresh'): c.refresh,
                      if (items.isNotEmpty)
                        t('Exporter en CSV', 'Export CSV'): c.export,
                    },
                    label: t('Actions du tableau', 'Table actions'),
                  ),
                ),
                if (items.isEmpty)
                  Text(
                    c.filtered
                        ? t(
                            'Aucune annonce ne correspond à vos critères.',
                            'No announcements match these filters.',
                          )
                        : t(
                            'Aucune annonce pour le moment.',
                            'No announcements yet.',
                          ),
                  )
                else ...[
                  const Divider(height: 1),
                  for (final row in items.take(c.limit)) ...[
                    InkWell(
                      onTap: () => c.view(row['id']),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: Desk.related,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                spacing: Desk.micro,
                                children: [
                                  Text(
                                    row['title'],
                                    style: context.type.titleMedium,
                                  ),
                                  if (row['content'] != row['title'])
                                    Text(
                                      row['content'],
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: context.type.bodyMedium,
                                    ),
                                  _Summary(row, count: true),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right, size: Desk.icon),
                          ],
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                  ],
                  if (n > c.limit)
                    TextButton(
                      onPressed: c.more,
                      child: Text(t('Afficher la suite', 'Show more')),
                    ),
                ],
              ],
            ),
          ),
        ),
      );
    });
  }
}

class _Summary extends StatelessWidget {
  const _Summary(this.row, {this.count = false});
  final Json row;
  final bool count;
  @override
  Widget build(BuildContext context) {
    final l = context.labels;
    return DefaultTextStyle(
      style: context.type.bodySmall!.copyWith(
        color: context.colors.onSurfaceVariant,
      ),
      child: DeskGroup([
        Text(
          l.word(row['status']),
          style: context.type.labelMedium?.copyWith(
            color: context.colors.primary,
          ),
        ),
        Text(
          l.word(row['priority']),
          style: row['priority'] == 'urgent'
              ? TextStyle(color: context.colors.error)
              : null,
        ),
        Text(l.date(dateOf(row))),
        if (count) Text(l.targets(audience(row).length)),
      ]),
    );
  }
}

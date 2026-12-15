import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/message_date.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'school_messages_controller.dart';
import 'conversation_controller.dart';

part 'conversation_page.dart';

extension _Words on StaffLabels {
  String label(String key) => switch (key) {
    'participants' => 'Participants',
    'activity' => t('Activité récente', 'Recent activity'),
    'status' => t('Statut', 'Status'),
    'order' => t('Tri', 'Order'),
    'type' => t('Destination', 'Destination'),
    'all' => t('Tous', 'All'),
    'teacher' => t('Enseignant', 'Teacher'),
    'school' => t('École', 'School'),
    'awaiting_school' => t('En attente de l’école', 'Awaiting school'),
    'awaiting_guardian' => t('En attente du tuteur', 'Awaiting guardian'),
    'resolved' => t('Résolu', 'Resolved'),
    'latest' => t('Plus récents', 'Latest'),
    'oldest_awaiting' => t(
      'En attente depuis le plus longtemps',
      'Longest awaiting',
    ),
    _ => key,
  };
  String state(Json item) => item['destination'] == 'teacher'
      ? t('Consultation uniquement', 'Review only')
      : label(item['status']);
  String participants(Json item) => [
    item['guardianName'],
    item['studentName'],
    item['teacherName'],
  ].whereType<String>().join(' · ');
}

class SchoolMessagesPage extends LScopedView<SchoolMessagesController> {
  const SchoolMessagesPage({super.key});
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => SchoolMessagesController(
        scope.find<AppShellController>(),
        scope.find<ShellDataController>(),
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, SchoolMessagesController controller) {
    final c = controller;
    final t = context.t;
    final l = context.labels;
    if (!c.canLoad) {
      return Center(child: Text(t('Accès refusé', 'Access denied')));
    }
    if (c.selected case final id?) {
      return ConversationPageView(id, key: ValueKey(id));
    }
    return SingleChildScrollView(
      key: const PageStorageKey('school-messages'),
      controller: c.scroll,
      child: DeskPage(
        title: t('Messages de l’école', 'School messages'),
        refresh: IconButton(
          onPressed: c.refresh,
          tooltip: t('Actualiser', 'Refresh'),
          icon: const Icon(Icons.refresh, size: Desk.icon),
        ),
        primary: TextButton.icon(
          onPressed: c.toggleTools,
          icon: const Icon(Icons.view_column_outlined, size: Desk.icon),
          label: Text(t('Colonnes', 'Columns')),
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Desk.inset,
          children: [
            if (c.tools)
              DeskGroup([
                for (final key in SchoolMessagesController.optional)
                  FilterChip(
                    label: Text(l.label(key)),
                    selected: c.columns.contains(key),
                    onSelected: (_) => c.column(key),
                  ),
                TextButton(
                  onPressed: () => c.column(null),
                  child: Text(t('Colonnes par défaut', 'Reset columns')),
                ),
              ]),
            const _MessageFilters(),
            result(context, c, (page) {
              final count = page.total;
              if (page.items.isEmpty) {
                return Text(
                  c.filtered
                      ? t(
                          'Aucune conversation ne correspond à ces critères.',
                          'No conversations match these filters.',
                        )
                      : t(
                          'Aucune conversation pour le moment.',
                          'No conversations yet.',
                        ),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DeskGroup([
                    Text(
                      count == 1 ? '1 conversation' : '$count conversations',
                      style: context.type.titleSmall,
                    ),
                    if (page.unread > 0)
                      Text(
                        t('${page.unread} non lues', '${page.unread} unread'),
                        style: TextStyle(color: context.colors.primary),
                      ),
                  ]),
                  const SizedBox(height: Desk.related),
                  const Divider(height: 1),
                  for (final row in page.items) ...[
                    InkWell(
                      onTap: () => c.navigate(row['id']),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: Desk.inset,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: Desk.micro,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    row['subject'],
                                    style: context.type.titleMedium,
                                  ),
                                ),
                                if (row['unread'] == true)
                                  DeskStatus(
                                    t('Non lu', 'Unread'),
                                    tone: DeskTone.info,
                                  ),
                                const Icon(
                                  Icons.chevron_right,
                                  size: Desk.icon,
                                ),
                              ],
                            ),
                            if (c.columns.contains('participants'))
                              Text(
                                l.participants(row),
                                style: context.type.labelLarge,
                              ),
                            if (row['lastMessage'] != row['subject'])
                              Text(
                                row['lastMessage'],
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            DefaultTextStyle(
                              style: context.type.bodySmall!.copyWith(
                                color: context.colors.onSurfaceVariant,
                              ),
                              child: DeskGroup([
                                Text(l.label(row['destination'])),
                                if (c.columns.contains('status'))
                                  Text(l.state(row)),
                                if (c.columns.contains('activity'))
                                  Text(l.timestamp(row['updatedAt'])),
                              ]),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                  ],
                  if (c.failed)
                    Text(
                      t(
                        'Impossible de charger la suite.',
                        'Could not load more conversations.',
                      ),
                    ),
                  if (page.offset < count)
                    TextButton(
                      onPressed: c.loading ? null : c.more,
                      child: Text(
                        c.failed
                            ? t('Réessayer', 'Retry')
                            : t('Afficher la suite', 'Show more'),
                      ),
                    ),
                ],
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _MessageFilters extends LView<SchoolMessagesController> {
  const _MessageFilters();
  @override
  Widget buildView(BuildContext context, SchoolMessagesController controller) {
    final c = controller;
    final t = context.t;
    final f = c.filters;
    final l = context.labels;
    Widget facet(
      String key,
      String value,
      List<String> options,
      ValueChanged<String?> change,
    ) => ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: Desk.facet + Desk.inset),
      child: DropdownButtonFormField<String>(
        key: ValueKey((key, value)),
        isExpanded: true,
        initialValue: value,
        itemHeight: null,
        decoration: InputDecoration(labelText: l.label(key)),
        items: [
          for (final option in options)
            DropdownMenuItem(value: option, child: Text(l.label(option))),
        ],
        onChanged: change,
      ),
    );
    return DeskGroup([
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: Desk.search),
        child: DeskSearchField(
          field: c.search,
          label: t('Rechercher', 'Search conversations'),
          onChanged: c.type,
          submit: c.submit,
        ),
      ),
      facet('type', f.destination, c.destinations, (v) => c.apply(type: v)),
      facet('status', f.status, statuses, (v) => c.apply(status: v)),
      facet('order', f.order, orders, (v) => c.apply(order: v)),
      if (c.filtered)
        TextButton(
          onPressed: () => c.apply(reset: true),
          child: Text(t('Réinitialiser', 'Reset')),
        ),
    ]);
  }
}

import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/controllers/paged_records_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:edaya_staff/common/message_date.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'inbox_records.dart';
import 'personal_inbox_controller.dart';

extension _Labels on StaffLabels {
  String label(String field) => switch (field) {
    'sender' => t('Expéditeur', 'Sender'),
    'type' => t('Type', 'Type'),
    'received' => t('Reçu le', 'Received'),
    'status' => t('Statut', 'Status'),
    'unread' => t('Non lu', 'Unread'),
    'read' => t('Lu', 'Read'),
    'announcement' => t('Annonce', 'Announcement'),
    'notification' => 'Notification',
    'restricted' => t('Accès restreint', 'Restricted'),
    'unavailable' => t('Indisponible', 'Unavailable'),
    _ => t('Non renseigné', 'Not provided'),
  };
  String sender(Json r) => r['senderName'] ?? label(r['senderState'] ?? '');
  String type(Json r) =>
      label(r['announcementId'] != null ? 'announcement' : 'notification');
}

class PersonalInboxPage extends LScopedView<PersonalInboxController> {
  const PersonalInboxPage({super.key});
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(() => PersonalInboxController(scope.find<AppShellController>()));
  }

  @override
  Widget buildView(BuildContext context, PersonalInboxController controller) {
    final c = controller;
    final t = context.t;
    if (c.selected case final id?) return _Message(id, key: ValueKey(id));
    return SingleChildScrollView(
      key: const PageStorageKey('personal-inbox'),
      controller: c.scroll,
      child: DeskPage(
        title: t('Ma boîte de réception', 'Personal inbox'),
        refresh: IconButton(
          tooltip: t('Actualiser', 'Refresh'),
          icon: const Icon(Icons.refresh, size: Desk.icon),
          onPressed: c.refresh,
        ),
        primary: TextButton.icon(
          onPressed: c.toggleColumns,
          icon: const Icon(Icons.view_column_outlined, size: Desk.icon),
          label: Text(t('Colonnes', 'Columns')),
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Desk.inset,
          children: [
            const _Filters(),
            result(context, c, (page) {
              final n = page.items.length;
              final count = page.total ?? n;
              if (n == 0) {
                return Text(
                  c.filtered || c.filters.search.isNotEmpty
                      ? t(
                          'Aucun message ne correspond à ces critères.',
                          'No messages match these filters.',
                        )
                      : t('Aucun message pour le moment.', 'No messages yet.'),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    n == count
                        ? '$n ${n == 1 ? "message" : "messages"}'
                        : t('$n sur $count messages', '$n of $count messages'),
                    style: context.type.titleSmall,
                  ),
                  const SizedBox(height: Desk.related),
                  const _Row.header(),
                  const Divider(height: 1),
                  for (final item in page.items) ...[
                    _Row(item),
                    const Divider(height: 1),
                  ],
                  if (c.more == Continuation.failed)
                    Text(
                      t(
                        'Impossible de charger la suite.',
                        'Could not load more messages.',
                      ),
                      style: TextStyle(color: context.colors.error),
                    ),
                  if (page.next != null)
                    Center(
                      child: TextButton(
                        onPressed: c.more == Continuation.loading
                            ? null
                            : c.loadMore,
                        child: Text(switch (c.more) {
                          Continuation.loading => t('Chargement…', 'Loading…'),
                          Continuation.failed => t('Réessayer', 'Retry'),
                          _ => t('Charger plus', 'Load more'),
                        }),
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

class _Filters extends LView<PersonalInboxController> {
  const _Filters();
  @override
  Widget buildView(BuildContext context, PersonalInboxController controller) {
    final c = controller;
    final t = context.t;
    final l = context.labels;
    final filters = c.filters;
    final available = MediaQuery.sizeOf(context).width - 2 * context.inset;
    final facet =
        available < Desk.phone &&
            MediaQuery.textScalerOf(context).scale(14) <= 16
        ? ((available - Desk.related) / 2).clamp(Desk.column, Desk.facet)
        : Desk.facet;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Desk.related,
      children: [
        if (c.editingColumns)
          DeskGroup([
            for (final key in PersonalInboxController.optional)
              FilterChip(
                selected: c.columns.contains(key),
                label: Text(l.label(key)),
                onSelected: (_) => c.column(key),
              ),
            TextButton(
              onPressed: () => c.column(null),
              child: Text(t('Colonnes par défaut', 'Reset columns')),
            ),
          ]),
        DeskGroup([
          ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: Desk.search + Desk.actions,
            ),
            child: DeskSearchField(
              field: c.input,
              label: t('Rechercher des messages', 'Search messages'),
              onChanged: c.type,
              submit: c.search,
            ),
          ),
          if (filters.search.isNotEmpty)
            IconButton(
              tooltip: t('Effacer la recherche', 'Clear search'),
              onPressed: c.clear,
              icon: const Icon(Icons.close, size: Desk.icon),
            ),
          for (final (key, value, options) in [
            ('status', filters.status, statuses),
            ('type', filters.type, types),
          ])
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: facet.toDouble()),
              child: DropdownButtonFormField<String>(
                key: ValueKey((key, value)),
                initialValue: value ?? 'all',
                isExpanded: true,
                decoration: InputDecoration(labelText: l.label(key)),
                items: [
                  DropdownMenuItem(value: 'all', child: Text(t('Tous', 'All'))),
                  for (final option in options)
                    DropdownMenuItem(
                      value: option,
                      child: Text(
                        l.label(option),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) => c.facet(key, v == 'all' ? null : v),
              ),
            ),
          if (c.filtered)
            TextButton(
              onPressed: c.reset,
              child: Text(t('Réinitialiser les filtres', 'Reset filters')),
            ),
        ]),
      ],
    );
  }
}

class _Row extends LView<PersonalInboxController> {
  const _Row(this.item);
  const _Row.header() : item = null;
  final Json? item;
  @override
  Widget buildView(BuildContext context, PersonalInboxController controller) {
    final c = controller;
    final l = context.labels;
    final cols = c.columns;
    final record = item;
    final secondary = context.type.bodySmall?.copyWith(
      color: context.colors.onSurfaceVariant,
    );
    final fields = [
      for (final key in ['status', 'type', 'sender', 'received'])
        if (cols.contains(key)) key,
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final wide =
            box.maxWidth > Desk.maxReading &&
            MediaQuery.textScalerOf(context).scale(14) <= 16;
        Widget layout(Widget subject, Widget Function(String) cell) => Row(
          spacing: Desk.related,
          children: [
            Expanded(flex: 3, child: subject),
            for (final key in fields)
              Expanded(flex: key == 'received' ? 2 : 1, child: cell(key)),
            SizedBox(
              width: Desk.icon,
              child: record == null
                  ? null
                  : const Icon(Icons.chevron_right, size: Desk.icon),
            ),
          ],
        );
        if (record == null) {
          if (!wide) return const SizedBox.shrink();
          return ColoredBox(
            color: context.colors.surfaceContainerLow,
            child: Padding(
              padding: const EdgeInsets.all(Desk.related),
              child: layout(
                Text(context.t('Objet', 'Subject'), style: secondary),
                (key) => Text(l.label(key), style: secondary),
              ),
            ),
          );
        }
        final unread = record['status'] == 'sent';
        final subject = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Desk.micro,
          children: [
            Text(
              record['title'],
              style: unread ? context.type.titleSmall : context.type.bodyMedium,
            ),
            if (record['body'] != record['title'])
              Text(
                record['body'],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: secondary,
              ),
          ],
        );
        Widget cell(String key) => switch (key) {
          'status' => DeskStatus(
            l.label(unread ? 'unread' : 'read'),
            tone: unread ? DeskTone.info : DeskTone.neutral,
          ),
          'sender' => Text(
            wide
                ? l.sender(record)
                : '${l.label("sender")} · ${l.sender(record)}',
            style: secondary,
          ),
          'received' => Text(l.timestamp(record['sentAt']), style: secondary),
          _ => Text(l.type(record), style: secondary),
        };
        return Semantics(
          button: true,
          child: InkWell(
            focusNode: c.focus(record['id']),
            onTap: () => c.open(record['id']),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                vertical: Desk.inset,
                horizontal: Desk.related,
              ),
              child: wide
                  ? layout(subject, cell)
                  : Row(
                      spacing: Desk.related,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: Desk.related,
                            children: [
                              subject,
                              if (fields.isNotEmpty)
                                DeskGroup(fields.map(cell).toList()),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right, size: Desk.icon),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }
}

class _Message extends LScopedView<InboxMessageController> {
  const _Message(this.id, {super.key});
  final String id;
  @override
  List<Object?> get args => [id];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => InboxMessageController(scope.find<PersonalInboxController>(), id),
    );
  }

  @override
  Widget buildView(BuildContext context, InboxMessageController controller) {
    final c = controller;
    final l = context.labels;
    final t = context.t;
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): c.back},
      child: Focus(
        autofocus: true,
        child: SingleChildScrollView(
          child: DeskPage(
            reading: true,
            title: c.data?['title'] ?? 'Message',
            primary: TextButton.icon(
              onPressed: c.writing ? null : c.back,
              icon: const Icon(Icons.arrow_back, size: Desk.icon),
              label: Text(t('Réception', 'Inbox')),
            ),
            body: result(context, c, (item) {
              final facts = {
                l.label('sender'): l.sender(item),
                t('Destinataire', 'Recipient'):
                    '${c.recipient} · ${t("Personnel", "Staff")}',
                l.label('received'): l.timestamp(item['sentAt']),
                if (item['readAt'] != null)
                  t('Lu le', 'Read at'): l.timestamp(item['readAt']),
              };
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: Desk.group,
                children: [
                  DeskGroup([
                    Text(l.type(item), style: context.type.titleSmall),
                    DeskStatus(
                      l.label(c.unread ? 'unread' : item['status']),
                      tone: c.unread ? DeskTone.info : DeskTone.neutral,
                    ),
                    if (c.canMark)
                      FilledButton.icon(
                        onPressed: c.writing ? null : c.markRead,
                        icon: const Icon(
                          Icons.mark_email_read_outlined,
                          size: Desk.icon,
                        ),
                        label: Text(t('Marquer comme lu', 'Mark as read')),
                      ),
                  ]),
                  if (c.failed)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        t(
                          'Impossible de marquer ce message comme lu.',
                          'Could not mark this message as read.',
                        ),
                        style: TextStyle(color: context.colors.error),
                      ),
                    ),
                  if (item['body'] != item['title'])
                    SelectionArea(
                      child: Text(item['body'], style: context.type.bodyLarge),
                    ),
                  const Divider(height: 1),
                  Wrap(
                    spacing: Desk.section,
                    runSpacing: Desk.inset,
                    children: [
                      for (final entry in facts.entries)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: Desk.micro,
                          children: [
                            Text(
                              entry.key,
                              style: context.type.bodySmall?.copyWith(
                                color: context.colors.onSurfaceVariant,
                              ),
                            ),
                            Text(entry.value),
                          ],
                        ),
                    ],
                  ),
                  if (c.related)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton(
                        onPressed: c.writing ? null : c.announcement,
                        child: Text(t('Voir l’annonce', 'View announcement')),
                      ),
                    ),
                ],
              );
            }),
          ),
        ),
      ),
    );
  }
}

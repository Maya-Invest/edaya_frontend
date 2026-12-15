import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/controllers/paged_records_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'delivery_page.dart';
import 'log_labels.dart';
import 'log_query.dart';
import 'notification_log_controller.dart';

class NotificationLogPage extends LScopedView<NotificationLogController> {
  const NotificationLogPage({super.key});
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => NotificationLogController(scope.find<AppShellController>()),
    );
  }

  @override
  Widget buildView(BuildContext context, NotificationLogController controller) {
    final c = controller;
    final t = context.t;
    if (!c.canLoad) {
      return Center(child: Text(t('Accès refusé', 'Access denied')));
    }
    if (c.selected case final id?) {
      return DeliveryPageView(id, key: ValueKey(id));
    }
    return SingleChildScrollView(
      controller: c.scroll,
      key: const PageStorageKey('notification-log'),
      child: DeskPage(
        title: t('Historique des notifications', 'Notification history'),
        refresh: IconButton(
          icon: const Icon(Icons.refresh, size: Desk.icon),
          tooltip: t('Actualiser', 'Refresh'),
          onPressed: c.refresh,
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Desk.group,
          children: [
            const _Tools(),
            result(context, c, (_) => const _Deliveries()),
          ],
        ),
      ),
    );
  }
}

class _Tools extends LView<NotificationLogController> {
  const _Tools();
  @override
  Widget buildView(BuildContext context, NotificationLogController controller) {
    final c = controller;
    final t = context.t;
    final l = context.labels;
    final q = c.query;
    final count = q.count > 0 ? ' (${q.count})' : '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Desk.inset,
      children: [
        DeskGroup([
          ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: Desk.search + Desk.actions,
            ),
            child: DeskSearchField(
              field: c.source,
              label: t('Rechercher une clé source', 'Search by source key'),
              submit: c.search,
              onChanged: c.type,
            ),
          ),
          if (q.source.isNotEmpty)
            IconButton(
              tooltip: t('Effacer la recherche', 'Clear search'),
              icon: const Icon(Icons.clear),
              onPressed: c.clearSource,
            ),
          for (final tool in LogTools.values)
            OutlinedButton.icon(
              onPressed: () => c.toggle(tool),
              icon: Icon(
                c.panel == tool
                    ? Icons.expand_less
                    : tool == LogTools.filters
                    ? Icons.tune
                    : Icons.view_column_outlined,
                size: Desk.icon,
              ),
              label: Text(
                tool == LogTools.filters
                    ? t('Filtres$count', 'Filters$count')
                    : t('Colonnes', 'Columns'),
              ),
            ),
          if (q.count > 0)
            TextButton(
              onPressed: c.reset,
              child: Text(t('Réinitialiser les filtres', 'Reset filters')),
            ),
        ]),
        if (c.panel == LogTools.columns)
          DeskGroup([
            for (final key in NotificationLogController.optional)
              FilterChip(
                selected: c.visible(key),
                label: Text(
                  key == 'channels'
                      ? t('Canaux', 'Channels')
                      : l.logLabel('filter', key),
                ),
                onSelected: (_) => c.column(key),
              ),
          ]),
        if (c.panel == LogTools.filters) ...[
          DeskGroup([
            for (final entry in LogQuery.options.entries)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: entry.key == 'event' ? Desk.search : Desk.facet,
                ),
                child: DropdownButtonFormField<String>(
                  key: ValueKey((entry.key, q.values[entry.key])),
                  isExpanded: true,
                  initialValue: q.values[entry.key] ?? 'all',
                  decoration: InputDecoration(
                    labelText: l.logLabel('filter', entry.key),
                  ),
                  items: [
                    DropdownMenuItem(
                      value: 'all',
                      child: Text(t('Tous', 'All')),
                    ),
                    for (final option in entry.value)
                      DropdownMenuItem(
                        value: option,
                        child: Text(
                          l.logLabel(
                            entry.key == 'outcome'
                                ? 'confirmationShort'
                                : entry.key,
                            option,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) => c.facet(entry.key, v == 'all' ? null : v),
                ),
              ),
          ]),
          DeskGroup([
            for (final entry in c.dates.entries)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: Desk.facet),
                child: TextField(
                  controller: entry.value,
                  decoration: InputDecoration(
                    labelText: l.logLabel('filter', entry.key),
                    hintText: t('AAAA-MM-JJ', 'YYYY-MM-DD'),
                    errorMaxLines: 3,
                    errorText: c.invalid(entry.key)
                        ? t('Vérifiez la période', 'Check the date range')
                        : null,
                  ),
                  onSubmitted: (_) => c.setDates(),
                ),
              ),
            TextButton(
              onPressed: c.setDates,
              child: Text(t('Appliquer les dates', 'Apply dates')),
            ),
          ]),
          Text(
            t('Dates en heure locale', 'Dates use your local time'),
            style: context.type.bodySmall,
          ),
        ] else if (q.count > 0)
          DeskGroup([
            for (final item in q.values.entries)
              if (item.key != 'source')
                InputChip(
                  label: Text(
                    '${l.logLabel("filter", item.key)} · ${l.logLabel(item.key == "outcome" ? "confirmationShort" : item.key, item.value)}',
                  ),
                  onDeleted: () => c.facet(item.key, null),
                ),
          ]),
      ],
    );
  }
}

class _Deliveries extends LView<NotificationLogController> {
  const _Deliveries();
  @override
  Widget buildView(BuildContext context, NotificationLogController controller) {
    final c = controller;
    final t = context.t;
    final items = c.data!.items;
    final n = items.length;
    if (n == 0) {
      return Text(
        c.query.values.isEmpty
            ? t(
                'Aucun envoi enregistré pour cet établissement.',
                'No deliveries recorded for this school.',
              )
            : t(
                'Aucun envoi ne correspond à ces critères.',
                'No deliveries match these filters.',
              ),
      );
    }
    final recipient = c.visible('recipient');
    final channels = c.visible('channels');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.related,
      children: [
        Text(
          n == 1
              ? t('1 envoi affiché', '1 delivery shown')
              : t('$n envois affichés', '$n deliveries shown'),
          style: context.type.titleSmall,
        ),
        LayoutBuilder(
          builder: (context, box) {
            final wide =
                box.maxWidth >= Desk.railAt &&
                MediaQuery.textScalerOf(context).scale(14) <= 16;
            Widget line([Json? item, int? index]) {
              final l = context.labels;
              final title = item == null ? 'Notification' : l.eventLabel(item);
              final event = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.type.titleSmall),
                  if (item != null && item['detail'] == 'summary_only')
                    Text(
                      t('Résumé uniquement', 'Summary only'),
                      style: context.type.bodySmall,
                    ),
                ],
              );
              final time = Text(
                item == null
                    ? t('Heure', 'Time')
                    : l.logTime(item['createdAt']),
              );
              final kind = Text(
                item == null
                    ? l.logLabel('filter', 'recipient')
                    : l.logLabel('recipient', item['recipientKind']),
              );
              final outcomes = item == null
                  ? Text(t('Canaux', 'Channels'))
                  : _channels(context, item);
              final ordinal = Text(
                index == null ? '#' : '${index + 1}',
                style: context.type.bodySmall,
              );
              return Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: Desk.inset,
                  horizontal: Desk.related,
                ),
                child: Row(
                  spacing: Desk.related,
                  children: [
                    if (wide) ...[
                      SizedBox(width: Desk.section, child: ordinal),
                      Expanded(flex: 3, child: event),
                      Expanded(flex: 2, child: time),
                      if (recipient) Expanded(flex: 2, child: kind),
                      if (channels) Expanded(flex: 3, child: outcomes),
                    ] else
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: Desk.related,
                          children: [
                            Row(
                              spacing: Desk.related,
                              children: [
                                ordinal,
                                Expanded(child: event),
                              ],
                            ),
                            DeskGroup([time, if (recipient) kind]),
                            if (channels) outcomes,
                          ],
                        ),
                      ),
                    SizedBox(
                      width: Desk.icon,
                      child: item == null
                          ? null
                          : const Icon(Icons.chevron_right, size: Desk.icon),
                    ),
                  ],
                ),
              );
            }

            return Column(
              children: [
                if (wide)
                  ColoredBox(
                    color: context.colors.surfaceContainerLow,
                    child: line(),
                  ),
                for (final (i, item) in items.indexed) ...[
                  Semantics(
                    button: true,
                    child: InkWell(
                      onTap: () => c.open(item['id']),
                      child: line(item, i),
                    ),
                  ),
                  const Divider(height: 1),
                ],
              ],
            );
          },
        ),
        if (c.more == Continuation.failed)
          Text(
            t(
              'Échec du chargement de la suite.',
              'Could not load more deliveries.',
            ),
            style: TextStyle(color: context.colors.error),
          ),
        if (c.data!.next != null)
          Align(
            child: OutlinedButton(
              onPressed: c.more == Continuation.loading ? null : c.loadMore,
              child: Text(switch (c.more) {
                Continuation.loading => t('Chargement…', 'Loading…'),
                Continuation.failed => t('Réessayer', 'Retry'),
                _ => t('Charger plus', 'Load more'),
              }),
            ),
          ),
      ],
    );
  }

  Widget _channels(BuildContext context, Json row) {
    final channels = rows(row['channels'] ?? []);
    final l = context.labels;
    if (channels.isEmpty) {
      return Text(
        context.t('Aucun canal enregistré', 'No channel recorded'),
        style: context.type.bodySmall,
      );
    }
    return DeskGroup([
      for (final channel in channels)
        DeskStatus(
          '${l.logLabel("channel", channel["channel"])} · ${l.logLabel("confirmationShort", channel["confirmation"])}',
          tone: deliveryTone(channel['confirmation']),
        ),
    ]);
  }
}

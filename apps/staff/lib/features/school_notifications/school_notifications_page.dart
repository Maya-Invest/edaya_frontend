import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'event_preview.dart';
import 'school_event.dart';
import 'school_notifications_controller.dart';
import 'settings_editor.dart';

class SchoolNotificationsPage
    extends LScopedView<SchoolNotificationsController> {
  const SchoolNotificationsPage({super.key});
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => SchoolNotificationsController(scope.find<AppShellController>()),
    );
  }

  @override
  Widget buildView(
    BuildContext context,
    SchoolNotificationsController controller,
  ) {
    final c = controller;
    final t = context.t;
    if (!c.canLoad) {
      return Center(child: Text(t('Accès refusé', 'Access denied')));
    }
    return result(context, c, (_) {
      final event = c.selected;
      final mode = c.editor;
      return CallbackShortcuts(
        bindings: {
          if (event != null && mode == null)
            const SingleActivator(LogicalKeyboardKey.escape): () =>
                c.open(null),
        },
        child: Focus(
          autofocus: event != null && mode == null,
          child: SingleChildScrollView(
            key: PageStorageKey('notifications-${event?.key ?? mode}'),
            controller: event == null && mode == null ? c.scroll : null,
            child: DeskPage(
              reading: true,
              title:
                  event?.label(context.labels) ??
                  (mode == null ? null : 'Notifications'),

              primary: mode != null
                  ? null
                  : event != null
                  ? TextButton.icon(
                      onPressed: () => c.open(null),
                      icon: const Icon(Icons.arrow_back, size: Desk.icon),
                      label: Text(t('Tous les modèles', 'All templates')),
                    )
                  : null,
              body: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: Desk.group,
                children: [
                  if (mode != null)
                    SettingsEditor(mode, event, key: ValueKey((mode, event))),
                  if (event != null)
                    _Detail(event, key: ValueKey(event))
                  else if (mode == null)
                    const _Templates(),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }
}

class _Templates extends LView<SchoolNotificationsController> {
  const _Templates();
  @override
  Widget buildView(
    BuildContext context,
    SchoolNotificationsController controller,
  ) {
    final c = controller;
    final t = context.t;
    final matches = c.matches(context.labels);
    final locale = c.settings!['defaultLocale'] == 'en'
        ? 'English'
        : 'Français';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        if (c.exported != null)
          Semantics(
            liveRegion: true,
            child: Text(
              c.exported!
                  ? t('Export terminé.', 'Export complete.')
                  : t('Échec de l’export.', 'Export failed.'),
            ),
          ),
        DeskCollectionToolbar(
          resetLabel: t('Réinitialiser les filtres', 'Reset filters'),
          reset: c.channel != null ? () => c.filter(null) : null,
          search: DeskSearchField(
            field: c.search,
            label: t('Rechercher un modèle', 'Search templates'),
            submit: c.submit,
            onChanged: c.type,
          ),
          filter: DeskFilterMenu(
            label: t('Filtrer', 'Filter'),
            active: c.channel == null ? 0 : 1,
            children: [
              DeskFilterChoice(
                label: t('Canal actif', 'Enabled channel'),
                value: c.channel ?? '',
                values: {
                  '': t('Tous', 'All'),
                  for (final k in ['in_app', 'email', 'push', 'sms'])
                    k: channelName(k, context.labels),
                },
                onChanged: (value) => c.filter(value.isEmpty ? null : value),
              ),
            ],
          ),
          summary: context.labels.resultCount(matches.length),
          menu: DeskCollectionMenu(
            commands: {
              t('Actualiser', 'Refresh'): c.refresh,
              t('Langue · $locale', 'Language · $locale'): () =>
                  c.open(null, SettingsEdit.language),
              t('Envois par téléphone', 'Phone delivery'): () =>
                  c.open(null, SettingsEdit.phone),
              t('Exporter en CSV', 'Export CSV'): () =>
                  c.export(context.labels),
            },
            label: t('Actions du tableau', 'Table actions'),
          ),
        ),
        if (c.data?['availability'] != null) const _Availability(),
        if (matches.isEmpty)
          Text(
            t(
              'Aucun modèle ne correspond à ces critères.',
              'No templates match these filters.',
            ),
          ),
        for (final group in EventGroup.values)
          if (matches.any((e) => e.group == group))
            _Group(group, matches.where((e) => e.group == group).toList()),
      ],
    );
  }
}

class _Group extends LView<SchoolNotificationsController> {
  const _Group(this.group, this.events);
  final EventGroup group;
  final List<SchoolEvent> events;

  @override
  Widget buildView(
    BuildContext context,
    SchoolNotificationsController controller,
  ) {
    final c = controller;
    final t = context.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: Desk.related),
          child: Semantics(
            header: true,
            child: Text(
              '${group.label(context.labels)} (${events.length})',
              style: context.type.titleLarge,
            ),
          ),
        ),
        for (final e in events) ...[
          const Divider(height: 1),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  focusNode: c.node(e),
                  onTap: () => c.open(e),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: Desk.inset),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: Desk.micro,
                      children: [
                        Text(
                          e.label(context.labels),
                          style: context.type.titleSmall,
                        ),
                        Text(
                          e
                              .enabled(c.settings!)
                              .map((k) => channelName(k, context.labels))
                              .join(' · '),
                          style: context.type.bodySmall?.copyWith(
                            color: context.colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (!e.invitation)
                IconButton(
                  tooltip: t('Modifier · ${e.fr}', 'Edit · ${e.en}'),
                  onPressed: () => c.open(e, SettingsEdit.event),
                  icon: const Icon(Icons.edit_outlined, size: Desk.icon),
                ),
              IconButton(
                tooltip: t('Aperçu · ${e.fr}', 'Preview · ${e.en}'),
                onPressed: () => c.open(e),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Availability extends LView<SchoolNotificationsController> {
  const _Availability();
  @override
  Widget buildView(
    BuildContext context,
    SchoolNotificationsController controller,
  ) {
    final c = controller;
    final t = context.t;
    final labels = context.labels;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Desk.related,
      children: [
        DeskCollectionToolbar(
          heading: t('Disponibilité des canaux', 'Delivery availability'),
          expanded: c.statusOpen,
          onToggle: c.toggleStatus,
          summary: '${c.healthy}/${c.providers}',
        ),
        if (c.statusOpen) ...[
          for (final purpose in ['business', 'invitation']) ...[
            Text(
              purposeTitle(context, purpose),
              style: context.type.titleSmall,
            ),
            for (final a in c.adapters.where((a) => a['purpose'] == purpose))
              Wrap(
                spacing: Desk.related,
                children: [
                  Text(methodName(a['channel'], labels)),
                  Text(
                    [
                      a['healthy'] == true
                          ? t('Disponible', 'Available')
                          : a['configured'] == true
                          ? t('En panne', 'Unhealthy')
                          : t('Non configuré', 'Not configured'),
                      if (a['configured'] == true && a['reason'] != null)
                        templateLabel(
                          'availabilityReason.${a['reason']}',
                          labels,
                        ),
                      if ((a['recentRejections'] ?? 0) > 0)
                        t(
                          "${a['recentRejections']} refus récents",
                          "${a['recentRejections']} recent rejections",
                        ),
                    ].join(' · '),
                    style: context.type.bodySmall,
                  ),
                ],
              ),
          ],
          if (c.variants.isNotEmpty) ...[
            DeskCollectionToolbar(
              heading: t('Modèles WhatsApp', 'WhatsApp templates'),
              summary: context.labels.resultCount(c.variants.length),
              expanded: c.variantsOpen,
              onToggle: c.toggleVariants,
            ),
            if (c.variantsOpen)
              for (final v in c.variants)
                Text(
                  [
                    SchoolEvent.fromKey(v['key'])?.label(labels) ?? v['key'],
                    if (v['audience'] != null)
                      templateLabel('audience.${v['audience']}', labels),
                    v['locale'],
                    templateLabel('whatsappStatus.${v['status']}', labels),
                  ].join(' · '),
                ),
          ],
        ],
      ],
    );
  }
}

class _Detail extends LView<SchoolNotificationsController> {
  const _Detail(this.event, {super.key});
  final SchoolEvent event;
  @override
  Widget buildView(
    BuildContext context,
    SchoolNotificationsController controller,
  ) {
    final c = controller;
    final t = context.t;
    final active = event.enabled(c.settings!);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        if (c.editor == null) ...[
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Desk.inset,
            children: [
              Text(
                t('Canaux de notification', 'Notification channels'),
                style: context.type.titleLarge,
              ),
              TextButton.icon(
                icon: const Icon(Icons.edit_outlined, size: Desk.icon),
                label: Text(
                  event.invitation
                      ? t('Envois par téléphone', 'Phone delivery')
                      : t('Modifier', 'Edit'),
                ),
                onPressed: () => c.open(
                  event,
                  event.invitation ? SettingsEdit.phone : SettingsEdit.event,
                ),
              ),
            ],
          ),
          if (event.invitation)
            Text(
              t(
                'Les invitations utilisent l’e-mail et les modes d’envoi par téléphone autorisés.',
                'Invitations use email and the allowed phone delivery methods.',
              ),
            ),
          DeskGroup([
            for (final channel in event.supported)
              DeskStatus(
                "${channelName(channel, context.labels)} · ${active.contains(channel) ? t('Activé', 'On') : t('Désactivé', 'Off')}",
                tone: active.contains(channel)
                    ? DeskTone.info
                    : DeskTone.neutral,
              ),
          ]),
          const Divider(height: 1),
        ],
        EventPreview(event, key: ValueKey(event)),
        const Divider(height: 1),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: c.toggleVariables,
            icon: Icon(c.variablesOpen ? Icons.expand_less : Icons.expand_more),
            label: Text(
              "${t('Variables du modèle', 'Template variables')} (${event.variables.length})",
            ),
          ),
        ),
        if (c.variablesOpen)
          SelectionArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Desk.inset,
              children: [
                Text(event.key, style: context.type.labelLarge),
                for (final v in event.variables)
                  Wrap(
                    spacing: Desk.inset,
                    children: [
                      Text(templateLabel('variable.$v', context.labels)),
                      Text('{{$v}}', style: context.type.bodySmall),
                    ],
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

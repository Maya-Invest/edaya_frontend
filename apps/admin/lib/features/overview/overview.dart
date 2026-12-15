import '../../design/edaya.dart';
import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../../session.dart';
import '../../app/workspace_controller.dart';
import '../../app/feature_view.dart';
import '../../routing/routes.dart';
import '../../shared/widgets/components.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import '../../shared/localization/labels.dart';
import 'delivery_chart.dart';

class OverviewController extends FeatureController {
  OverviewController(super.workspace, super.location, this.client);
  final api.PlatformOverview client;

  final _days = LxVar(7);
  int get days => _days.value;
  void changeDays(int next) {
    _days.value = next;
    refresh();
  }

  @override
  Future<Json> read(LevitTaskContext task) async {
    final activity = can('ANALYTICS_READ');
    final attention = [
      'SCHOOL_READ',
      'SUPPORT_READ',
      'OPERATIONS_READ',
    ].any(can);
    final api.PlatformOverview service = client;
    final responses = await Future.wait<Json>([
      if (activity && attention)
        service.getPlatformOverview({})
      else if (activity)
        service.getMetrics({}).then((m) => {'metrics': m})
      else if (attention)
        service.getAttention({}).then((a) => {'attention': a}),
      if (can('NOTIFICATION_LOG_READ'))
        service.getDeliveryTrend({'days': days}).then((d) => {'trend': d}),
    ]);
    return {for (final result in responses) ...result};
  }
}

class OverviewView extends FeatureView<OverviewController> {
  api.PlatformOverview get client => controller.client;

  int get days => controller.days;
  @override
  List<Widget> content(Json data) {
    final metrics = data['metrics'],
        attention = data['attention'],
        trend = data['trend'];
    final daily = (trend?['daily'] as List? ?? []).cast<Json>();
    final c = Theme.of(context).colorScheme;
    int sum(String key) =>
        daily.fold(0, (n, item) => n + (item[key] as num).toInt());
    final volume = sum('total');
    final summaryOnly = volume > 0 && sum('summaryOnly') == volume;
    final theme = Theme.of(context);
    final stats = [
      if (trend != null)
        for (final key in ['failed', 'uncertain'])
          (
            key == 'failed'
                ? t('Failed deliveries', 'Envois en échec')
                : t('Uncertain deliveries', 'Envois incertains'),
            summaryOnly ? null : sum(key),
            deliveryLink(trend, key),
            key == 'failed'
                ? Icons.unsubscribe_outlined
                : Icons.mark_email_unread_outlined,
            key == 'failed' ? c.error : c.tertiary,
          ),
      if (can('OPERATIONS_READ'))
        (
          t('Retryable jobs', 'Tâches à relancer'),
          attention?['jobs'] as int?,
          '/operations?tab=jobs&retryable=true',
          Icons.replay,
          c.tertiary,
        ),
      if (can('SUPPORT_READ'))
        (
          t('Unresolved cases', 'Dossiers non résolus'),
          attention?['support'] as int?,
          '/support?unresolved=true',
          Icons.support_agent,
          c.primary,
        ),
      if (can('SCHOOL_READ'))
        (
          t('Suspended schools', 'Écoles suspendues'),
          attention?['schools'] as int?,
          '/tenants?access=suspended',
          Icons.domain_disabled_outlined,
          c.error,
        ),
    ];
    final cohort = metrics?['invitationCohort'];
    final attentionList = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Desk.target),
          child: Align(
            alignment: Alignment.centerLeft,
            child: heading(t('Needs attention', 'À surveiller')),
          ),
        ),
        Column(
          children: [
            for (final (index, (title, count, link, icon, color))
                in stats.indexed) ...[
              if (index > 0) const Divider(height: 1),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => context.go(link),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: Desk.inset),
                  child: Row(
                    children: [
                      Icon(icon, size: 18, color: c.onSurfaceVariant),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            if (trend != null && index < 2)
                              Text(
                                t('Last $days days', '$days derniers jours'),
                                style: theme.textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: (count ?? 0) > 0
                              ? color.withValues(alpha: .10)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: Desk.micro,
                          ),
                          child: Text(
                            '${count ?? '—'}',
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: (count ?? 0) > 0
                                  ? color
                                  : c.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: Desk.related),
                      Icon(
                        Icons.chevron_right,
                        size: 18,
                        color: c.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
    final notifications = trend == null
        ? null
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.inset,
            children: [
              LayoutBuilder(
                builder: (context, box) {
                  final title = heading(
                    t('Notification deliveries', 'Envois de notifications'),
                  );
                  final period = SizedBox(
                    width: MediaQuery.textScalerOf(context).scale(14) > 16
                        ? box.maxWidth
                        : Desk.facet,
                    child: choice(
                      t('Delivery period', 'Période des envois'),
                      '$days',
                      {
                        '7': t('Last 7 days', '7 derniers jours'),
                        '30': t('Last 30 days', '30 derniers jours'),
                      },
                      (v) => controller.changeDays(int.parse(v)),
                    ),
                  );
                  if (box.maxWidth < 450 ||
                      MediaQuery.textScalerOf(context).scale(14) > 16) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: Desk.group,
                      children: [title, period],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: title),
                      const SizedBox(width: 12),
                      period,
                    ],
                  );
                },
              ),
              if (volume == 0)
                Container(
                  constraints: BoxConstraints(
                    minHeight: MediaQuery.sizeOf(context).width >= 1150
                        ? 260
                        : 164,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 28,
                  ),
                  decoration: BoxDecoration(
                    color: c.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.mark_email_read_outlined,
                        color: c.onSurfaceVariant,
                        size: 32,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        t(
                          'No deliveries recorded in this period.',
                          'Aucun envoi enregistré sur cette période.',
                        ),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: c.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                )
              else
                DeliveryChart(
                  daily: daily,
                  session: s,
                  open: (date, outcome) =>
                      context.go(deliveryLink(trend, outcome, date)),
                ),
            ],
          );

    return [
      if (metrics != null) ...[_Usage(s, metrics), const Divider(height: 16)],
      if (notifications != null && stats.isNotEmpty)
        LayoutBuilder(
          builder: (context, box) {
            if (box.maxWidth < Desk.split ||
                MediaQuery.textScalerOf(context).scale(14) > 16) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: Desk.group,
                children: [
                  attentionList,
                  const Divider(height: 1),
                  notifications,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 17, child: notifications),
                const SizedBox(width: Desk.generous),
                Expanded(flex: 10, child: attentionList),
              ],
            );
          },
        )
      else if (stats.isNotEmpty)
        attentionList,
      if (cohort != null) ...[
        const Divider(height: 16),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Desk.inset,
          children: [
            heading(t('Invitation conversion', 'Conversion des invitations')),
            Text(
              t(
                'School invitations issued in the last 30 days',
                'Invitations de création émises sur les 30 derniers jours',
              ),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: c.onSurfaceVariant,
              ),
            ),
            _MetricsGrid([
              for (final (key, name) in [
                ('issued', t('Issued', 'Émises')),
                ('converted', t('Schools created', 'Écoles créées')),
                (
                  'onboardingCompleted',
                  t('Onboarding completed', 'Configurations terminées'),
                ),
              ])
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: Desk.related,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(name, style: theme.textTheme.bodyMedium),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${cohort[key]}',
                          style: theme.textTheme.titleMedium,
                        ),
                      ],
                    ),
                    LinearProgressIndicator(
                      value: cohort['issued'] == 0
                          ? 0
                          : cohort[key] / cohort['issued'],
                      minHeight: 4,
                      borderRadius: BorderRadius.circular(4),
                      backgroundColor: c.surfaceContainerHighest,
                    ),
                  ],
                ),
            ]),
          ],
        ),
      ],
      if (metrics == null)
        if (menu.skip(1).any((i) => allowed(i, user)))
          Panel(
            children: [
              heading(t('Quick links', 'Accès rapide')),
              row([
                for (final item in menu.skip(1))
                  if (allowed(item, user))
                    action(t(item.$2, item.$3), () => context.go(item.$1)),
              ]),
            ],
          ),
    ];
  }
}

class _Usage extends StatelessWidget {
  const _Usage(this.s, this.metrics);
  final AdminSession s;
  final Json metrics;
  @override
  Widget build(BuildContext context) {
    final t = s.t, theme = Theme.of(context), c = theme.colorScheme;
    final numbers = NumberFormat.decimalPattern(s.locale);
    String total(String key) {
      final value = metrics[key];
      if (value == null ||
          key != 'schools' && metrics['coverageStart'] == null) {
        return '—';
      }
      return numbers.format(value);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.group,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: Desk.group,
          runSpacing: Desk.related,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              t('Platform usage', 'Utilisation de la plateforme'),
              style: theme.textTheme.titleLarge,
            ),
            if (metrics['asOf'] != null)
              Text(
                '${t("Updated", "Mise à jour")} · ${timestamp(metrics["asOf"])}',
                style: theme.textTheme.bodySmall,
              ),
          ],
        ),
        _MetricsGrid([
          for (final (key, title, icon) in [
            ('schools', t('Schools', 'Écoles'), Icons.school_outlined),
            (
              'humanActive7',
              t('Active schools · 7 days', 'Écoles actives · 7 jours'),
              Icons.calendar_today_outlined,
            ),
            (
              'humanActive30',
              t('Active schools · 30 days', 'Écoles actives · 30 jours'),
              Icons.calendar_month_outlined,
            ),
            (
              'machineRequests30',
              t('Machine requests · 30 days', 'Requêtes machine · 30 jours'),
              Icons.swap_vert,
            ),
          ])
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Desk.related,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 16, color: c.onSurfaceVariant),
                    const SizedBox(width: Desk.related),
                    Expanded(
                      child: Text(
                        title,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: c.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(total(key), style: theme.textTheme.displaySmall),
              ],
            ),
        ]),
      ],
    );
  }
}

class _MetricsGrid extends StatelessWidget {
  const _MetricsGrid(this.items);
  final List<Widget> items;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final columns = box.maxWidth >= items.length * 192 * scale
          ? items.length
          : items.length == 4 && box.maxWidth >= 296 * scale
          ? 2
          : 1;
      return Column(
        spacing: Desk.group,
        children: [
          for (int i = 0; i < items.length; i += columns)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (int j = 0; j < columns; j++) ...[
                    if (j > 0)
                      VerticalDivider(
                        width: box.maxWidth < 540 ? Desk.group : Desk.generous,
                      ),
                    Expanded(child: items[i + j]),
                  ],
                ],
              ),
            ),
        ],
      );
    },
  );
}

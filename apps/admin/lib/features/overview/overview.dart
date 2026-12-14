import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../../session.dart';
import '../../app/workspace_controller.dart';
import '../../app/feature_view.dart';
import '../../routing/routes.dart';
import '../../shared/widgets/components.dart';
import '../../shared/localization/labels.dart';
import 'dart:math' as math;
import 'package:go_router/go_router.dart';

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
    final summaryOnly = sum('total') > 0 && sum('summaryOnly') == sum('total');
    final stats = [
      if (trend != null)
        for (final key in ['failed', 'uncertain'])
          (
            key == 'failed'
                ? t('Failed deliveries', 'Envois en échec')
                : t('Uncertain deliveries', 'Envois incertains'),
            summaryOnly ? null : sum(key),
            Uri(
              path: '/operations',
              queryParameters: {
                'tab': 'notifications',
                'outcome': key,
                'from': trend['from'].substring(0, 10),
                'to': trend['to'].substring(0, 10),
                'until': trend['to'],
              },
            ).toString(),
          ),
      if (can('OPERATIONS_READ'))
        (
          t('Retryable jobs', 'Tâches à relancer'),
          attention?['jobs'],
          '/operations?tab=jobs&retryable=true',
        ),
      if (can('SUPPORT_READ'))
        (
          t('Unresolved cases', 'Dossiers non résolus'),
          attention?['support'],
          '/support?unresolved=true',
        ),
      if (can('SCHOOL_READ'))
        (
          t('Suspended schools', 'Écoles suspendues'),
          attention?['schools'],
          '/tenants?access=suspended',
        ),
    ];
    final cohort = metrics?['invitationCohort'];
    return [
      Text('${t('Signed in as', 'Connecté en tant que')} ${user.email}'),
      if (stats.isNotEmpty) ...[
        row([
          heading(t('Needs attention', 'À surveiller')),
          if (trend != null)
            SizedBox(
              width: 215,
              child: choice(
                t('Delivery period', 'Période des envois'),
                '$days',
                {
                  '7': t('Last 7 days', '7 derniers jours'),
                  '30': t('Last 30 days', '30 derniers jours'),
                },
                (v) {
                  controller.changeDays(int.parse(v));
                },
              ),
            ),
        ]),
        LayoutBuilder(
          builder: (ctx, b) {
            final count = math.min(
              stats.length,
              math.max(1, (b.maxWidth / 185).floor()),
            );
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final (title, value, link) in stats)
                  SizedBox(
                    width: (b.maxWidth - 12 * (count - 1)) / count,
                    child: InkWell(
                      onTap: () => context.go(link),
                      child: Panel(
                        children: [
                          Text(
                            title,
                            style: Theme.of(ctx).textTheme.labelLarge,
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${value ?? '—'}',
                                  style: Theme.of(ctx).textTheme.headlineMedium,
                                ),
                              ),
                              Icon(Icons.north_east, color: c.primary),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
      if (trend != null)
        Panel(
          children: [
            heading(t('Notification deliveries', 'Envois de notifications')),
            if (sum('total') == 0)
              Text(
                t(
                  'No deliveries recorded in this period.',
                  'Aucun envoi enregistré sur cette période.',
                ),
              )
            else ...[
              row([
                for (final (key, color) in [
                  ('total', c.primary),
                  ('failed', c.error),
                  ('uncertain', c.onSurfaceVariant),
                ])
                  Text(
                    "● ${key == 'total' ? 'Total' : label(s, key)}   ${summaryOnly && key != 'total' ? '—' : sum(key)}",
                    style: TextStyle(color: color, fontWeight: FontWeight.bold),
                  ),
              ]),
              SizedBox(
                height: 156,
                child: CustomPaint(painter: TrendPainter(daily, c)),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(trend['from'].substring(0, 10)),
                  Text(trend['to'].substring(0, 10)),
                ],
              ),
              ExpansionTile(
                title: Text(t('Daily figures', 'Chiffres quotidiens')),
                children: [
                  for (final day in daily)
                    ListTile(
                      title: Text(day['date']),
                      subtitle: Text(
                        [
                          'total',
                          'failed',
                          'uncertain',
                          'summaryOnly',
                        ].map((k) => '${label(s, k)} ${day[k]}').join(' · '),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      if (metrics != null) ...[
        Panel(
          children: [
            heading(t('Platform usage', 'Utilisation de la plateforme')),
            for (final (key, title) in [
              ('schools', t('Schools', 'Écoles')),
              (
                'humanActive7',
                t('Active schools · 7 days', 'Écoles actives · 7 jours'),
              ),
              (
                'humanActive30',
                t('Active schools · 30 days', 'Écoles actives · 30 jours'),
              ),
              (
                'machineRequests30',
                t('Machine requests · 30 days', 'Requêtes machine · 30 jours'),
              ),
            ])
              Row(
                children: [
                  Expanded(child: Text(title)),
                  Text(
                    key != 'schools' && metrics['coverageStart'] == null
                        ? '—'
                        : '${metrics[key]}',
                  ),
                ],
              ),
            Text(timestamp(metrics['asOf'])),
          ],
        ),
        if (cohort != null)
          Panel(
            children: [
              heading(t('Invitation conversion', 'Conversion des invitations')),
              Text(
                t(
                  'School invitations issued in the last 30 days',
                  'Invitations de création émises sur les 30 derniers jours',
                ),
              ),
              for (final (key, name) in [
                ('issued', t('Issued', 'Émises')),
                ('converted', t('Schools created', 'Écoles créées')),
                (
                  'onboardingCompleted',
                  t('Onboarding completed', 'Configurations terminées'),
                ),
              ]) ...[
                Text('$name · ${cohort[key]}'),
                LinearProgressIndicator(
                  value: cohort['issued'] == 0
                      ? 0
                      : cohort[key] / cohort['issued'],
                ),
              ],
            ],
          ),
      ] else
        row([
          for (final item in menu.skip(1))
            if (allowed(item, user))
              action(t(item.$2, item.$3), () => context.go(item.$1)),
        ]),
    ];
  }
}

class TrendPainter extends CustomPainter {
  TrendPainter(this.daily, this.colors);
  final List<Json> daily;
  final ColorScheme colors;
  @override
  void paint(Canvas canvas, Size size) {
    final peak = daily.fold<num>(1, (n, d) => math.max(n, d['total']));
    for (int i = 0; i <= 4; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        Paint()..color = colors.outlineVariant,
      );
    }
    for (final (key, color) in [
      ('total', colors.primary),
      ('failed', colors.error),
      ('uncertain', colors.onSurfaceVariant),
    ]) {
      final path = Path();
      for (final (i, day) in daily.indexed) {
        final x = size.width * i / math.max(1, daily.length - 1),
            y = size.height * (1 - (day[key] as num) / peak);
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
        canvas.drawCircle(
          Offset(x, y),
          key == 'total' ? 3 : 2,
          Paint()..color = color,
        );
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(TrendPainter old) =>
      old.daily != daily || old.colors != colors;
}

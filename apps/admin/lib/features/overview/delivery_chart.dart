import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:syncfusion_flutter_charts/charts.dart';

import '../../session.dart';
import '../../shared/localization/labels.dart';

String deliveryLink(Json trend, String outcome, [String? day]) {
  final String end = trend['to'];
  return Uri(
    path: '/operations',
    queryParameters: {
      'tab': 'notifications',
      if (outcome != 'total') 'outcome': outcome,
      'from': day ?? trend['from'].substring(0, 10),
      'to': day ?? end.substring(0, 10),
      if (day == null || end.startsWith(day)) 'until': end,
    },
  ).toString();
}

// A missing delivery trail is not evidence of a successful delivery.
int? deliveryCount(Json day, String key) {
  if (key != 'total' &&
      day['total'] > 0 &&
      day['summaryOnly'] == day['total']) {
    return null;
  }
  return day[key];
}

class DeliveryChart extends StatefulWidget {
  const DeliveryChart({
    super.key,
    required this.daily,
    required this.session,
    required this.open,
  });
  final List<Json> daily;
  final AdminSession session;
  final void Function(String date, String outcome) open;

  @override
  State<DeliveryChart> createState() => _DeliveryChartState();
}

class _DeliveryChartState extends State<DeliveryChart> {
  final hidden = <String>{};

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final days = widget.daily;
    final colors = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.bodySmall;
    final date = DateFormat.MMMd(s.locale);
    final series = {
      'total': colors.primary,
      'failed': colors.error,
      'uncertain': colors.tertiary,
    };
    final detailed = days.any((d) => d['total'] > d['summaryOnly']);
    final available = series.keys.where((k) => detailed || k == 'total');
    final visible = available.where((k) => !hidden.contains(k)).toSet();
    if (visible.isEmpty) visible.add('total');
    int sum(String key) => days.fold<int>(0, (n, d) => n + (d[key] as int));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final key in series.keys)
              FilterChip(
                avatar: Icon(
                  switch (key) {
                    'failed' => Icons.diamond,
                    'uncertain' => Icons.change_history,
                    _ => Icons.circle,
                  },
                  size: 11,
                  color: visible.contains(key) ? series[key] : colors.outline,
                ),
                selectedColor: colors.surface,
                side: BorderSide(
                  color: visible.contains(key)
                      ? colors.outlineVariant
                      : Colors.transparent,
                ),
                labelStyle: Theme.of(context).textTheme.labelMedium,

                showCheckmark: false,
                selected: visible.contains(key),
                label: Text(
                  '${label(s, key)} · ${available.contains(key) ? sum(key) : '—'}',
                ),
                onSelected: !available.contains(key)
                    ? null
                    : (selected) {
                        if (!selected && visible.length == 1) return;
                        setState(
                          () => selected ? hidden.remove(key) : hidden.add(key),
                        );
                      },
              ),
          ],
        ),
        if (sum('summaryOnly') > 0)
          Text(
            s.t(
              'Outcomes are unavailable for ${sum('summaryOnly')} summary-only deliveries.',
              'Résultats indisponibles pour ${sum('summaryOnly')} envois sans détails.',
            ),
            style: style,
          ),
        SizedBox(
          height: 182,
          child: SfCartesianChart(
            margin: EdgeInsets.zero,
            plotAreaBorderWidth: 0,
            primaryXAxis: CategoryAxis(
              labelStyle: style,
              maximumLabels: 2,
              majorGridLines: const MajorGridLines(width: 0),
              majorTickLines: const MajorTickLines(size: 0),
            ),
            primaryYAxis: NumericAxis(
              minimum: 0,
              decimalPlaces: 0,
              interval:
                  visible.every(
                    (k) => days.every((d) => (deliveryCount(d, k) ?? 0) <= 5),
                  )
                  ? 1
                  : null,
              labelStyle: style,
              axisLine: const AxisLine(width: 0),
              majorTickLines: const MajorTickLines(size: 0),
              majorGridLines: MajorGridLines(
                color: colors.outlineVariant,
                dashArray: const [4, 4],
              ),
            ),
            tooltipBehavior: TooltipBehavior(
              enable: true,
              shared: true,
              animationDuration: 0,
            ),
            series: [
              for (final key in visible)
                if (key == 'total')
                  AreaSeries<Json, String>(
                    key: ValueKey(key),
                    name: label(s, key),
                    dataSource: days,
                    color: colors.primary,
                    borderColor: colors.primary,
                    borderWidth: 2,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        colors.primary.withValues(alpha: .14),
                        colors.primary.withValues(alpha: .015),
                      ],
                    ),
                    animationDuration: 0,
                    xValueMapper: (d, _) =>
                        date.format(DateTime.parse(d['date'])),
                    yValueMapper: (d, _) => deliveryCount(d, key),
                    markerSettings: MarkerSettings(
                      isVisible: true,
                      borderColor: colors.primary,
                      color: colors.surface,
                      width: 7,
                      height: 7,
                    ),
                    onPointTap: (details) {
                      final i = details.pointIndex;
                      if (i != null) widget.open(days[i]['date'], key);
                    },
                  )
                else
                  LineSeries<Json, String>(
                    key: ValueKey(key),
                    name: label(s, key),
                    color: visible.contains(key) ? series[key] : colors.outline,
                    dataSource: days,
                    animationDuration: 0,
                    xValueMapper: (d, _) =>
                        date.format(DateTime.parse(d['date'])),
                    yValueMapper: (d, _) => deliveryCount(d, key),
                    emptyPointSettings: const EmptyPointSettings(
                      mode: EmptyPointMode.gap,
                    ),
                    markerSettings: MarkerSettings(
                      isVisible: true,
                      shape: switch (key) {
                        'failed' => DataMarkerType.diamond,
                        'uncertain' => DataMarkerType.triangle,
                        _ => DataMarkerType.circle,
                      },
                    ),
                    onPointTap: (details) {
                      final i = details.pointIndex;
                      if (i != null && deliveryCount(days[i], key) != null) {
                        widget.open(days[i]['date'], key);
                      }
                    },
                  ),
            ],
          ),
        ),
        Text(
          s.t(
            'Select a point to view deliveries for that day (UTC).',
            'Sélectionnez un point pour voir les envois du jour (UTC).',
          ),
          style: style,
        ),
        ExpansionTile(
          key: const PageStorageKey("dailyFigures"),
          tilePadding: EdgeInsets.zero,
          title: Text(s.t('Daily figures', 'Chiffres quotidiens')),
          children: [
            for (final d in days)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(d['date']),
                subtitle: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final key in series.keys)
                      TextButton(
                        onPressed: deliveryCount(d, key) == null
                            ? null
                            : () => widget.open(d['date'], key),
                        child: Text(
                          '${label(s, key)} · ${deliveryCount(d, key) ?? '—'}',
                        ),
                      ),
                    Text("${label(s, 'summaryOnly')} · ${d['summaryOnly']}"),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/destinations.dart';
import '../../core/errors.dart';
import '../../core/labels.dart';
import '../../core/models.dart';
import '../../core/scope.dart';
import '../../core/session.dart';
import '../../ui/chart.dart';
import '../../ui/controls.dart';
import '../../ui/lang.dart';
import '../../ui/theme.dart';
import '../../ui/workbench.dart';
import '../shared/people.dart';

class OverviewController extends LevitController {
  OverviewController(this.session);
  final Session session;

  late final days = own(7.lx);
  late final table = own(false.lx);

  late final trend = lxAsyncComputed<Json?>(() async {
    if (!session.can('NOTIFICATION_LOG_READ')) return null;
    return await session.api.getDeliveryTrend({'days': days()}) as Json;
  }, emitWaitingOnRecompute: true);

  late final metrics = lxAsyncComputed<Json?>(() async {
    if (!session.can('ANALYTICS_READ')) return null;
    return await session.api.getMetrics({}) as Json;
  }, emitWaitingOnRecompute: true);

  /// The first few pieces of real work, most pressing first.
  late final cases = lxAsyncComputed<List<SupportCase>>(
    () async {
      if (!session.can('SUPPORT_READ')) return const [];
      final result = await session.api.listSupportCases({
        'unresolved': true,
        'limit': 50,
        'offset': 0,
      });
      const rank = {'urgent': 0, 'high': 1, 'normal': 2};
      return [for (final row in result.items) SupportCase(row)]..sort((a, b) {
        final byPriority = (rank[a.priority] ?? 3).compareTo(rank[b.priority] ?? 3);
        return byPriority != 0 ? byPriority : a.updatedAt.compareTo(b.updatedAt);
      });
    },
    emitWaitingOnRecompute: true,
    isSensitive: true,
  );

  late final jobs = lxAsyncComputed<List<Job>>(
    () async {
      if (!session.can('OPERATIONS_READ')) return const [];
      final result = await session.api.listOperations({'retryable': true, 'limit': 5, 'offset': 0});
      return [for (final row in result.items) Job(row)];
    },
    emitWaitingOnRecompute: true,
    isSensitive: true,
  );

  void refresh() {
    trend.refresh();
    metrics.refresh();
    cases.refresh();
    jobs.refresh();
  }
}

class OverviewPage extends StatelessWidget {
  const OverviewPage({super.key});

  @override
  Widget build(BuildContext context) => LScopedView<OverviewController>.put(
    () => OverviewController(context.session),
    autoWatch: false,
    builder: (context, c) {
      final session = context.session;
      final attention = context.attention;
      final deliveries = session.can('NOTIFICATION_LOG_READ');
      final queue = session.canAny(const ['SUPPORT_READ', 'OPERATIONS_READ']);
      return LWatch(
        () => Workbench(
          title: _headline(context),
          description: context.lang.longDay(DateTime.now().toIso8601String()),
          scroll: true,
          actions: [
            IconButton(
              tooltip: context.t('Refresh', 'Actualiser'),
              onPressed: () {
                attention.refresh();
                c.refresh();
              },
              icon: const Icon(Icons.refresh),
            ),
          ],
          body: LayoutBuilder(
            builder: (context, box) {
              final wide = box.maxWidth >= 900;
              Widget pair(Widget? a, Widget? b, {int left = 7, int right = 5}) {
                if (a == null || b == null) return a ?? b ?? const SizedBox.shrink();
                if (!wide) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      a,
                      const SizedBox(height: Gap.lg),
                      b,
                    ],
                  );
                }
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: left, child: a),
                      const SizedBox(width: Gap.lg),
                      Expanded(flex: right, child: b),
                    ],
                  ),
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (deliveries || attention.allowed) ...[
                    _AttentionStrip(c),
                    const SizedBox(height: Gap.lg),
                  ],
                  pair(deliveries ? _Deliveries(c) : null, queue ? _Queue(c) : null),
                  const SizedBox(height: Gap.lg),
                  _Metrics(c, pair: pair),
                ],
              );
            },
          ),
        ),
      );
    },
  );

  /// The page title says what the numbers mean.
  static String _headline(BuildContext context) {
    final attention = context.attention;
    if (!attention.allowed || attention.counts().lastValue == null) {
      return context.t('Overview', 'Vue d’ensemble');
    }
    final cases = context.session.can('SUPPORT_READ') ? attention.of('support') ?? 0 : 0;
    final jobs = context.session.can('OPERATIONS_READ') ? attention.of('jobs') ?? 0 : 0;
    final parts = [
      if (cases > 0)
        context.t(
          '$cases ${cases == 1 ? 'case' : 'cases'} to resolve',
          '$cases ${cases == 1 ? 'dossier' : 'dossiers'} à résoudre',
        ),
      if (jobs > 0)
        context.t(
          '$jobs ${jobs == 1 ? 'job' : 'jobs'} to retry',
          '$jobs ${jobs == 1 ? 'tâche' : 'tâches'} à relancer',
        ),
    ];
    if (parts.isEmpty) {
      return context.t('Nothing is waiting for you', 'Rien ne vous attend');
    }
    return parts.join(context.t(' and ', ' et '));
  }
}

int? _sum(Json? trend, String key) {
  if (trend == null) return null;
  final days = (trend['daily'] as List).cast<Json>();
  final known = key == 'total' || key == 'summaryOnly'
      ? days
      : days.where((d) => !_unknown(d)).toList();
  if (known.isEmpty ||
      (key != 'total' &&
          days.any((d) => (d['total'] as num) > 0) &&
          known.every((d) => (d['total'] as num) == 0) &&
          days.any(_unknown))) {
    return days.isEmpty ? 0 : null;
  }
  return known.fold<int>(0, (sum, d) => sum + (d[key] as num).toInt());
}

/// A day with only summaries has no outcomes to count.
bool _unknown(Json day) => (day['total'] as num) > 0 && day['total'] == day['summaryOnly'];

class _AttentionStrip extends StatelessWidget {
  const _AttentionStrip(this.c);
  final OverviewController c;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final session = context.session;
    final counts = context.attention.counts();
    final Json? trend = c.trend().lastValue;
    final days = c.days();
    final period = context.t('last $days days', '$days derniers jours');
    final now = context.t('now', 'actuellement');
    Map<String, String?> link(String outcome) => {
      'outcome': outcome,
      if (trend != null) ...{
        'from': (trend['from'] as String).substring(0, 10),
        'to': (trend['to'] as String).substring(0, 10),
        'until': trend['to'] as String,
      },
    };
    final items = [
      if (session.can('SUPPORT_READ'))
        _Figure(
          label: context.t('Unresolved cases', 'Dossiers non résolus'),
          value: context.attention.of('support'),
          when: now,
          tone: Tone.primary,
          onTap: () => context.nav.open('/support'),
        ),
      if (session.can('OPERATIONS_READ'))
        _Figure(
          label: context.t('Retryable jobs', 'Tâches à relancer'),
          value: context.attention.of('jobs'),
          when: now,
          tone: Tone.info,
          onTap: () => context.nav.open('/jobs', {'retryable': 'true'}),
        ),
      if (session.can('NOTIFICATION_LOG_READ')) ...[
        _Figure(
          label: context.t('Failed deliveries', 'Envois en échec'),
          value: _sum(trend, 'failed'),
          when: period,
          tone: Tone.danger,
          onTap: () => context.nav.open('/deliveries', link('failed')),
        ),
        _Figure(
          label: context.t('Unconfirmed deliveries', 'Envois non confirmés'),
          value: _sum(trend, 'uncertain'),
          when: period,
          tone: Tone.warn,
          onTap: () => context.nav.open('/deliveries', link('uncertain')),
        ),
      ],
      if (session.can('SCHOOL_READ'))
        _Figure(
          label: context.t('Suspended schools', 'Écoles suspendues'),
          value: context.attention.of('schools'),
          when: now,
          tone: Tone.neutral,
          onTap: () => context.nav.open('/schools', {'access': 'suspended'}),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (counts case LxError(:final error))
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.md),
            child: Notice(
              describeError(error, context.t),
              tone: Tone.danger,
              action: TextButton(
                onPressed: context.attention.refresh,
                child: Text(context.t('Try again', 'Réessayer')),
              ),
            ),
          ),
        Surface(
          padding: EdgeInsets.zero,
          child: LayoutBuilder(
            builder: (context, box) {
              if (box.maxWidth < 760) {
                return Column(
                  children: [
                    for (final (i, item) in items.indexed) ...[
                      if (i > 0) const Divider(height: 1),
                      item.row(),
                    ],
                  ],
                );
              }
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, item) in items.indexed) ...[
                      if (i > 0) const VerticalDivider(width: 1),
                      Expanded(child: item),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  });
}

class _Figure extends StatelessWidget {
  const _Figure({
    required this.label,
    required this.value,
    required this.when,
    required this.tone,
    required this.onTap,
    this.inline = false,
  });

  final String label, when;
  final int? value;
  final Tone tone;
  final VoidCallback onTap;
  final bool inline;

  Widget row() =>
      _Figure(label: label, value: value, when: when, tone: tone, onTap: onTap, inline: true);

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    final quiet = (value ?? 0) == 0;
    final number = Text(
      value == null ? '—' : context.lang.number(value!),
      style: context.type.headlineMedium!.copyWith(
        color: quiet ? c.muted : c.ink,
        fontFeatures: tabular,
      ),
    );
    final mark = Icon(tone.icon, size: 16, color: quiet ? c.outline : tone.ink(c));
    return MergeSemantics(
      child: Semantics(
        link: true,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: inline
                ? Row(
                    children: [
                      mark,
                      const SizedBox(width: Gap.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(label, style: context.type.labelMedium),
                            Text(when, style: context.type.labelSmall),
                          ],
                        ),
                      ),
                      number,
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: Text(label, style: context.type.labelMedium)),
                          const SizedBox(width: Gap.xs),
                          mark,
                        ],
                      ),
                      const Spacer(),
                      number,
                      Text(when, style: context.type.labelSmall),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _Deliveries extends StatelessWidget {
  const _Deliveries(this.c);
  final OverviewController c;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final status = c.trend();
    final Json? trend = status.lastValue;
    final ed = context.ed;
    final total = ChartSeries(context.t('All deliveries', 'Tous les envois'), ed.seriesTotal);
    final outcomes = [
      ChartSeries(context.t('Failed', 'En échec'), ed.seriesBad),
      ChartSeries(context.t('Unconfirmed', 'Non confirmés'), ed.seriesWarn),
    ];
    final sums = [_sum(trend, 'total'), _sum(trend, 'failed'), _sum(trend, 'uncertain')];
    final missing = _sum(trend, 'summaryOnly') ?? 0;
    final days = [
      for (final day in (trend?['daily'] as List? ?? const []).cast<Json>())
        DayPoint(day['date'] as String, (day['total'] as num).toInt(), [
          for (final key in const ['failed', 'uncertain'])
            _unknown(day) ? null : (day[key] as num).toInt(),
        ]),
    ];
    String shown(int? value) => value == null ? '—' : context.lang.number(value);
    final table = c.table();

    final Widget content;
    if (status case LxError(:final error)) {
      content = FailedState(message: describeError(error, context.t), retry: c.trend.refresh);
    } else if (trend == null) {
      content = const SizedBox(height: 236, child: LoadingState());
    } else if (sums.first == 0) {
      content = SizedBox(
        height: 236,
        child: EmptyState(
          icon: Icons.send_outlined,
          title: context.t('No deliveries in this period', 'Aucun envoi sur cette période'),
        ),
      );
    } else if (table) {
      content = _DayTable(days, total, outcomes);
    } else {
      content = AnimatedOpacity(
        duration: const Duration(milliseconds: 120),
        opacity: status.isWaiting ? .5 : 1,
        child: DayChart(
          days: days,
          total: total,
          outcomes: outcomes,
          summary: context.t(
            'Deliveries per day: ${shown(sums[0])} in total, ${shown(sums[1])} failed, ${shown(sums[2])} unconfirmed. Use the arrow keys to read each day.',
            'Envois par jour : ${shown(sums[0])} au total, ${shown(sums[1])} en échec, ${shown(sums[2])} non confirmés. Utilisez les flèches pour lire chaque jour.',
          ),
        ),
      );
    }
    return Surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Gap.md,
            runSpacing: Gap.sm,
            children: [
              Text(
                context.t('Notification deliveries', 'Envois de notifications'),
                style: context.type.titleMedium,
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Segmented<int>(
                    label: context.t('Period', 'Période'),
                    value: c.days(),
                    options: {
                      7: context.t('7 days', '7 jours'),
                      30: context.t('30 days', '30 jours'),
                    },
                    onChanged: (value) => c.days.value = value,
                  ),
                  const SizedBox(width: Gap.xs),
                  IconButton(
                    tooltip: table
                        ? context.t('Show the chart', 'Afficher le graphique')
                        : context.t('Show daily figures', 'Afficher les chiffres par jour'),
                    onPressed: () => c.table.value = !table,
                    icon: Icon(table ? Icons.bar_chart : Icons.table_rows_outlined, size: 20),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: Gap.md),
          Wrap(
            spacing: Gap.lg,
            runSpacing: 6,
            children: [
              for (final (i, series) in [total, ...outcomes].indexed)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SeriesKey(series.color),
                    const SizedBox(width: 6),
                    Text(series.label, style: context.type.bodySmall),
                    const SizedBox(width: 6),
                    Text(
                      shown(sums[i]),
                      style: context.type.labelMedium!.copyWith(fontFeatures: tabular),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: Gap.lg),
          content,
          const SizedBox(height: Gap.sm),
          Text(
            [
              context.t(
                'By creation day, UTC. One delivery can fail on one channel and reach another.',
                'Par jour de création, UTC. Un envoi peut échouer sur un canal et aboutir sur un autre.',
              ),
              if (missing > 0)
                context.t(
                  '${context.lang.number(missing)} without channel history are not in the outcome counts.',
                  '${context.lang.number(missing)} sans historique de canal sont exclus des résultats.',
                ),
            ].join(' '),
            style: context.type.labelSmall,
          ),
        ],
      ),
    );
  });
}

class _DayTable extends StatelessWidget {
  const _DayTable(this.days, this.total, this.outcomes);
  final List<DayPoint> days;
  final ChartSeries total;
  final List<ChartSeries> outcomes;

  @override
  Widget build(BuildContext context) {
    TableRow row(List<String> cells, {bool head = false}) => TableRow(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.ed.line)),
      ),
      children: [
        for (final (i, cell) in cells.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
            child: Text(
              cell,
              textAlign: i == 0 ? TextAlign.start : TextAlign.end,
              style: head
                  ? context.type.labelSmall
                  : context.type.bodyMedium!.copyWith(fontFeatures: tabular),
            ),
          ),
      ],
    );
    return SizedBox(
      height: 236,
      child: SingleChildScrollView(
        child: Table(
          columnWidths: const {0: FlexColumnWidth(1.4)},
          children: [
            row([
              context.t('Day', 'Jour'),
              total.label,
              for (final s in outcomes) s.label,
            ], head: true),
            for (final day in days.reversed)
              row([
                context.lang.day(day.date),
                context.lang.number(day.total),
                for (final v in day.outcomes) v == null ? '—' : context.lang.number(v),
              ]),
          ],
        ),
      ),
    );
  }
}

/// Real cases and jobs, so the first click lands on the work itself.
class _Queue extends StatelessWidget {
  const _Queue(this.c);
  final OverviewController c;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final cases = c.cases();
    final jobs = c.jobs();
    final loading = cases.lastValue == null && jobs.lastValue == null;
    final failed = cases is LxError || jobs is LxError;
    final shownCases = (cases.lastValue ?? const <SupportCase>[]).take(4).toList();
    final shownJobs = (jobs.lastValue ?? const <Job>[]).take(6 - shownCases.length).toList();
    return Surface(
      padding: const EdgeInsets.fromLTRB(8, 18, 8, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Text(context.t('Up next', 'À traiter'), style: context.type.titleMedium),
          ),
          if (loading && !failed)
            const SizedBox(height: 160, child: LoadingState())
          else if (failed && shownCases.isEmpty && shownJobs.isEmpty)
            FailedState(
              message: context.t(
                'The queue could not be loaded.',
                'La liste n’a pas pu être chargée.',
              ),
              retry: c.refresh,
            )
          else if (shownCases.isEmpty && shownJobs.isEmpty)
            EmptyState(icon: Icons.task_alt, title: context.t('All caught up', 'Tout est à jour')),
          for (final row in shownCases)
            _QueueRow(
              leading: SchoolCrest(row.schoolId, size: 34),
              title: row.subject,
              school: row.schoolId,
              trailing: row.priority == 'normal'
                  ? context.status(row.status)
                  : context.status(row.priority),
              onTap: () => context.nav.open('/support', {'id': row.id}),
            ),
          if (shownCases.isNotEmpty && shownJobs.isNotEmpty)
            const Divider(height: 13, indent: 12, endIndent: 12),
          for (final row in shownJobs)
            _QueueRow(
              leading: SchoolCrest(row.schoolId, size: 34),
              title: row.kind,
              school: row.schoolId,
              trailing: context.status(row.status),
              onTap: () => context.nav.open('/jobs', {'retryable': 'true', 'id': row.id}),
            ),
        ],
      ),
    );
  });
}

class _QueueRow extends StatelessWidget {
  const _QueueRow({
    required this.leading,
    required this.title,
    required this.school,
    required this.trailing,
    required this.onTap,
  });
  final Widget leading, trailing;
  final String title;
  final String? school;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      link: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(Corner.control),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              leading,
              const SizedBox(width: Gap.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.titleSmall,
                    ),
                    SchoolName(
                      school,
                      style: context.type.bodySmall,
                      fallback: context.t('Platform', 'Plateforme'),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: Gap.sm),
              trailing,
            ],
          ),
        ),
      ),
    ),
  );
}

class _Metrics extends StatelessWidget {
  const _Metrics(this.c, {required this.pair});
  final OverviewController c;
  final Widget Function(Widget? a, Widget? b, {int left, int right}) pair;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final status = c.metrics();
    final Json? data = status.lastValue;
    // Without figures the space goes to the pages this operator can open.
    if (status is LxError || !context.session.can('ANALYTICS_READ')) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (status case LxError(:final error)) ...[
            Surface(
              child: FailedState(
                message: describeError(error, context.t),
                retry: c.metrics.refresh,
              ),
            ),
            const SizedBox(height: Gap.lg),
          ],
          Wrap(
            spacing: Gap.sm,
            runSpacing: Gap.sm,
            children: [
              for (final place in Destination.values)
                if (place != Destination.overview && context.session.canAny(place.permissions))
                  OutlinedButton(
                    onPressed: () => context.nav.open(place.path),
                    child: Text(context.copy(place.label, '')),
                  ),
            ],
          ),
        ],
      );
    }
    if (data == null) return const SizedBox(height: 160, child: LoadingState());
    final coverage = data['coverageStart'] as String?;
    final schools = (data['schools'] as num).toInt();
    int? covered(String key) => coverage == null ? null : (data[key] as num).toInt();
    final Json cohort = data['invitationCohort'] as Json;
    final issued = (cohort['issued'] as num).toInt();
    return pair(
      Surface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.t('Schools using EDAYA', 'Écoles qui utilisent EDAYA'),
              style: context.type.titleMedium,
            ),
            const SizedBox(height: Gap.lg),
            _Share(
              label: context.t('All schools', 'Toutes les écoles'),
              value: schools,
              of: schools,
              color: context.ed.line,
            ),
            _Share(
              label: context.t('Active in 30 days', 'Actives sur 30 jours'),
              value: covered('humanActive30'),
              of: schools,
            ),
            _Share(
              label: context.t('Active in 7 days', 'Actives sur 7 jours'),
              value: covered('humanActive7'),
              of: schools,
            ),
            const SizedBox(height: Gap.xs),
            Text(
              coverage == null
                  ? context.t('No usage recorded yet.', 'Aucune utilisation enregistrée.')
                  : context.t(
                      '${context.lang.number(covered('machineRequests30')!)} requests from integrations in 30 days. A school is active when a person uses a school service. Measured since ${context.lang.date(coverage)}.',
                      '${context.lang.number(covered('machineRequests30')!)} requêtes d’intégrations sur 30 jours. Une école est active lorsqu’une personne utilise un service scolaire. Mesuré depuis le ${context.lang.date(coverage)}.',
                    ),
              style: context.type.labelSmall,
            ),
          ],
        ),
      ),
      Surface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.t('From invitation to school', 'De l’invitation à l’école'),
              style: context.type.titleMedium,
            ),
            const SizedBox(height: Gap.lg),
            _Share(
              label: context.t('Invited', 'Invitations émises'),
              value: issued,
              of: issued,
              color: context.ed.line,
            ),
            _Share(
              label: context.t('School created', 'Écoles créées'),
              value: (cohort['converted'] as num).toInt(),
              of: issued,
            ),
            _Share(
              label: context.t('Setup finished', 'Configurations terminées'),
              value: (cohort['onboardingCompleted'] as num).toInt(),
              of: issued,
            ),
            const SizedBox(height: Gap.xs),
            Text(
              context.t(
                'Invitations sent in the last 30 days. As of ${context.lang.dateTime(data['asOf'] as String)}.',
                'Invitations émises sur les 30 derniers jours. Au ${context.lang.dateTime(data['asOf'] as String)}.',
              ),
              style: context.type.labelSmall,
            ),
          ],
        ),
      ),
      left: 1,
      right: 1,
    );
  });
}

/// A labelled bar against a common whole.
class _Share extends StatelessWidget {
  const _Share({required this.label, required this.value, required this.of, this.color});
  final String label;
  final int? value;
  final int of;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final share = value == null || of == 0 ? 0.0 : (value! / of).clamp(0, 1).toDouble();
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(label, style: context.type.bodyMedium)),
                Text(
                  value == null ? '—' : context.lang.number(value!),
                  style: context.type.titleSmall!.copyWith(fontFeatures: tabular),
                ),
                SizedBox(
                  width: 48,
                  child: Text(
                    value == null || of == 0 || color != null ? '' : '${(share * 100).round()} %',
                    textAlign: TextAlign.end,
                    style: context.type.bodySmall!.copyWith(fontFeatures: tabular),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Container(
              height: 8,
              alignment: Alignment.centerLeft,
              decoration: BoxDecoration(
                color: context.ed.fill,
                borderRadius: BorderRadius.circular(4),
              ),
              child: FractionallySizedBox(
                widthFactor: share,
                child: Container(
                  decoration: BoxDecoration(
                    color: color ?? context.ed.seriesTotal,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

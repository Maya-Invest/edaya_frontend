import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/errors.dart';
import '../../core/labels.dart';
import '../../core/listing.dart';
import '../../core/models.dart';
import '../../core/nav.dart';
import '../../core/scope.dart';
import '../../ui/controls.dart';
import '../../ui/form.dart';
import '../../ui/lang.dart';
import '../../ui/records.dart';
import '../../ui/theme.dart';
import '../../ui/workbench.dart';
import '../shared/listing_bench.dart';
import '../shared/people.dart';

const jobStatuses = ['failed', 'dead', 'pending', 'uncertain'];

class JobsController extends ListingController<Job> {
  JobsController(super.session, super.nav) : super(path: '/jobs');

  @override
  String idOf(Job item) => item.id;

  /// Progress of retrying a whole page.
  late final progress = own(LxVar<(int, int)?>(null));
  int accepted = 0;

  @override
  Future<ListPage<Job>> load(Map<String, String> query, int offset) async {
    String? text(String key) {
      final value = query[key]?.trim();
      return value == null || value.isEmpty ? null : value;
    }

    final retryable = oneOf(query['retryable'], const ['true', 'false']);
    final result = await session.api.listOperations({
      'offset': offset,
      'limit': pageSize + 1,
      'schoolId': ?text('schoolId'),
      'kind': ?text('kind'),
      'failureCode': ?text('failureCode'),
      'status': ?oneOf(query['status'], jobStatuses),
      if (retryable != null) 'retryable': retryable == 'true',
      'from': ?utcBound(query['from']),
      'to': ?utcBound(query['to'], end: true),
    });
    return probe([for (final row in result.items) Job(row)], offset);
  }

  Future<void> retry(Job job, String reason) => session.change('operation.retry', {
    'id': job.id,
    'schoolId': job.schoolId,
    'updatedAt': job.updatedAt,
    'reason': reason,
  }, session.api.retryOperation);

  /// One at a time, so each retry is checked and audited like a single one.
  Future<String?> retryAll(List<Job> jobs, String reason, String Function(String, String) t) async {
    accepted = 0;
    Object? problem;
    var failed = 0;
    for (final (i, job) in jobs.indexed) {
      if (isClosed) return null;
      progress.value = (i, jobs.length);
      try {
        await retry(job, reason);
        accepted++;
      } catch (error) {
        failed++;
        problem ??= error;
      }
    }
    if (isClosed) return null;
    progress.value = null;
    refresh();
    if (problem == null) return null;
    return t(
      '$accepted queued, $failed refused. ${describeError(problem, t)}',
      '$accepted en file, $failed refusées. ${describeError(problem, t)}',
    );
  }
}

class JobsPage extends StatelessWidget {
  const JobsPage({super.key});

  @override
  Widget build(BuildContext context) => LScopedView<JobsController>.put(
    () => JobsController(context.session, context.nav),
    autoWatch: false,
    builder: (context, c) {
      final can = context.session.can('OPERATIONS_RETRY');
      return ListingBench<Job>(
        controller: c,
        title: context.t('Background jobs', 'Tâches en arrière-plan'),
        description: context.t(
          'Work that did not finish on its own. Only supported jobs can be retried.',
          'Le travail qui ne s’est pas terminé seul. Seules les tâches prévues peuvent être relancées.',
        ),
        actions: (context, page) {
          final eligible = page?.items.where((j) => j.retryable).length ?? 0;
          return [
            if (can && eligible > 1)
              OutlinedButton.icon(
                onPressed: () {
                  c.close();
                  c.act('all');
                },
                icon: const Icon(Icons.replay, size: 18),
                label: Text(context.t('Retry these $eligible', 'Relancer ces $eligible')),
              ),
          ];
        },
        filters: (context) => [
          SchoolFilter(
            value: c.filterOrNull('schoolId'),
            onChanged: (value) => c.setFilter({'schoolId': value}),
          ),
          ChoiceFilter<String>(
            label: context.t('Status', 'État'),
            value: oneOf(c.filterOrNull('status'), jobStatuses),
            options: {for (final code in jobStatuses) code: context.word(code)},
            onChanged: (value) => c.setFilter({'status': value}),
          ),
          ChoiceFilter<String>(
            label: context.t('Retry', 'Relance'),
            value: oneOf(c.filterOrNull('retryable'), const ['true', 'false']),
            options: {
              'true': context.t('Can be retried', 'Possible'),
              'false': context.t('Cannot be retried', 'Impossible'),
            },
            onChanged: (value) => c.setFilter({'retryable': value}),
          ),
          PeriodFilter(
            from: c.filterOrNull('from'),
            to: c.filterOrNull('to'),
            onChanged: (from, to) => c.setFilter({'from': from, 'to': to}),
          ),
          TextFilter(
            label: context.t('Job type', 'Type de tâche'),
            value: c.filterOrNull('kind'),
            onChanged: (value) => c.setFilter({'kind': value}),
          ),
          TextFilter(
            label: context.t('Failure code', 'Code d’échec'),
            value: c.filterOrNull('failureCode'),
            onChanged: (value) => c.setFilter({'failureCode': value}),
          ),
        ],
        emptyTitle: context.t('Nothing is stuck', 'Rien n’est bloqué'),
        emptyDetail: context.t(
          'Jobs that fail or stall will appear here.',
          'Les tâches en échec ou bloquées apparaîtront ici.',
        ),
        emptyIcon: Icons.task_alt,
        leading: (_, row) => SchoolCrest(row.schoolId),
        labelOf: (row) => '${row.kind}, ${context.word(row.status)}',
        columns: [
          Col(
            label: context.t('Job', 'Tâche'),
            flex: 5,
            cell: (context, row) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  row.kind,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.titleSmall,
                ),
                SchoolName(
                  row.schoolId,
                  style: context.type.bodySmall,
                  fallback: context.t('Platform', 'Plateforme'),
                ),
              ],
            ),
          ),
          Col(
            label: context.t('Failure', 'Échec'),
            flex: 3,
            from: 700,
            cell: (_, row) => Cell(row.failureCode ?? '—'),
          ),
          Col(
            label: context.t('Tries', 'Essais'),
            width: 66,
            from: 600,
            end: true,
            cell: (context, row) => Cell(context.lang.number(row.attempts)),
          ),
          Col(
            label: context.t('Updated', 'Mis à jour'),
            width: 116,
            from: 560,
            cell: (context, row) => Cell(context.lang.ago(row.updatedAt)),
          ),
          Col(
            label: context.t('Status', 'État'),
            width: 158,
            cell: (context, row) => context.status(row.status),
          ),
        ],
        panel: (context, row, action) {
          if (action == 'all') {
            final jobs = [
              for (final job in c.rows().lastValue?.items ?? const <Job>[])
                if (job.retryable) job,
            ];
            return _RetryForm(c, jobs);
          }
          if (row == null) return null;
          if (action == 'retry') return _RetryForm(c, [row]);
          return Inspector(
            key: ValueKey(row.id),
            leading: SchoolCrest(row.schoolId, size: 44),
            title: row.kind,
            subtitle: SchoolLink(row.schoolId, crest: false),
            status: [context.status(row.status)],
            onClose: c.close,
            actions: [
              if (can && row.retryable)
                FilledButton.icon(
                  onPressed: () => c.act('retry'),
                  icon: const Icon(Icons.replay, size: 18),
                  label: Text(context.t('Retry', 'Relancer')),
                ),
            ],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!row.retryable)
                  Notice(
                    context.t(
                      'This job cannot be retried from here.',
                      'Cette tâche ne peut pas être relancée d’ici.',
                    ),
                    tone: Tone.neutral,
                  ),
                Facts([
                  (
                    context.t('Failure code', 'Code d’échec'),
                    row.failureCode == null ? '—' : CopyableId(row.failureCode!),
                  ),
                  (context.t('Tries', 'Essais'), context.lang.number(row.attempts)),
                  (
                    context.t('Last updated', 'Dernière mise à jour'),
                    context.lang.dateTime(row.updatedAt),
                  ),
                  (context.t('Job ID', 'Identifiant'), CopyableId(row.id)),
                ]),
                const SizedBox(height: Gap.sm),
                if (row.failureCode != null)
                  PanelLink(
                    icon: Icons.filter_alt_outlined,
                    label: context.t(
                      'Other jobs with this failure',
                      'Autres tâches avec cet échec',
                    ),
                    onTap: () => context.nav.open('/jobs', {'failureCode': row.failureCode}),
                  ),
              ],
            ),
          );
        },
      );
    },
  );
}

class _RetryForm extends StatelessWidget {
  const _RetryForm(this.c, this.jobs);
  final JobsController c;
  final List<Job> jobs;

  @override
  Widget build(BuildContext context) {
    final many = jobs.length > 1;
    return Inspector(
      title: many
          ? context.t('Retry ${jobs.length} jobs', 'Relancer ${jobs.length} tâches')
          : context.t('Retry job', 'Relancer la tâche'),
      subtitle: many
          ? LWatch(() {
              final progress = c.progress();
              return Text(
                progress == null
                    ? context.t('From the current page', 'De la page actuelle')
                    : context.t(
                        '${progress.$1} of ${progress.$2} done',
                        '${progress.$1} sur ${progress.$2}',
                      ),
                style: context.type.bodySmall,
              );
            })
          : jobs.isEmpty
          ? null
          : Text(jobs.first.kind, style: context.type.bodySmall),
      onClose: () async {
        if (await context.drafts.confirmLeave(context)) c.endAction();
      },
      scroll: false,
      child: PanelForm(
        submit: many ? context.t('Retry all', 'Tout relancer') : context.t('Retry', 'Relancer'),
        items: [
          NoteItem(
            many
                ? context.t(
                    'Each job is queued again if it is still eligible, with the same reason.',
                    'Chaque tâche encore admissible est remise en file avec le même motif.',
                  )
                : context.t(
                    'The job is queued again if it is still eligible.',
                    'La tâche est remise en file si elle est encore admissible.',
                  ),
          ),
          TextItem.reason(context.t('Reason', 'Motif')),
        ],
        onSubmit: (v) {
          final reason = v['reason']! as String;
          if (many) return c.retryAll(jobs, reason, context.t);
          return c.attempt(context.t, () => c.retry(jobs.first, reason));
        },
        onCancel: c.endAction,
        onDone: () {
          c.endAction();
          context.attention.refresh();
          showToast(
            ScaffoldMessenger.of(context),
            many
                ? context.t('${jobs.length} jobs queued', '${jobs.length} tâches en file')
                : context.t('Job queued', 'Tâche en file'),
          );
        },
      ),
    );
  }
}

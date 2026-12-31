import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_period.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../../core/week.dart';
import '../shared/list_bench.dart';
import 'correction_diff.dart';

const _topics = ['corrections'];
const _workflows = ['grades', 'attendance', 'report_comments', 'logbook', 'discipline'];
const _statuses = [
  'pending',
  'approved_pending_publication',
  'published',
  'approved',
  'rejected',
  'withdrawn',
];

StatusPill _pill(String status, CorrectionWords words) => StatusPill(
  words.state(status),
  tone: switch (status) {
    'pending' => Tone.warn,
    'published' || 'approved' => Tone.ok,
    'approved_pending_publication' => Tone.info,
    'rejected' => Tone.danger,
    _ => Tone.neutral,
  },
);

/// What teachers asked to change after the fact. One queue, read from the top:
/// deciding on a request opens the next one.
class CorrectionsPage extends StatelessWidget {
  const CorrectionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final words = CorrectionWords(t);
    List<Json> facet(ListPage? page, String key) => (page?.extra as Json?)?.list(key) ?? const [];
    return ListBench(
      base: '/school/corrections',
      byPath: true,
      title: t('To review', 'À valider'),
      topics: _topics,
      defaults: const {'status': 'pending'},
      panelWidth: 560,
      search: t('Student, class, teacher or reason', 'Élève, classe, enseignant ou motif'),
      load: (query) async {
        final from = query['from'], to = dayOf(query['to']);
        final page = await work.client.listTeacherCorrections({
          'workflow': ?query['workflow'],
          'status': query['status'] ?? 'pending',
          'periodId': ?query['periodId'],
          'classGroupId': ?query['classGroupId'],
          'teacherSubjectId': ?query['teacherSubjectId'],
          'studentId': ?query['studentId'],
          if (query.text.isNotEmpty) 'search': query.text,
          if (from != null) 'from': schoolInstant(work, from, '00:00').toIso8601String(),
          if (to != null)
            'to': schoolInstant(
              work,
              dayKey(addDays(to, 1)),
              '00:00',
            ).subtract(const Duration(milliseconds: 1)).toIso8601String(),
          'offset': query.offset,
          'limit': pageSize,
        });
        final items = page.list('items');
        final total = page.i('total');
        return ListPage(
          items,
          offset: query.offset,
          total: total,
          more: items.isNotEmpty && query.offset + items.length < total,
          extra: page.obj('filters'),
        );
      },
      labelOf: (row) => row.opt('title') ?? words.workflow(row.s('workflow')),
      emptyTitle: t('Nothing is waiting for you', 'Rien ne vous attend'),
      emptyDetail: t(
        'Changes teachers ask for after the fact appear here.',
        'Les changements demandés après coup par les enseignants apparaissent ici.',
      ),
      emptyIcon: Icons.task_alt,
      filters: (context, bench) => [
        ChoiceFilter<String>(
          label: t('Status', 'Statut'),
          value: bench.filterOrNull('status'),
          options: {for (final key in _statuses) key: words.state(key)},
          onChanged: (value) => bench.setFilter({'status': value ?? 'pending'}),
        ),
        ChoiceFilter<String>(
          label: t('Class', 'Classe'),
          value: bench.filterOrNull('classGroupId'),
          options: {
            for (final o in facet(bench.page().lastValue, 'classes')) o.s('value'): o.s('label'),
          },
          onChanged: (value) => bench.setFilter({'classGroupId': value}),
        ),
        ChoiceFilter<String>(
          label: t('Teacher', 'Enseignant'),
          value: bench.filterOrNull('teacherSubjectId'),
          options: {
            for (final o in facet(bench.page().lastValue, 'teachers')) o.s('value'): o.s('label'),
          },
          onChanged: (value) => bench.setFilter({'teacherSubjectId': value}),
        ),
        ChoiceFilter<String>(
          label: t('Student', 'Élève'),
          value: bench.filterOrNull('studentId'),
          options: {
            for (final o in facet(bench.page().lastValue, 'students')) o.s('value'): o.s('label'),
          },
          onChanged: (value) => bench.setFilter({'studentId': value}),
        ),
        // Only marks and report comments belong to a term.
        if (const {null, 'grades', 'report_comments'}.contains(bench.filterOrNull('workflow')))
          ChoiceFilter<String>(
            label: t('Term', 'Période'),
            value: bench.filterOrNull('periodId'),
            options: {for (final p in schoolPeriods(work)) p.id: p.s('name')},
            onChanged: (value) => bench.setFilter({'periodId': value}),
          ),
        PeriodFilter(
          from: bench.filterOrNull('from'),
          to: bench.filterOrNull('to'),
          onChanged: (from, to) => bench.setFilter({'from': from, 'to': to}),
        ),
      ],
      intro: (context, bench, _) => _Kinds(bench),
      columns: [
        Col(
          label: t('Request', 'Demande'),
          flex: 4,
          cell: (_, row) =>
              TwoLine(row.opt('title') ?? words.workflow(row.s('workflow')), row.opt('reason')),
        ),
        Col(
          label: t('Student and class', 'Élève et classe'),
          flex: 3,
          from: 620,
          cell: (_, row) => TwoLine(_people(row.list('students'), t), row.opt('className')),
        ),
        Col(
          label: t('Teacher', 'Enseignant'),
          flex: 2,
          from: 820,
          cell: (_, row) => Cell(row.s('teacherName')),
        ),
        Col(
          label: t('Asked', 'Demandé'),
          width: 120,
          from: 520,
          cell: (_, row) => Cell(lang.ago(row.opt('createdAt'))),
        ),
        Col(
          label: t('Status', 'Statut'),
          width: 150,
          from: 700,
          cell: (_, row) => _pill(row.s('status'), words),
        ),
      ],
      csvName: 'corrections',
      csv: [
        (t('Kind', 'Type'), (r) => words.workflow(r.s('workflow'))),
        (t('Request', 'Demande'), (r) => r['title']),
        (t('Reason', 'Motif'), (r) => r['reason']),
        (
          t('Students', 'Élèves'),
          (r) => [for (final s in r.list('students')) s['name']].join(', '),
        ),
        (t('Class', 'Classe'), (r) => r['className']),
        (t('Teacher', 'Enseignant'), (r) => r['teacherName']),
        (t('Asked', 'Demandé'), (r) => r['createdAt']),
        (t('Status', 'Statut'), (r) => words.state(r.s('status'))),
      ],
      panel: (context, bench, id, row) => id == null ? null : _Review(bench, id, key: ValueKey(id)),
    );
  }

  static String _people(List<Json> students, Translate t) => switch (students) {
    [] => '—',
    [final one] => one.s('name'),
    [final one, ...final rest] => t(
      '${one['name']} and ${rest.length} more',
      '${one['name']} et ${rest.length} autre${rest.length == 1 ? '' : 's'}',
    ),
  };
}

/// Each kind of request with how many wait, so nothing hides behind a filter.
class _Kinds extends StatelessWidget {
  const _Kinds(this.bench);
  final Bench bench;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final work = context.work;
    final words = CorrectionWords(t);
    final status = bench.filter('status');
    Widget strip(Map<String, int> counts) => TabStrip(
      value: bench.filter('workflow'),
      tabs: {
        '': t('All', 'Tout'),
        for (final key in _workflows)
          key: counts[key] == null || counts[key] == 0
              ? words.workflow(key)
              : '${words.workflow(key)} (${counts[key]})',
      },
      onChanged: (value) => bench.setFilter({
        'workflow': value.isEmpty ? null : value,
        if (!const {'', 'grades', 'report_comments'}.contains(value)) 'periodId': null,
      }),
    );
    return Reads<Map<String, int>>(
      key: ValueKey(status),
      topics: _topics,
      load: () async {
        final totals = await [
          for (final key in _workflows)
            work.client.listTeacherCorrections({
              'workflow': key,
              'status': status,
              'offset': 0,
              'limit': 1,
            }),
        ].wait;
        return {for (final (i, key) in _workflows.indexed) key: totals[i].i('total')};
      },
      waiting: strip(const {}),
      failed: (_, _, _) => strip(const {}),
      builder: (_, counts) => strip(counts),
    );
  }
}

class _Review extends StatelessWidget {
  const _Review(this.bench, this.id, {super.key});
  final Bench bench;
  final String id;

  @override
  Widget build(BuildContext context) => Reads<Json>(
    topics: _topics,
    load: () => context.work.client.getTeacherCorrection({'correctionId': id}),
    waiting: Inspector(
      title: context.t('Request', 'Demande'),
      onClose: bench.close,
      child: const LoadingState(),
    ),
    failed: (context, error, retry) => Inspector(
      title: context.t('Request', 'Demande'),
      onClose: bench.close,
      child: ReadFailure(bench, error, retry),
    ),
    builder: _view,
  );

  Widget _view(BuildContext context, Json detail) {
    final t = context.t;
    final lang = context.lang;
    final words = CorrectionWords(t);
    final row = detail.obj('correction');
    final about = detail.obj('context');
    final allowed = detail.obj('allowedActions');
    final students = about.list('students');
    final changes = correctionDiff(detail, t);
    final legacy = legacyDiff(detail);
    final consequences = (row['consequences'] as List? ?? const []).cast<String>();
    final document = (detail['original'] as Json?)?['documentOutcome'] as Json?;
    final revisions = row.list('revisions');
    final history = detail.list('history');
    final workflow = row.s('workflow');

    if (bench.action == 'reject' && allowed.on('reject')) {
      return FormPanel.on(
        bench,
        title: t('Refuse the request', 'Refuser la demande'),
        submit: t('Refuse', 'Refuser'),
        danger: true,
        items: [
          NoteItem(
            t(
              'The teacher sees this reason. Nothing changes in the record.',
              'L’enseignant voit ce motif. Rien ne change dans le dossier.',
            ),
          ),
          TextItem.reason(t('Why?', 'Pourquoi ?')),
        ],
        onSubmit: (values) => _send(context, row, 'reject', reason: values.s('reason')),
        done: t('Request refused.', 'Demande refusée.'),
        onDone: _next,
      );
    }

    final related = <Widget>[
      if (workflow == 'grades' && row.opt('assessmentId') != null)
        ?_link(
          context,
          t('Open the assessment', 'Ouvrir l’évaluation'),
          '/classes/${row['classGroupId']}/evaluations/${row['assessmentId']}',
          context.canAny(const ['ASSESSMENT_READ', 'ASSESSMENT_MANAGE']),
        ),
      if (workflow == 'discipline')
        ?_link(
          context,
          t('Open the incident', 'Ouvrir l’incident'),
          '/school/events/${row['targetId']}',
          context.can('DISCIPLINE_READ'),
        ),
      for (final s in students.take(6))
        if (context.can('STUDENT_READ'))
          PanelLink(
            icon: Icons.person_outline,
            label: s.s('name'),
            onTap: () => context.nav.peek('student', s.id),
          ),
    ];
    return Inspector(
      cards: true,
      title: bench.selected?.opt('title') ?? words.workflow(workflow),
      subtitle: Text(
        [
          words.workflow(workflow),
          ?about.opt('className'),
          ?about.opt('teacherName'),
          lang.dateTime(row.opt('createdAt')),
        ].join(' · '),
      ),
      onClose: bench.close,
      status: [_pill(row.s('status'), words)],
      trailing: [
        for (final (delta, icon, label) in [
          (-1, Icons.keyboard_arrow_up, t('Previous request', 'Demande précédente')),
          (1, Icons.keyboard_arrow_down, t('Next request', 'Demande suivante')),
        ])
          IconButton(
            tooltip: label,
            onPressed: bench.neighbour(delta) == null
                ? null
                : () => bench.open(bench.neighbour(delta)!),
            icon: Icon(icon),
          ),
      ],
      actions: [
        for (final choice in const ['approve', 'publish', 'reject', 'withdraw'])
          if (allowed.on(choice))
            choice == 'reject'
                ? OutlinedButton(
                    onPressed: () => bench.act('reject'),
                    child: Text(t('Refuse', 'Refuser')),
                  )
                : AsyncButton(
                    label: words.decision(choice),
                    primary: choice != 'withdraw',
                    onPressed: () => _decide(context, row, choice, consequences),
                  ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionCard(t('Why', 'Pourquoi'), children: [SelectableText(row.s('reason'))]),
          SectionCard(
            t('What changes', 'Ce qui change'),
            children: [
              if (changes.isEmpty)
                Text(
                  t(
                    'The record already holds these values.',
                    'Le dossier contient déjà ces valeurs.',
                  ),
                )
              else
                DiffTable(changes),
              if (row.on('legacyNeedsReview')) ...[
                const SizedBox(height: Gap.md),
                Notice(
                  t(
                    'This request was made in the previous app. Check how its progress was converted.',
                    'Cette demande vient de l’ancienne application. Vérifiez la conversion de la progression.',
                  ),
                  tone: Tone.warn,
                ),
              ],
            ],
          ),
          if (legacy.isNotEmpty) ...[
            SectionCard(
              t('Original percentages', 'Pourcentages d’origine'),
              children: [DiffTable(legacy)],
            ),
          ],
          if (consequences.isNotEmpty) ...[
            SectionCard(
              t('What follows', 'Ce que cela entraîne'),
              children: [
                for (final key in consequences)
                  Padding(
                    padding: const EdgeInsets.only(bottom: Gap.sm),
                    child: Notice(words.consequence(key), tone: Tone.warn),
                  ),
              ],
            ),
          ],
          if (document != null) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.md),
              child: Notice(
                words.document(document.s('status')),
                live: true,
                tone: switch (document['status']) {
                  'ready' => Tone.ok,
                  'requested' || 'rendering' => Tone.info,
                  _ => Tone.danger,
                },
                action: switch (document['status']) {
                  'requested' || 'rendering' => TextButton(
                    onPressed: () => context.session.touch(_topics),
                    child: Text(t('Check again', 'Vérifier')),
                  ),
                  'failed' when document.opt('issuanceId') != null => TextButton(
                    onPressed: () => runNow(
                      context,
                      () => context.session.run('retry-document-issuance', {
                        'issuanceId': document['issuanceId'],
                      }, touches: _topics),
                      done: t(
                        'The report is being prepared again.',
                        'Le bulletin est de nouveau en préparation.',
                      ),
                    ),
                    child: Text(t('Try again', 'Relancer')),
                  ),
                  _ => null,
                },
              ),
            ),
          ],
          if (row.opt('rejectionReason') case final why?) ...[
            SectionCard(t('Reason for refusing', 'Motif du refus'), children: [Text(why)]),
          ],

          if (related.isNotEmpty)
            SectionCard(t('Go to', 'Aller à'), children: [Ruled(gap: 0, related)]),
          if (revisions.isNotEmpty || history.isNotEmpty) ...[
            SectionCard(
              t('History', 'Historique'),
              children: [
                Ruled(gap: 2, [
                  for (final revision in revisions)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TwoLine(
                            t('Request changed', 'Demande modifiée'),
                            '${lang.dateTime(revision.opt('at'))} · ${revision['reason']}',
                          ),
                          for (final d in correctionDiff(detail, t, revision: revision))
                            Text(
                              '${d.label} : ${d.before} → ${d.proposed}',
                              style: context.type.bodySmall,
                            ),
                        ],
                      ),
                    ),
                  for (final event in history)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: TwoLine(
                        words.history(event.s('action')),
                        lang.dateTime(event.opt('at')),
                      ),
                    ),
                  if (row.opt('decidedAt') case final decided?)
                    TwoLine(t('Decision', 'Décision'), lang.dateTime(decided)),
                ]),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget? _link(BuildContext context, String label, String path, bool show) => show
      ? PanelLink(icon: Icons.arrow_outward, label: label, onTap: () => context.nav.open(path))
      : null;

  /// The request after this one that still waits, or the one before.
  void _next() {
    Json? found;
    final items = bench.page.value.lastValue?.items ?? const <Json>[];
    final at = items.indexWhere((row) => row.id == id);
    for (final row in [...items.skip(at + 1), ...items.take(at < 0 ? 0 : at)]) {
      if (row['status'] == 'pending' && row.id != id) {
        found = row;
        break;
      }
    }
    found == null ? bench.close() : bench.openId(found.id);
  }

  Future<void> _send(
    BuildContext context,
    Json row,
    String choice, {
    String? reason,
    bool confirmed = false,
  }) {
    final marks = row['workflow'] == 'grades';
    final command = choice == 'publish'
        ? 'publish-report-comment-correction'
        : '$choice-${marks ? 'assessment-marks' : 'teacher'}-correction';
    return context.session.run(
      command,
      {
        'correctionId': id,
        'expectedVersion': row['version'],
        'reason': ?reason,
        if (!marks) 'confirmConsequences': confirmed,
      },
      touches: const [
        'corrections',
        'grades',
        'assessments',
        'attendance',
        'logbook',
        'incidents',
        'reports',
      ],
    );
  }

  Future<void> _decide(
    BuildContext context,
    Json row,
    String choice,
    List<String> consequences,
  ) async {
    final t = context.t;
    final words = CorrectionWords(t);
    // A plain approval needs no second question. One that replaces a decision
    // or a published report does.
    final weighty = consequences.where((c) => c != 'review_discipline_outcomes').toList();
    final asks = choice != 'approve' || weighty.isNotEmpty;
    if (asks) {
      final sure = await confirm(
        context,
        title: '${words.decision(choice)} ?'.replaceFirst(' ?', t('?', ' ?')),
        detail: switch (choice) {
          'publish' => t(
            'The corrected report replaces the one families can see.',
            'Le bulletin corrigé remplace celui que voient les familles.',
          ),
          'withdraw' => t(
            'The request is closed and nothing changes.',
            'La demande est close et rien ne change.',
          ),
          _ => weighty.map(words.consequence).join('\n\n'),
        },
        action: words.decision(choice),
        danger: choice == 'withdraw',
      );
      if (!sure || !context.mounted) return;
    }
    final done = await runNow(
      context,
      () => _send(context, row, choice, confirmed: asks),
      done: switch (choice) {
        'approve' => t('Request approved.', 'Demande approuvée.'),
        'publish' => t('Report published again.', 'Bulletin publié de nouveau.'),
        _ => t('Request withdrawn.', 'Demande retirée.'),
      },
    );
    if (done) _next();
  }
}

/// Before and after, side by side.
class DiffTable extends StatelessWidget {
  const DiffTable(this.changes, {super.key});
  final List<CorrectionDiff> changes;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final head = context.type.bodySmall;
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 420;
        Widget value(String text, {bool now = false}) => Text(
          text,
          style: now
              ? TextStyle(fontWeight: FontWeight.w600, color: context.ed.ink)
              : TextStyle(color: context.ed.muted),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (wide)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    const Expanded(child: SizedBox()),
                    Expanded(child: Text(t('Now', 'Actuellement'), style: head)),
                    Expanded(child: Text(t('Asked for', 'Demandé'), style: head)),
                  ],
                ),
              ),
            for (final d in changes)
              Container(
                padding: const EdgeInsets.symmetric(vertical: Gap.sm),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: context.ed.line)),
                ),
                child: wide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: Gap.sm,
                        children: [
                          Expanded(child: Text(d.label)),
                          Expanded(child: value(d.before)),
                          Expanded(child: value(d.proposed, now: true)),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(d.label, style: head),
                          value('${t('Now', 'Actuellement')} : ${d.before}'),
                          value('${t('Asked for', 'Demandé')} : ${d.proposed}', now: true),
                        ],
                      ),
              ),
          ],
        );
      },
    );
  }
}

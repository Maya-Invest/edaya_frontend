import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/book.dart';
import '../../core/listing.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import 'campaign_answers.dart';
import 'campaign_form.dart';
import 'campaign_steps.dart';

/// Asks families about the lessons of each class, once or twice a year.
class CampaignsPage extends StatelessWidget {
  const CampaignsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final manage = work.can('FAMILY_FEEDBACK_CAMPAIGN_MANAGE');
    return ListBench(
      base: '/school/family-feedback',
      title: t('Family feedback', 'Avis des familles'),
      byPath: true,
      wide: true,
      topics: const ['feedback'],
      load: (query) async {
        if (work.yearId == null) return const ListPage([], total: 0);
        // The export answers with the whole year in one read.
        final found = await work.client.getStaffFeedbackHistoryExport({
          'academicYearId': work.yearId,
          'lang': lang.code,
          if (query.text.isNotEmpty) 'q': query.text,
          'status': ?query['status'],
        });
        return ListPage.all(found.list('items'), const ListQuery({}));
      },
      search: t('Search campaigns', 'Rechercher une campagne'),
      labelOf: (row) => row.s('title'),
      emptyIcon: Icons.rate_review_outlined,
      emptyTitle: work.yearId == null
          ? t('Open a school year first', 'Ouvrez d’abord une année scolaire')
          : t('No campaign this year', 'Aucune campagne cette année'),
      emptyDetail: t(
        'Families answer a short questionnaire about each subject. Teachers later see grouped results, never who answered.',
        'Les familles répondent à un court questionnaire sur chaque matière. Les enseignants voient ensuite des résultats groupés, jamais qui a répondu.',
      ),
      emptyAction: !manage || work.yearId == null
          ? null
          : (_, bench) => FilledButton(
              onPressed: bench.create,
              child: Text(t('Prepare a campaign', 'Préparer une campagne')),
            ),
      actions: (context, bench, _) => [
        if (manage && work.yearId != null)
          FilledButton.icon(
            onPressed: bench.create,
            icon: const Icon(Icons.add, size: 18),
            label: Text(t('New campaign', 'Nouvelle campagne')),
          ),
      ],
      filters: (context, bench) => [
        ChoiceFilter<String>(
          label: t('Status', 'Statut'),
          value: bench.filterOrNull('status'),
          options: {for (final key in campaignStates) key: campaignState(key, t)},
          onChanged: (value) => bench.setFilter({'status': value}),
        ),
      ],
      columns: [
        Col(
          label: t('Campaign', 'Campagne'),
          flex: 4,
          cell: (_, row) => TwoLine(
            row.s('title'),
            [
              row.s('templateTitle'),
              row.i('classCount') == 1
                  ? t('1 class', '1 classe')
                  : t('${row.i('classCount')} classes', '${row.i('classCount')} classes'),
            ].join(' · '),
          ),
        ),
        Col(
          label: t('Answers', 'Réponses'),
          width: 150,
          from: 560,
          cell: (_, row) => AnswerRate(row),
        ),
        Col(
          label: t('Closes', 'Clôture'),
          width: 124,
          from: 700,
          cell: (_, row) => Cell(
            row.opt('closesAt') == null ? '—' : lang.date(schoolTime(work, row.opt('closesAt'))),
          ),
        ),
        Col(
          label: t('Status', 'Statut'),
          width: 124,
          from: 440,
          cell: (_, row) => CampaignStatus(row.opt('status')),
        ),
      ],
      csvName: 'family-feedback',
      csv: [
        (t('Title', 'Titre'), (r) => r['title']),
        (t('Questionnaire', 'Questionnaire'), (r) => r['templateTitle']),
        (t('Classes', 'Classes'), (r) => r['classCount']),
        (t('Answers', 'Réponses'), (r) => r['completedSlotCount']),
        (t('Expected', 'Attendues'), (r) => r['eligibleSlotCount']),
        (t('Status', 'Statut'), (r) => campaignState(r.opt('status'), t)),
        (t('Closes', 'Clôture'), (r) => schoolTime(work, r.opt('closesAt'))),
      ],
      panel: (context, bench, id, row) {
        if (id == null) {
          return bench.action == 'new' && manage && work.yearId != null
              ? CampaignForm.open(bench, null)
              : null;
        }
        return Reads<CampaignFile>(
          key: ValueKey(id),
          topics: const ['feedback'],
          load: () => CampaignFile.load(work, context.book, id),
          waiting: Inspector(
            title: row?.s('title') ?? '',
            onClose: bench.close,
            child: const LoadingState(),
          ),
          failed: (context, error, retry) => ReadFailure(bench, error, retry),
          builder: (context, file) => _panel(context, bench, file),
        );
      },
    );
  }

  static Widget _panel(BuildContext context, Bench bench, CampaignFile file) {
    final work = context.work;
    if (bench.action == 'edit' && file.editable && file.manages(work)) {
      return CampaignForm.open(bench, file.row);
    }
    if (bench.action == 'theme' && file.moderates(work)) {
      final target = file.mine.where((x) => x.id == bench.subject).firstOrNull ?? file.mine.first;
      return CommentsPanel(bench, file, target);
    }
    final step = CampaignStep.values.where((s) => s.name == bench.action).firstOrNull;
    if (step != null && step.offered(work, file.row) && file.blocker(step) == null) {
      return StepForm(bench, file, step);
    }
    return _Campaign(bench, file);
  }
}

/// How many families answered out of those asked.
class AnswerRate extends StatelessWidget {
  const AnswerRate(this.row, {super.key});
  final Json row;

  @override
  Widget build(BuildContext context) {
    final asked = row.i('eligibleSlotCount');
    final done = row.i('completedSlotCount');
    if (asked == 0) return const Cell('—');
    final lang = context.lang;
    return Semantics(
      label: context.t('$done of $asked answers', '$done réponses sur $asked'),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${lang.number(done)} / ${lang.number(asked)}',
            style: context.type.bodyMedium!.copyWith(fontFeatures: tabular),
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              minHeight: 5,
              value: (done / asked).clamp(0.0, 1.0),
              backgroundColor: context.ed.fill,
              color: context.ed.primary,
            ),
          ),
        ],
      ),
    );
  }
}

/// One campaign with the names it needs.
class CampaignFile {
  const CampaignFile(this.row, this.classes);
  final Json row;

  /// The names of its classes, in order.
  final List<String> classes;

  String get status => row.s('status');
  bool get editable => const {'draft', 'scheduled'}.contains(status);
  bool get over => const {'closed', 'published', 'archived'}.contains(status);
  bool get purged => row.opt('answersPurgedAt') != null;

  /// The questions as asked, or as they stand while it is prepared.
  Json get form =>
      row['templateSnapshot'] == null ? row.obj('template') : row.obj('templateSnapshot');
  List<Json> get questions =>
      form.list('questions')..sort((a, b) => a.i('order').compareTo(b.i('order')));

  List<Json> get targets => row.list('targets');

  /// The lessons whose comments this person may read. Never their own.
  List<Json> get mine => [
    for (final row in targets)
      if (row.on('canModerate')) row,
  ];

  bool manages(Workspace work) => work.can('FAMILY_FEEDBACK_CAMPAIGN_MANAGE');
  bool moderates(Workspace work) =>
      work.can('FAMILY_FEEDBACK_MODERATE') && row.on('allowComment') && !purged && mine.isNotEmpty;

  /// Summaries are written between the end of the answers and publication.
  bool get summarises => status == 'closed';

  String? blocker(CampaignStep step) => campaignBlocker(row, step);

  static Future<CampaignFile> load(Workspace work, Book book, String id) async {
    final row = await work.client.runQuery('get-family-feedback-campaign', {'id': id});
    if (row.id != id || row['academicYearId'] != work.yearId) throw ApiError(404, null);
    var names = <String, String>{
      for (final x in row.list('targets')) x.s('classGroupId'): x.s('classNameSnapshot'),
    };
    final ids = row.strings('classGroupIds');
    if (ids.any((c) => !names.containsKey(c)) && work.can('CLASS_READ')) {
      names = {...namesOf(await book.classes()), ...names};
    }
    return CampaignFile(row, [for (final c in ids) ?names[c]]);
  }
}

class _Campaign extends StatelessWidget {
  const _Campaign(this.bench, this.file);
  final Bench bench;
  final CampaignFile file;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final work = context.work;
    final row = file.row;
    final comments = row.on('allowComment') && work.can('FAMILY_FEEDBACK_MODERATE');
    final tabs = {
      '': t('Overview', 'Vue d’ensemble'),
      'audience': t('Who is asked', 'Familles interrogées'),
      if (comments) 'moderation': t('Comments', 'Commentaires'),
      'results': t('Results', 'Résultats'),
    };
    final tab = tabs.containsKey(bench.tab) ? bench.tab : '';
    final steps = [
      for (final step in CampaignStep.values)
        if (step.offered(work, row)) step,
    ];
    final primary = steps.where((s) => s.leads && file.blocker(s) == null).firstOrNull;
    final problem = steps.map(file.blocker).nonNulls.firstOrNull;
    return Inspector(
      cards: true,
      title: row.s('title'),
      subtitle: Text(row.s('templateTitle')),
      status: [CampaignStatus(file.status)],
      onClose: bench.close,
      actions: [
        if (primary != null)
          FilledButton(onPressed: () => bench.act(primary.name), child: Text(primary.label(t))),
        if (file.editable && file.manages(work))
          OutlinedButton(onPressed: () => bench.act('edit'), child: Text(t('Edit', 'Modifier'))),
        for (final step in steps)
          if (step != primary && file.blocker(step) == null)
            TextButton(onPressed: () => bench.act(step.name), child: Text(step.label(t))),
      ],
      tabs: TabStrip(value: tab, tabs: tabs, onChanged: bench.show),
      child: switch (tab) {
        'audience' => CampaignAudience(file),
        'moderation' => CampaignComments(bench, file),
        'results' => CampaignResults(bench, file),
        _ => _Overview(file, problem),
      },
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview(this.file, this.problem);
  final CampaignFile file;

  /// What keeps the next step from being taken.
  final String? problem;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final row = file.row;
    String moment(String key) => lang.dateTime(schoolTime(work, row.opt(key)));
    // A planned date that was kept to the minute says nothing more.
    bool kept(String plan, String real) =>
        row.opt(real) != null && schoolTime(work, row.opt(plan)) == schoolTime(work, row.opt(real));
    final term = work.periods.where((p) => p.id == row['academicPeriodId']).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (problem != null) ...[
          Notice(blockerText(problem!, t), tone: Tone.warn),
          const SizedBox(height: Gap.md),
        ],
        SectionCard(
          t('Progress', 'Avancement'),
          children: [
            StepTrail(file.status),
            if (row.i('eligibleSlotCount') > 0) ...[
              const SizedBox(height: Gap.md),
              SizedBox(width: 280, child: AnswerRate(row)),
            ],
          ],
        ),

        SectionCard(
          t('Details', 'Détails'),
          children: [
            Facts([
              (t('Covers', 'Porte sur'), term?.s('name') ?? t('The whole year', 'Toute l’année')),
              (
                t('Classes', 'Classes'),
                file.classes.isEmpty ? '${row.i('classCount')}' : file.classes.join(', '),
              ),
              (
                t('Comments', 'Commentaires'),
                row.on('allowComment')
                    ? t('Families may leave one', 'Les familles peuvent en laisser un')
                    : t('Not asked', 'Non demandés'),
              ),
              for (final (key, real, label) in [
                ('opensAt', 'openedAt', t('Opens', 'Ouverture prévue')),
                ('closesAt', 'closedAt', t('Closes', 'Clôture prévue')),
              ])
                if (row.opt(key) != null && !kept(key, real)) (label, moment(key)),
              for (final (key, label) in [
                ('openedAt', t('Opened', 'Ouverte le')),
                ('closedAt', t('Closed', 'Clôturée le')),
                ('publishedAt', t('Published', 'Publiée le')),
                ('cancelledAt', t('Cancelled', 'Annulée le')),
                ('archivedAt', t('Archived', 'Archivée le')),
                ('answersPurgedAt', t('Answers deleted', 'Réponses supprimées le')),
              ])
                if (row.opt(key) != null) (label, moment(key)),
            ]),
          ],
        ),
        SectionCard(
          t('Questions', 'Questions'),
          children: [
            Ruled(gap: 0, [
              for (final (i, question) in file.questions.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: Gap.sm),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 28,
                        child: Text('${i + 1}.', style: TextStyle(color: context.ed.muted)),
                      ),
                      Expanded(child: TwoLine(question.s('label'), question.opt('description'))),
                    ],
                  ),
                ),
            ]),
            const SizedBox(height: Gap.md),
            Notice(
              t(
                'Answers are confidential and shown in groups. Only moderators read individual comments, never the teacher concerned. These results are not grades.',
                'Les réponses sont confidentielles et regroupées. Seuls les modérateurs lisent les commentaires, jamais l’enseignant concerné. Ces résultats ne sont pas des notes.',
              ),
            ),
          ],
        ),
      ],
    );
  }
}

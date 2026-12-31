import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_period.dart';
import '../../core/scope.dart';
import '../reports/report.dart';
import '../shared/documents.dart';
import '../shared/list_bench.dart';
import '../shared/terms.dart';
import 'student_file.dart';

Future<List<Json>> _cards(StudentFile file) async => [
  for (final row in await file.work.client.results.listAll({
    'studentId': file.id,
    'periodId': {
      r'$in': [for (final p in file.work.periods) p.id],
    },
  }))
    if (row['academicYearId'] == file.work.yearId) row,
];

/// `term` or `annual:term` or `draft:term`, as kept in the address.
({String? period, bool annual, bool published}) _read(Bench bench, Workspace work) {
  final raw = bench.term ?? '';
  final parts = raw.split(':');
  final id = parts.last;
  return (
    period: work.periods.any((p) => p.id == id)
        ? id
        : termOf(work, bench.filterOrNull('periodId'))?.id,
    annual: parts.first == 'annual',
    published: parts.first == 'published',
  );
}

class StudentReport extends StatelessWidget {
  const StudentReport(this.bench, this.file, {super.key});
  final Bench bench;
  final StudentFile file;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final work = file.work;
    if (work.periods.isEmpty) {
      return Notice(
        t(
          'This school year has no terms yet. Add them in Set-up → School years.',
          'Cette année n’a pas encore de périodes. Ajoutez-les dans Configuration → Années scolaires.',
        ),
      );
    }
    return Reads<(List<Json>, Map<String, String>)>(
      topics: const ['reports', 'grades'],
      load: () async {
        final cards = await _cards(file);
        return (cards, await teachersOf(work, cards));
      },
      builder: (context, data) {
        final (cards, teachers) = data;
        final at = _read(bench, work);
        final terms = schoolPeriods(work);
        final annual = cards.where(annualResult).toList();
        final found = [
          for (final card in cards)
            if (card['periodId'] == at.period && annualResult(card) == at.annual) card,
        ];
        final stored = found.length == 1 ? found.single : null;
        final pick = stored == null ? null : ReportPick(stored, draft: !at.published);
        final card = pick?.visible;
        final canCompute =
            file.can('REPORT_CARD_GENERATE') &&
            !at.annual &&
            (stored?['status'] != 'published' || file.can('REPORT_CARD_PUBLISH'));
        final canComment =
            card?['status'] == 'draft' &&
            stored?['status'] != 'published' &&
            card?['version'] is int &&
            file.can('REPORT_CARD_COMMENT');
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: Gap.sm,
              runSpacing: Gap.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Segmented<String>(
                  value: '${at.annual ? 'annual:' : ''}${at.period}',
                  options: {
                    for (final p in terms) p.id: p.s('name'),
                    for (final row in annual) 'annual:${row['periodId']}': t('Year', 'Année'),
                  },
                  onChanged: bench.setTerm,
                ),
                if (pick != null && pick.revision != null)
                  TextButton(
                    onPressed: () =>
                        bench.setTerm(pick.showsDraft ? 'published:${at.period}' : at.period),
                    child: Text(
                      pick.showsDraft
                          ? t('See the published version', 'Voir la version publiée')
                          : t('See the new draft', 'Voir le nouveau brouillon'),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: Gap.md),
            SectionCard(
              t('Report card', 'Bulletin'),
              children: [
                Wrap(
                  spacing: Gap.sm,
                  runSpacing: Gap.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (card != null) ReportStatus(card),
                    if (canCompute && at.period != null)
                      AsyncButton(
                        label: stored == null
                            ? t('Compute', 'Calculer')
                            : t('Compute again', 'Recalculer'),
                        icon: Icons.calculate_outlined,
                        onPressed: () => runNow(
                          context,
                          () => computeReport(
                            context,
                            studentId: file.id,
                            periodId: at.period!,
                            stored: stored,
                          ),
                          done: t('Computed.', 'Calculé.'),
                        ),
                      ),
                    if (canComment)
                      OutlinedButton(
                        onPressed: () => bench.act('comments', on: stored!.id),
                        child: Text(t('Comments', 'Appréciations')),
                      ),
                    if (card != null && file.can('REPORT_CARD_PUBLISH') && publishable(card))
                      AsyncButton(
                        label: t('Publish', 'Publier'),
                        icon: Icons.send_outlined,
                        onPressed: () => _publish(context, card),
                      ),
                    if (card?['status'] == 'published' && file.can('REPORT_CARD_EXPORT'))
                      AsyncButton(
                        label: t('Prepare the PDF', 'Préparer le PDF'),
                        icon: Icons.picture_as_pdf_outlined,
                        onPressed: () => requestDocument(
                          context,
                          template: at.annual ? 'annual-report-card.v1' : 'report-card.v1',
                          source: card!.id,
                          studentId: file.id,
                          classId: card.opt('classGroupId'),
                          periodId: at.period,
                        ),
                      ),
                    if (file.can('REPORT_CARD_GENERATE') || file.can('REPORT_CARD_PUBLISH'))
                      OutlinedButton(
                        onPressed: () => bench.act('annual', on: at.period),
                        child: Text(t('Annual report card', 'Bulletin annuel')),
                      ),
                    if (file.can('GRADE_VALIDATE') &&
                        card != null &&
                        card.strings('pendingCorrectionIds').isNotEmpty)
                      TextButton(
                        onPressed: () =>
                            context.nav.open('/school/corrections', {'workflow': 'grades'}),
                        child: Text(t('Corrections to review', 'Corrections à valider')),
                      ),
                  ],
                ),
              ],
            ),

            if (found.length > 1)
              Padding(
                padding: const EdgeInsets.only(bottom: Gap.md),
                child: Notice(
                  t(
                    'Two results exist for this term. Tell support which student and term this is.',
                    'Deux résultats existent pour cette période. Signalez l’élève et la période au support.',
                  ),
                  tone: Tone.danger,
                ),
              )
            else if (card == null)
              SectionCard(
                null,
                children: [
                  EmptyState(
                    icon: Icons.description_outlined,
                    title: t('No report card for this term', 'Pas de bulletin pour cette période'),
                    detail: canCompute
                        ? t(
                            'Compute it once the marks are in. Families see nothing until you publish.',
                            'Calculez-le une fois les notes saisies. Les familles ne voient rien avant la publication.',
                          )
                        : null,
                  ),
                ],
              )
            else
              ReportCard(card, teachers: teachers),
            if (stored != null && stored.list('publicationHistory').isNotEmpty)
              SectionCard(
                t('Earlier versions', 'Versions précédentes'),
                children: [
                  Ruled(gap: 4, [
                    for (final old in stored.list('publicationHistory').reversed)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: TwoLine(
                          t('Version ${old['version']}', 'Version ${old['version']}'),
                          [
                            reportedGrade(old, context.lang),
                            if (old['publishedAt'] != null)
                              context.lang.date(old.day('publishedAt')),
                          ].join(' · '),
                        ),
                      ),
                  ]),
                ],
              ),
            SectionCard(
              t('PDFs', 'PDF'),
              children: [
                IssuedDocuments(
                  where: {'studentId': file.id, 'academicYearId': work.yearId},
                  only: (row) =>
                      row['templateKey'] == 'report-card.v1' ||
                      row['templateKey'] == 'annual-report-card.v1',
                  name: file.name,
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Future<void> _publish(BuildContext context, Json card) async {
    final t = context.t;
    final sure = await confirm(
      context,
      title: t('Publish this report card?', 'Publier ce bulletin ?'),
      detail: t(
        'The family of ${file.name} can read it at once.',
        'La famille de ${file.name} pourra le lire immédiatement.',
      ),
      action: t('Publish', 'Publier'),
    );
    if (!sure || !context.mounted) return;
    final session = context.session;
    await runNow(
      context,
      () => session.run(
        'publish-report-card-result',
        publishBody(card, session.momentOf('publish-${card.id}-${card['version']}')),
        touches: const ['reports'],
      ),
      done: t('Published.', 'Publié.'),
    );
  }
}

class ReportComments extends StatelessWidget {
  const ReportComments(this.bench, this.file, {super.key});
  final Bench bench;
  final StudentFile file;

  @override
  Widget build(BuildContext context) => FormRead<List<Json>>(
    bench,
    load: () => _cards(file),
    builder: (context, cards) {
      final t = context.t;
      final card = cards.where((c) => c.id == bench.subject).firstOrNull;
      if (card == null || card['status'] != 'draft') {
        return Inspector(
          title: t('Comments', 'Appréciations'),
          onClose: bench.endAction,
          child: Notice(
            t(
              'This report card is published. Compute it again to change the comments.',
              'Ce bulletin est publié. Recalculez-le pour modifier les appréciations.',
            ),
            tone: Tone.warn,
          ),
        );
      }
      return FormPanel.on(
        bench,
        title: t('Comments', 'Appréciations'),
        subtitle: Text(file.name),
        submit: t('Save comments', 'Enregistrer'),
        done: t('Comments saved.', 'Appréciations enregistrées.'),
        draft: 'comments-${card.id}-${card['version']}',
        allowUnchanged: false,
        items: commentItems(context, card),
        onSubmit: (values) => saveComments(context, card, values),
      );
    },
  );
}

/// A report card made of the published ones: choose the terms, weigh them,
/// compute, publish, print.
class AnnualReport extends StatelessWidget {
  const AnnualReport(this.bench, this.file, {super.key});
  final Bench bench;
  final StudentFile file;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return FormRead<List<Json>>(
      bench,
      load: () => _cards(file),
      builder: (context, cards) => FormPanel.on(
        bench,
        title: t('Annual report card', 'Bulletin annuel'),
        subtitle: Text(file.name),
        submit: t('Compute', 'Calculer'),
        done: t('Computed. Read it, then publish it.', 'Calculé. Relisez-le, puis publiez-le.'),
        onDone: () => bench.show('report-card'),
        items: _items(context, cards),
        onSubmit: (values) => _compute(context, cards, values),
      ),
    );
  }

  List<Json> get _periods =>
      file.work.periods..sort((a, b) => a.s('startDate').compareTo(b.s('startDate')));

  static bool _open(Json p) => p['isPublished'] == true || p['status'] == 'published';

  /// The published card of a term that can count towards [target].
  Json? _source(List<Json> cards, Json term, Json target, Iterable<Json> others) {
    if (term.id == target.id ||
        !_open(term) ||
        term.s('startDate').compareTo(target.s('startDate')) < 0 ||
        term.s('endDate').compareTo(target.s('endDate')) > 0 ||
        others.any(
          (o) =>
              o.id != term.id &&
              term.s('startDate').compareTo(o.s('endDate')) <= 0 &&
              o.s('startDate').compareTo(term.s('endDate')) <= 0,
        )) {
      return null;
    }
    final found = cards
        .where((c) => c['periodId'] == term.id && c['status'] == 'published')
        .toList();
    return found.length == 1 &&
            found.single['aggregation'] == null &&
            found.single['revisedDraft'] == null &&
            upToDate(found.single)
        ? found.single
        : null;
  }

  List<FormItem> _items(BuildContext context, List<Json> cards) {
    final t = context.t;
    final periods = _periods;
    final existing = cards.where(annualResult).firstOrNull;
    final weights = (existing?['revisedDraft'] ?? existing) as Json? ?? const {};
    final aggregation = weights.obj('aggregation');
    return [
      NoteItem(
        t(
          'It combines published report cards. Terms without one cannot be chosen.',
          'Il combine des bulletins publiés. Une période sans bulletin publié ne peut pas être choisie.',
        ),
      ),
      ChoiceItem(
        'target',
        t('Save it under', 'L’enregistrer dans'),
        initial: bench.subject ?? existing?['periodId'] ?? periods.lastOrNull?.id,
        options: {for (final p in periods) p.id: p.s('name')},
        help: t(
          'The term that covers the ones you combine.',
          'La période qui couvre celles que vous combinez.',
        ),
      ),
      for (final p in periods) ...[
        ToggleItem(
          'use:${p.id}',
          p.s('name'),
          initial: aggregation.strings('sourcePeriodIds').contains(p.id),
          when: (v) => _usable(cards, p, v),
        ),
        TextItem(
          'weight:${p.id}',
          t('Weight of ${p.s('name')}', 'Coefficient de ${p.s('name')}'),
          initial: '${aggregation.obj('periodWeightsByPeriodId')[p.id] ?? 1}',
          kind: TextInputType.number,
          check: (value) => (num.tryParse(value.replaceAll(',', '.')) ?? 0) > 0
              ? null
              : t('Enter a number above 0.', 'Saisissez un nombre supérieur à 0.'),
          when: (v) => _usable(cards, p, v) && v['use:${p.id}'] == true,
        ),
      ],
      ViewItem(
        (context, _) => Notice(
          t(
            'No published report card falls inside this term.',
            'Aucun bulletin publié ne se trouve dans cette période.',
          ),
          tone: Tone.warn,
        ),
        when: (v) => !periods.any((p) => _usable(cards, p, v)),
      ),
    ];
  }

  bool _usable(List<Json> cards, Json term, FormValues values) {
    final target = _periods.where((p) => p.id == values['target']).firstOrNull;
    return target != null && _source(cards, term, target, const []) != null;
  }

  Future<void> _compute(BuildContext context, List<Json> cards, FormValues values) async {
    final t = context.t;
    final session = context.session;
    final target = _periods.firstWhere((p) => p.id == values['target']);
    final chosen = [
      for (final p in _periods)
        if (values['use:${p.id}'] == true && _usable(cards, p, values)) p,
    ];
    if (chosen.isEmpty) {
      throw Refusal(t('Choose at least one term.', 'Choisissez au moins une période.'));
    }
    if (chosen.any((p) => _source(cards, p, target, chosen) == null)) {
      throw Refusal(
        t(
          'Two of these terms overlap. Keep one of them.',
          'Deux de ces périodes se chevauchent. Gardez-en une.',
        ),
      );
    }
    final held = cards.where((c) => c['periodId'] == target.id).toList();
    if (held.length > 1 || held.any((c) => !annualResult(c))) {
      throw Refusal(
        t(
          'This term already has its own report card. Save the annual one under another term.',
          'Cette période a déjà son propre bulletin. Enregistrez le bulletin annuel dans une autre.',
        ),
      );
    }
    final weights = {
      for (final p in chosen) p.id: num.parse(values.s('weight:${p.id}').replaceAll(',', '.')),
    };
    await session.run(
      'generate-report-card-result',
      {
        'id': held.firstOrNull?.id ?? session.idFor('annual-${file.id}-${target.id}'),
        'studentId': file.id,
        'periodId': target.id,
        'generatedAt': session.momentOf(
          'annual-${file.id}-${target.id}-${held.firstOrNull?['version']}-$weights',
        ),
        'aggregation': {
          'source': 'report_cards',
          'sourcePeriodIds': [for (final p in chosen) p.id],
          'periodWeightsByPeriodId': weights,
        },
      },
      touches: const ['reports'],
    );
  }
}

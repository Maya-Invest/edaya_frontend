import 'dart:convert';

import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/class_context.dart' show catalogLabel;
import '../../core/csv.dart';
import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import 'campaigns.dart';

/// "Mathematics · 6ème 1", and the teacher under it.
(String, String) _lesson(Json row, String lang) {
  String of(String key) => row.opt('${key}Snapshot') ?? row.s(key);
  return ('${catalogLabel(of('subjectName'), lang)} · ${of('className')}', of('teacherName'));
}

/// Counts who would be asked, before anything is sent.
class AudiencePreview extends StatelessWidget {
  AudiencePreview(this.about) : super(key: ValueKey(jsonEncode(about)));
  final Json about;

  @override
  Widget build(BuildContext context) => Reads<Json>(
    load: () async {
      final work = context.work;
      // Ticking several classes in a row counts once.
      await Future<void>.delayed(const Duration(milliseconds: 250));
      return work.client.runQuery('preview-family-feedback-audience', about);
    },
    failed: (context, error, retry) => Notice(
      describeRead(error, context.t),
      tone: Tone.warn,
      action: TextButton(onPressed: retry, child: Text(context.t('Try again', 'Réessayer'))),
    ),
    waiting: Text(
      context.t('Counting the families…', 'Calcul des familles concernées…'),
      style: context.type.bodySmall,
    ),
    builder: (context, found) {
      final t = context.t;
      final lang = context.lang;
      final alone = found.list('warnings');
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Facts([
            (
              t('Students concerned', 'Élèves concernés'),
              lang.number(found.i('eligibleStudentCount')),
            ),
            (t('Teachers’ lessons', 'Cours évalués'), lang.number(found.i('targetCount'))),
            (
              t('Answers expected', 'Réponses attendues'),
              lang.number(found.i('eligibleSlotCount')),
            ),
          ]),
          for (final code in found.strings('blockers'))
            Padding(
              padding: const EdgeInsets.only(top: Gap.sm),
              child: Notice(describeError(ApiError(409, {'code': code}), t), tone: Tone.warn),
            ),
          if (alone.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: Gap.sm),
              child: Notice(
                t(
                      'Not asked, because nobody teaches them yet: ',
                      'Non évalués, faute d’enseignant : ',
                    ) +
                    [
                      for (final row in alone.take(6))
                        '${catalogLabel(row.s('subjectName'), lang.code)} (${row.s('className')})',
                      if (alone.length > 6)
                        t('${alone.length - 6} more', '${alone.length - 6} autres'),
                    ].join(', '),
              ),
            ),
        ],
      );
    },
  );
}

/// Who is asked: a forecast while it is prepared, then the fixed list.
class CampaignAudience extends StatelessWidget {
  const CampaignAudience(this.file, {super.key});
  final CampaignFile file;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    if (file.targets.isEmpty) {
      return SectionCard(
        t('Who will be asked', 'Familles qui seront interrogées'),
        children: [
          if (file.editable) AudiencePreview({'campaignId': file.row.id}),
          const SizedBox(height: Gap.md),
          Text(
            file.editable
                ? t(
                    'These numbers follow the classes until the campaign opens. They are fixed then.',
                    'Ces chiffres suivent les classes jusqu’à l’ouverture. Ils sont alors figés.',
                  )
                : t(
                    'This campaign never opened, so nobody was asked.',
                    'Cette campagne n’a jamais été ouverte : personne n’a été interrogé.',
                  ),
            style: context.type.bodySmall,
          ),
        ],
      );
    }
    return SectionCard(
      t('Who is asked', 'Familles interrogées'),
      children: [
        Ruled(gap: 0, [for (final row in file.targets) _LessonRow(row, trailing: AnswerRate(row))]),
      ],
    );
  }
}

class _LessonRow extends StatelessWidget {
  const _LessonRow(this.row, {this.trailing, this.onTap, this.icon, this.note});
  final Json row;
  final Widget? trailing;
  final VoidCallback? onTap;
  final IconData? icon;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final (title, teacher) = _lesson(row, context.lang.code);
    return Semantics(
      button: onTap != null,
      child: RowTap(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: context.ed.muted),
                const SizedBox(width: Gap.sm),
              ],
              Expanded(child: TwoLine(title, [teacher, ?note].join(' · '))),
              if (trailing != null) SizedBox(width: 132, child: trailing),
              if (onTap != null) Icon(Icons.chevron_right, size: 18, color: context.ed.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// The comments of each lesson, for moderators.
class CampaignComments extends StatelessWidget {
  const CampaignComments(this.bench, this.file, {super.key});
  final Bench bench;
  final CampaignFile file;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    if (file.purged) {
      return Notice(
        t(
          'The comments of this campaign have been deleted, as planned.',
          'Les commentaires de cette campagne ont été supprimés, comme prévu.',
        ),
      );
    }
    if (file.targets.isEmpty) {
      return SectionCard(
        null,
        children: [
          Text(
            t(
              'Comments arrive here once families answer.',
              'Les commentaires arrivent ici quand les familles répondent.',
            ),
          ),
        ],
      );
    }
    return SectionCard(
      t('Comments by lesson', 'Commentaires par cours'),
      children: [
        Text(
          file.summarises
              ? t(
                  'Read the comments, then write what teachers will see: the common themes, without identifying a family.',
                  'Lisez les commentaires, puis rédigez ce que verront les enseignants : les thèmes communs, sans identifier de famille.',
                )
              : t(
                  'Summaries are written once the answers are closed and before publication.',
                  'Les synthèses se rédigent après la clôture des réponses et avant la publication.',
                ),
          style: context.type.bodySmall,
        ),
        const SizedBox(height: Gap.sm),
        Ruled(gap: 0, [
          for (final row in file.targets)
            if (row.on('canModerate'))
              _LessonRow(
                row,
                icon: row.opt('themeDraft') == null
                    ? Icons.chat_bubble_outline
                    : Icons.check_circle_outline,
                note: [
                  switch (row.i('commentCount')) {
                    0 => t('no comment', 'aucun commentaire'),
                    1 => t('1 comment', '1 commentaire'),
                    final n => t('$n comments', '$n commentaires'),
                  },
                  if (row.opt('themeDraft') != null) t('summary written', 'synthèse rédigée'),
                ].join(' · '),
                onTap: () => bench.act('theme', on: row.id),
              )
            else
              _LessonRow(
                row,
                icon: Icons.lock_outline,
                note: t('you cannot read these comments', 'commentaires non accessibles'),
              ),
        ]),
      ],
    );
  }
}

/// The comments of one lesson above the summary they lead to.
class CommentsPanel extends StatelessWidget {
  const CommentsPanel(this.bench, this.file, this.target, {super.key});
  final Bench bench;
  final CampaignFile file;
  final Json target;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final session = context.session;
    final work = context.work;
    final (title, teacher) = _lesson(target, context.lang.code);
    final comments = Reads<List<Json>>(
      key: ValueKey(target.id),
      load: () async => (await work.client.runQuery('list-family-feedback-comments', {
        'campaignId': file.row.id,
        'targetId': target.id,
      })).list('comments'),
      builder: (context, found) => found.isEmpty
          ? Text(t('No comment on this lesson.', 'Aucun commentaire sur ce cours.'))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final row in found)
                  Container(
                    margin: const EdgeInsets.only(bottom: Gap.sm),
                    padding: const EdgeInsets.all(Gap.md),
                    decoration: BoxDecoration(
                      color: context.ed.fill,
                      borderRadius: BorderRadius.circular(Corner.control),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SelectableText(row.s('comment')),
                        if (row.opt('createdAt') case final at?)
                          Text(
                            context.lang.date(schoolTime(work, at)),
                            style: context.type.bodySmall,
                          ),
                      ],
                    ),
                  ),
              ],
            ),
    );
    if (!file.summarises) {
      return Inspector(
        cards: true,
        title: title,
        subtitle: Text(teacher),
        onClose: bench.endAction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionCard(t('Comments', 'Commentaires'), children: [comments]),
            if (target.opt('themeDraft') case final summary?)
              SectionCard(t('Summary', 'Synthèse'), children: [SelectableText(summary)]),
          ],
        ),
      );
    }
    return FormPanel.on(
      bench,
      key: ValueKey(target.id),
      title: title,
      subtitle: Text(teacher),
      submit: t('Save the summary', 'Enregistrer la synthèse'),
      done: t('Summary saved', 'Synthèse enregistrée'),
      draft: 'themes-${target.id}',
      allowUnchanged: false,
      items: [
        HeadItem(t('Comments, for you only', 'Commentaires, pour vous seul')),
        ViewItem((_, _) => comments),
        TextItem(
          'themes',
          t('Summary for the teacher', 'Synthèse pour l’enseignant'),
          initial: target.s('themeDraft'),
          lines: 7,
          max: 8000,
          help: t(
            'Write the common themes. Never quote a family or a detail that identifies one.',
            'Rédigez les thèmes communs. Ne citez jamais une famille ni un détail qui permettrait de la reconnaître.',
          ),
        ),
      ],
      onSubmit: (values) => session.run(
        'save-family-feedback-theme-draft',
        {'campaignId': file.row.id, 'targetId': target.id, 'themeDraft': values.s('themes').trim()},
        touches: const ['feedback'],
      ),
    );
  }
}

/// Grouped answers for each lesson, once the campaign is closed.
class CampaignResults extends StatelessWidget {
  const CampaignResults(this.bench, this.file, {super.key});
  final Bench bench;
  final CampaignFile file;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    if (!file.over) {
      return SectionCard(
        null,
        children: [
          Text(
            t(
              'Results appear once the answers are closed.',
              'Les résultats apparaissent après la clôture des réponses.',
            ),
          ),
        ],
      );
    }
    return Reads<Json>(
      key: ValueKey((file.row.id, file.status)),
      topics: const ['feedback'],
      load: () => context.work.client.runQuery('get-family-feedback-aggregate-review', {
        'campaignId': file.row.id,
      }),
      builder: (context, data) {
        final targets = data.list('targets');
        final chosen = bench.subject ?? (targets.length == 1 ? targets.first.s('targetId') : null);
        final hidden = targets.any(
          (row) =>
              !row.has('overallSuppressed') || row.list('questions').any((q) => q.on('suppressed')),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hidden)
              Padding(
                padding: const EdgeInsets.only(bottom: Gap.md),
                child: Notice(
                  t(
                    'Some results are hidden because too few families answered to keep them anonymous.',
                    'Certains résultats sont masqués : trop peu de familles ont répondu pour garantir l’anonymat.',
                  ),
                ),
              ),

            SectionCard(
              t('Results by lesson', 'Résultats par cours'),
              trailing: TextButton.icon(
                onPressed: () => _export(context, targets),
                icon: const Icon(Icons.download_outlined, size: 18),
                label: Text(t('Export as CSV', 'Exporter en CSV')),
              ),
              children: [
                Ruled(gap: 0, [
                  for (final row in targets)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _LessonRow(
                          row,
                          trailing: AnswerRate(row),
                          note: row.has('overallSuppressed') ? null : t('hidden', 'masqué'),
                          onTap: () => context.nav.set({
                            'on': chosen == row['targetId'] ? null : row.s('targetId'),
                          }),
                        ),
                        if (chosen == row['targetId'])
                          _Answers(row, comments: data.on('allowComment')),
                      ],
                    ),
                ]),
              ],
            ),
          ],
        );
      },
    );
  }

  void _export(BuildContext context, List<Json> targets) {
    final t = context.t;
    final lang = context.lang.code;
    downloadCsv('family-feedback-results.csv', [
      [
        t('Class', 'Classe'),
        t('Subject', 'Matière'),
        t('Teacher', 'Enseignant'),
        t('Answers', 'Réponses'),
        t('Expected', 'Attendues'),
        t('Question', 'Question'),
        for (var i = 1; i <= 5; i++) t('Score $i', 'Note $i'),
        t('Cannot say', 'Sans avis'),
      ],
      for (final row in targets)
        for (final q in row.list('questions'))
          [
            row['className'],
            catalogLabel(row.s('subjectName'), lang),
            row['teacherName'],
            row['completedSlotCount'],
            row['eligibleSlotCount'],
            q['questionLabel'],
            // A hidden result stays empty in the file too.
            if (row.has('overallSuppressed') && q['suppressed'] == false) ...[
              for (var i = 1; i <= 5; i++) q.obj('distribution').i('$i'),
              q['nCannotAssess'],
            ],
          ],
    ]);
  }
}

extension on Json {
  /// Shown only when the server says outright that it may be.
  bool has(String suppressed) => this[suppressed] == false;
}

class _Answers extends StatelessWidget {
  const _Answers(this.row, {required this.comments});
  final Json row;
  final bool comments;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    if (!row.has('overallSuppressed')) {
      return Padding(
        padding: const EdgeInsets.only(bottom: Gap.md),
        child: Text(
          t(
            'Too few answers to show without revealing who wrote them.',
            'Trop peu de réponses pour les montrer sans révéler leurs auteurs.',
          ),
          style: context.type.bodySmall,
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final q in row.list('questions')) _Scores(q),
          if (comments && row.opt('themes') != null)
            Padding(
              padding: const EdgeInsets.only(top: Gap.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GroupName(t('Summary of the comments', 'Synthèse des commentaires')),
                  const SizedBox(height: 4),
                  SelectableText(row.s('themes')),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// How the scores from 1 to 5 are spread for one question.
class _Scores extends StatelessWidget {
  const _Scores(this.question);
  final Json question;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final shown = question['suppressed'] == false;
    final spread = question.obj('distribution');
    final scored = question.i('nScored');
    final skipped = question.i('nCannotAssess');
    var sum = 0;
    for (var i = 1; i <= 5; i++) {
      sum += i * spread.i('$i');
    }
    return Padding(
      padding: const EdgeInsets.only(top: Gap.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(question.s('questionLabel'), style: context.type.titleSmall)),
              if (shown && scored > 0) ...[
                const SizedBox(width: Gap.md),
                Text(
                  t(
                    'average ${lang.number((sum / scored * 10).round() / 10)} / 5',
                    'moyenne ${lang.number((sum / scored * 10).round() / 10)} / 5',
                  ),
                  style: context.type.titleSmall!.copyWith(fontFeatures: tabular),
                ),
              ],
            ],
          ),
          if (!shown)
            Text(
              t('Hidden: too few answers.', 'Masqué : trop peu de réponses.'),
              style: context.type.bodySmall,
            )
          else ...[
            const SizedBox(height: 4),
            for (var i = 5; i >= 1; i--)
              MergeSemantics(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      SizedBox(width: 22, child: Text('$i', style: context.type.bodySmall)),
                      Expanded(
                        child: ExcludeSemantics(
                          child: LinearProgressIndicator(
                            minHeight: 8,
                            borderRadius: BorderRadius.circular(4),
                            value: scored == 0 ? 0 : spread.i('$i') / scored,
                            backgroundColor: context.ed.fill,
                            color: context.ed.primary,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 40,
                        child: Text(
                          lang.number(spread.i('$i')),
                          textAlign: TextAlign.end,
                          style: context.type.bodySmall!.copyWith(fontFeatures: tabular),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (skipped > 0)
              Text(
                skipped == 1
                    ? t('1 family could not say', '1 famille sans avis')
                    : t('$skipped families could not say', '$skipped familles sans avis'),
                style: context.type.bodySmall,
              ),
          ],
        ],
      ),
    );
  }
}

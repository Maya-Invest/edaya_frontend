import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/clock.dart';
import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import '../shared/stages.dart';
import 'campaign_answers.dart';
import 'campaigns.dart';

const campaignStates = [
  'draft',
  'scheduled',
  'open',
  'closed',
  'published',
  'cancelled',
  'archived',
];

String campaignState(String? key, Translate t) => switch (key) {
  'draft' => t('Draft', 'Brouillon'),
  'scheduled' => t('Scheduled', 'Planifiée'),
  'open' => t('Open', 'Ouverte'),
  'closed' => t('Closed', 'Clôturée'),
  'published' => t('Published', 'Publiée'),
  'cancelled' => t('Cancelled', 'Annulée'),
  _ => t('Archived', 'Archivée'),
};

class CampaignStatus extends StatelessWidget {
  const CampaignStatus(this.status, {super.key});
  final String? status;

  @override
  Widget build(BuildContext context) => StatusPill(
    campaignState(status, context.t),
    tone: switch (status) {
      'open' => Tone.ok,
      'scheduled' => Tone.info,
      'closed' => Tone.warn,
      'published' => Tone.primary,
      _ => Tone.neutral,
    },
  );
}

/// The changes of stage a campaign can go through.
enum CampaignStep {
  open({'draft', 'scheduled'}, 'open-family-feedback-campaign'),
  schedule({'draft'}, 'schedule-family-feedback-campaign'),
  close({'open'}, 'close-family-feedback-campaign'),
  publish({'closed'}, 'publish-family-feedback-campaign'),
  archive({'published', 'cancelled'}, 'archive-family-feedback-campaign'),
  cancel({'draft', 'scheduled', 'open'}, 'cancel-family-feedback-campaign');

  const CampaignStep(this.from, this.command);
  final Set<String> from;
  final String command;

  bool offered(Workspace work, Json row) =>
      from.contains(row['status']) &&
      work.can(this == publish ? 'FAMILY_FEEDBACK_PUBLISH' : 'FAMILY_FEEDBACK_CAMPAIGN_MANAGE');

  /// Whether this is the natural next step at that stage.
  bool get leads => this == open || this == close || this == publish;

  String label(Translate t) => switch (this) {
    open => t('Open now', 'Ouvrir maintenant'),
    schedule => t('Schedule', 'Planifier'),
    close => t('Stop the answers', 'Clôturer'),
    publish => t('Publish the results', 'Publier les résultats'),
    archive => t('Archive', 'Archiver'),
    cancel => t('Cancel the campaign', 'Annuler la campagne'),
  };
}

/// Why a step cannot be taken yet.
String? campaignBlocker(Json row, CampaignStep step) {
  if (step == CampaignStep.publish && row.opt('answersPurgedAt') != null) return 'purged';
  if (step != CampaignStep.open && step != CampaignStep.schedule) return null;
  if (row.i('classCount') == 0 && row.strings('classGroupIds').isEmpty) return 'classes';
  final start = row.at('opensAt'), end = row.at('closesAt');
  if (step == CampaignStep.schedule && (start == null || end == null)) return 'dates';
  if (start != null && end != null && !end.isAfter(start)) return 'order';
  if (end != null && !end.isAfter(now())) return 'elapsed';
  return null;
}

String blockerText(String key, Translate t) => switch (key) {
  'classes' => t(
    'Choose at least one class before opening it.',
    'Choisissez au moins une classe avant de l’ouvrir.',
  ),
  'dates' => t(
    'To open by itself, it needs an opening and a closing date. You can also open it now by hand.',
    'Pour s’ouvrir d’elle-même, elle a besoin d’une date d’ouverture et de clôture. Vous pouvez aussi l’ouvrir vous-même.',
  ),
  'order' => t(
    'The closing date comes before the opening date.',
    'La date de clôture précède la date d’ouverture.',
  ),
  'elapsed' => t(
    'The closing date has already passed. Change it first.',
    'La date de clôture est déjà passée. Modifiez-la d’abord.',
  ),
  _ => t(
    'The individual answers have been deleted, so results can no longer be published.',
    'Les réponses individuelles ont été supprimées : les résultats ne peuvent plus être publiés.',
  ),
};

/// Where the campaign stands on its way to the results.
class StepTrail extends StatelessWidget {
  const StepTrail(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final at = switch (status) {
      'draft' || 'scheduled' => 0,
      'open' => 1,
      'closed' => 2,
      'cancelled' => -1,
      _ => 3,
    };
    if (at < 0) return const SizedBox.shrink();
    final names = [
      t('Prepare', 'Préparer'),
      t('Families answer', 'Réponses'),
      t('Read and summarise', 'Lire et résumer'),
      t('Teachers see results', 'Résultats partagés'),
    ];
    return Stages(names, at);
  }
}

/// Confirms a change of stage and says what it does.
class StepForm extends StatelessWidget {
  const StepForm(this.bench, this.file, this.step, {super.key});
  final Bench bench;
  final CampaignFile file;
  final CampaignStep step;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final session = context.session;
    final row = file.row;
    String moment(String key) => lang.dateTime(schoolTime(work, row.opt(key)));
    final missing = file.targets
        .where((x) => x.i('commentCount') > 0 && x.opt('themeDraft') == null)
        .length;
    final (title, text) = switch (step) {
      CampaignStep.open => (
        t('Open this campaign now?', 'Ouvrir cette campagne maintenant ?'),
        [
          t(
            'Families are told and can answer straight away. The list of students and teachers is fixed at this moment.',
            'Les familles sont prévenues et peuvent répondre immédiatement. La liste des élèves et des enseignants est figée à cet instant.',
          ),
          if (row.opt('closesAt') != null)
            t('It closes on ${moment('closesAt')}.', 'Elle se termine le ${moment('closesAt')}.')
          else
            t(
              'It has no closing date: close it yourself when enough families have answered.',
              'Elle n’a pas de date de clôture : clôturez-la vous-même quand assez de familles ont répondu.',
            ),
        ].join(' '),
      ),
      CampaignStep.schedule => (
        t('Schedule this campaign?', 'Planifier cette campagne ?'),
        t(
          'It opens by itself on ${moment('opensAt')} and closes on ${moment('closesAt')}.',
          'Elle s’ouvre d’elle-même le ${moment('opensAt')} et se termine le ${moment('closesAt')}.',
        ),
      ),
      CampaignStep.close => (
        t('Stop the answers?', 'Clôturer les réponses ?'),
        t(
          'Families can no longer answer and the campaign cannot be opened again. You can then read the results.',
          'Les familles ne pourront plus répondre et la campagne ne pourra pas être rouverte. Vous pourrez ensuite lire les résultats.',
        ),
      ),
      CampaignStep.publish => (
        t('Share the results with teachers?', 'Partager les résultats avec les enseignants ?'),
        [
          t(
            'Each teacher sees the grouped answers about their own lessons. This cannot be taken back.',
            'Chaque enseignant voit les réponses groupées sur ses propres cours. Ce partage est définitif.',
          ),
          if (missing > 0)
            missing == 1
                ? t(
                    '1 lesson has comments but no summary yet. Teachers never see the comments themselves.',
                    '1 cours a des commentaires mais pas encore de synthèse. Les enseignants ne voient jamais les commentaires.',
                  )
                : t(
                    '$missing lessons have comments but no summary yet. Teachers never see the comments themselves.',
                    '$missing cours ont des commentaires mais pas encore de synthèse. Les enseignants ne voient jamais les commentaires.',
                  ),
        ].join(' '),
      ),
      CampaignStep.archive => (
        t('Archive this campaign?', 'Archiver cette campagne ?'),
        t('It stays in the list with its results.', 'Elle reste dans la liste avec ses résultats.'),
      ),
      CampaignStep.cancel => (
        t('Cancel this campaign?', 'Annuler cette campagne ?'),
        t(
          'It stops for good. Answers already given are not shared.',
          'Elle s’arrête définitivement. Les réponses déjà données ne sont pas partagées.',
        ),
      ),
    };
    final danger = step == CampaignStep.cancel;
    return FormPanel.on(
      bench,
      title: title,
      subtitle: Text(row.s('title')),
      submit: step.label(t),
      danger: danger,
      done: t('Campaign updated', 'Campagne mise à jour'),
      items: [
        NoteItem(text, tone: danger || step == CampaignStep.publish ? Tone.warn : Tone.info),
        if (step == CampaignStep.open || step == CampaignStep.schedule)
          ViewItem((_, _) => AudiencePreview({'campaignId': row.id})),
      ],
      onSubmit: (_) => session.run(step.command, {'id': row.id}, touches: const ['feedback']),
    );
  }
}

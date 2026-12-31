import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_period.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import 'campaign_answers.dart';

/// What the server offers to choose from.
typedef CampaignChoices = ({List<Json> templates, List<Json> classes, Map<String, String> levels});

/// Prepares a campaign: the questions, the classes and when it runs.
class CampaignForm extends StatefulWidget {
  const CampaignForm._(this.bench, this.row, this.choices);
  final Bench bench;
  final Json? row;
  final CampaignChoices choices;

  static Widget open(Bench bench, Json? row) => Builder(
    builder: (context) => FormRead<CampaignChoices>(
      bench,
      load: () async {
        final work = context.work;
        final book = context.book;
        final found = await work.client.getStaffFeedbackOptions({'academicYearId': work.yearId});
        final levels = work.can('CLASS_READ') || work.can('SCHOOL_STRUCTURE_READ')
            ? namesOf(await book.levels())
            : const <String, String>{};
        return (
          templates: found.list('templates'),
          classes: found.list('classGroups'),
          levels: levels,
        );
      },
      builder: (context, choices) => CampaignForm._(bench, row, choices),
    ),
  );

  @override
  State<CampaignForm> createState() => _CampaignFormState();
}

class _CampaignFormState extends State<CampaignForm> {
  String? _saved;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final session = context.session;
    final work = context.work;
    final CampaignForm(:bench, :row, :choices) = widget;
    final templates = [
      ...choices.templates,
      // A questionnaire archived since stays visible on its campaign.
      if (row != null && !choices.templates.any((x) => x.id == row['templateId']))
        {...row.obj('template'), 'id': row['templateId'], 'title': row['templateTitle']},
    ];
    if (templates.isEmpty) {
      return Inspector(
        title: t('New campaign', 'Nouvelle campagne'),
        onClose: bench.endAction,
        child: EmptyState(
          icon: Icons.quiz_outlined,
          title: t('Write the questions first', 'Rédigez d’abord les questions'),
          detail: t(
            'A campaign uses a questionnaire. You only write it once.',
            'Une campagne utilise un questionnaire. Vous ne l’écrivez qu’une fois.',
          ),
          action: FilledButton(
            onPressed: () =>
                context.nav.open('/configuration/family-feedback-templates', {'do': 'new'}),
            child: Text(t('Write a questionnaire', 'Rédiger un questionnaire')),
          ),
        ),
      );
    }
    final names = {
      for (final c in choices.classes)
        c.id: [
          c.s('name'),
          t('${c.i('activeStudentCount')} students', '${c.i('activeStudentCount')} élèves'),
          t('${c.i('subjectTeacherCount')} lessons', '${c.i('subjectTeacherCount')} cours'),
        ].join(' · '),
    };
    final levelOf = {
      for (final c in choices.classes) c.id: choices.levels[c['gradeLevelId']] ?? '',
    };
    final terms = schoolPeriods(work);
    final today = schoolToday(work);
    final current = terms
        .where(
          (p) => p.day('startDate').compareTo(today) <= 0 && p.day('endDate').compareTo(today) >= 0,
        )
        .firstOrNull;
    final (openDay, openTime) = _wall(work, row?.opt('opensAt'), '08:00');
    final (closeDay, closeTime) = _wall(work, row?.opt('closesAt'), '18:00');
    Set<String> chosen(FormValues values) => {
      ...(values['classes'] as Iterable? ?? const []).cast<String>(),
    };
    return FormPanel.on(
      bench,
      title: row == null
          ? t('New campaign', 'Nouvelle campagne')
          : t('Edit the campaign', 'Modifier la campagne'),
      submit: t('Save', 'Enregistrer'),
      done: row == null
          ? t(
              'Campaign saved. Open it when you are ready.',
              'Campagne enregistrée. Ouvrez-la quand vous êtes prêt.',
            )
          : t('Campaign updated', 'Campagne mise à jour'),
      draft: 'campaign-${row?.id ?? 'new'}',
      allowUnchanged: false,
      items: [
        TextItem(
          'title',
          t('Title', 'Titre'),
          initial: row?.s('title') ?? '',
          max: 160,
          help: t('Families see it.', 'Les familles le voient.'),
        ),
        PickItem.of(
          'template',
          t('Questionnaire', 'Questionnaire'),
          initial:
              row?.s('templateId') ??
              (templates.where((x) => x.on('isDefault')).firstOrNull ?? templates.first).id,
          options: [
            for (final x in templates)
              Pick(
                x.id,
                x.s('title'),
                [
                  if (x.i('questionCount') > 0)
                    t('${x.i('questionCount')} questions', '${x.i('questionCount')} questions'),
                  if (x.on('allowComment')) t('with comments', 'avec commentaires'),
                ].join(' · '),
              ),
          ],
        ),
        ChoiceItem(
          'term',
          t('It covers', 'Elle porte sur'),
          initial: row == null ? current?.id ?? '' : row.s('academicPeriodId'),
          options: {
            for (final p in terms) p.id: p.s('name'),
            '': t('The whole year', 'Toute l’année'),
          },
        ),
        CustomItem(
          'classes',
          t('Classes', 'Classes'),
          initial: {...?row?.strings('classGroupIds')},
          check: (value) => (value as Iterable? ?? const []).isEmpty
              ? t('Choose at least one class.', 'Choisissez au moins une classe.')
              : null,
          builder: (context, value, onChanged, _) => Checklist(
            options: names,
            value: {...(value as Iterable? ?? const []).cast<String>()},
            onChanged: onChanged,
            groupOf: choices.levels.isEmpty ? null : (id) => levelOf[id] ?? '',
          ),
        ),
        ViewItem(
          (context, values) => AudiencePreview({
            if (row == null) 'academicYearId': work.yearId else 'campaignId': row.id,
            'templateId': values['template'],
            'classGroupIds': chosen(values).toList()..sort(),
            'academicPeriodId': ?values.opt('term'),
          }),
          when: (values) => chosen(values).isNotEmpty && values.opt('template') != null,
        ),
        HeadItem(t('When, if you already know', 'Quand, si vous le savez déjà')),
        PairItem(
          DateItem('openDay', t('Opens on', 'Ouvre le'), initial: openDay, required: false),
          TimeItem('openTime', t('at', 'à'), initial: openTime, required: false),
        ),
        PairItem(
          DateItem('closeDay', t('Closes on', 'Se termine le'), initial: closeDay, required: false),
          TimeItem('closeTime', t('at', 'à'), initial: closeTime, required: false),
        ),
        NoteItem(
          t(
            'Dates let it open and close by itself once you schedule it. Without them you do both by hand.',
            'Avec des dates, elle s’ouvre et se termine d’elle-même une fois planifiée. Sans dates, vous le faites à la main.',
          ),
        ),
      ],
      onSubmit: (values) async {
        final opens = _instant(work, values, 'open');
        final closes = _instant(work, values, 'close');
        if (opens != null && closes != null && !closes.isAfter(opens)) {
          throw Refusal(t('It must close after it opens.', 'La clôture doit suivre l’ouverture.'));
        }
        if (row?['status'] == 'scheduled' && (opens == null || closes == null)) {
          throw Refusal(
            t(
              'A scheduled campaign needs both dates.',
              'Une campagne planifiée a besoin des deux dates.',
            ),
          );
        }
        final id = row?.id ?? values.s(PanelForm.identity);
        final term = values.opt('term');
        await session.run(
          row == null ? 'create-family-feedback-campaign' : 'update-family-feedback-campaign',
          {
            'id': id,
            'title': values.s('title').trim(),
            'templateId': values['template'],
            'classGroupIds': chosen(values).toList(),
            if (row == null) 'academicYearId': work.yearId,
            if (row != null || term != null) 'academicPeriodId': term,
            if (row != null || opens != null) 'opensAt': opens?.toIso8601String(),
            if (row != null || closes != null) 'closesAt': closes?.toIso8601String(),
          },
          touches: const ['feedback'],
        );
        _saved = id;
      },
      onDone: () => bench.openId(_saved!),
    );
  }

  /// A saved instant as a day and a time at the school.
  static (String, String) _wall(Workspace work, String? iso, String usual) {
    final wall = schoolTime(work, iso);
    return wall == null ? ('', usual) : (wall.substring(0, 10), wall.substring(11));
  }

  static DateTime? _instant(Workspace work, FormValues values, String key) {
    final day = values.opt('${key}Day');
    return day == null
        ? null
        : schoolInstant(work, day, values.opt('${key}Time') ?? (key == 'open' ? '08:00' : '18:00'));
  }
}

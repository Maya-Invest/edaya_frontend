import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import '../timetable/timetable.dart';
import 'logbook.dart';

/// What was taught in one lesson.
class LessonLog extends StatelessWidget {
  const LessonLog(this.bench, this.table, this.event, {super.key});
  final Bench bench;
  final Timetable table;
  final Happening event;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final manages = !event.cancelled && table.allows('CLASS_LOGBOOK_MANAGE', event.offering);
    final validates = !event.cancelled && table.allows('CLASS_LOGBOOK_VALIDATE', event.offering);
    return Reads<LessonEntry?>(
      key: ValueKey(event.id),
      topics: const ['logbook'],
      load: () async => event.offering == null
          ? null
          : (await ClassLogbook.read(
              context.work,
              event.classId,
              event.offering!,
              table.subjectIds[event.offering],
            )).entries.where((e) => e.id == event.id).firstOrNull,
      builder: (context, entry) {
        if (entry == null) {
          return Notice(
            t('No logbook for this lesson.', 'Pas de cahier de textes pour cette séance.'),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LogText(entry),
            const SizedBox(height: Gap.lg),
            Wrap(
              spacing: Gap.sm,
              children: [
                if (manages)
                  FilledButton.tonal(
                    onPressed: () => bench.act('log'),
                    child: Text(
                      entry.filled ? t('Edit', 'Modifier') : t('Write it up', 'Remplir le cahier'),
                    ),
                  ),
                if (validates)
                  AsyncButton(
                    label: t('Validate', 'Valider'),
                    icon: Icons.verified_outlined,
                    onPressed: () async {
                      final sure = await confirm(
                        context,
                        title: t('Validate this entry?', 'Valider cette séance ?'),
                        detail: t(
                          'It is then locked. Later changes go through a correction.',
                          'Elle sera verrouillée. Les changements suivants passeront par une correction.',
                        ),
                        action: t('Validate', 'Valider'),
                      );
                      if (!sure || !context.mounted) return;
                      await runNow(
                        context,
                        () => context.session.runAll(
                          'validate-teacher-logbook',
                          {
                            'lessonSessionIds': [event.id],
                          },
                          touches: const ['logbook', 'corrections'],
                        ),
                        done: t('Entry validated.', 'Séance validée.'),
                      );
                    },
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class LogText extends StatelessWidget {
  const LogText(this.entry, {super.key});
  final LessonEntry entry;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final note = entry.note;
    if (!entry.filled) {
      return Text(
        t('Nothing written yet.', 'Rien d’écrit pour le moment.'),
        style: context.type.bodySmall,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (note.content.trim().isNotEmpty) SelectableText(note.content),
        if (note.objectives.isNotEmpty) ...[
          const SizedBox(height: Gap.sm),
          Text(t('Objectives', 'Objectifs'), style: context.type.labelMedium),
          for (final line in note.objectives) Text('· $line'),
        ],
        if (note.homework case final homework?) ...[
          const SizedBox(height: Gap.sm),
          Text(t('Homework', 'Travail à faire'), style: context.type.labelMedium),
          Text(homework),
        ],
        if (entry.progress.isNotEmpty) const SizedBox(height: Gap.sm),
        for (final chapter in entry.progress)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  chapter.on('completed') ? Icons.check_circle_outline : Icons.timelapse,
                  size: 17,
                  color: chapter.on('completed') ? context.ed.ok : context.ed.muted,
                  semanticLabel: chapter.on('completed')
                      ? t('Finished', 'Terminé')
                      : t('In progress', 'En cours'),
                ),
                const SizedBox(width: Gap.sm),
                Expanded(child: Text([chapter.s('title'), ?chapter.opt('notes')].join(' — '))),
              ],
            ),
          ),
      ],
    );
  }
}

typedef _LogState = ({ClassLogbook book, Json state, Json? pending});

/// Writes the entry, or asks for a correction once it is locked.
class LessonLogForm extends StatelessWidget {
  const LessonLogForm(this.bench, this.table, this.event, {super.key});
  final Bench bench;
  final Timetable table;
  final Happening event;

  Json get _blank => {
    'workflow': 'logbook',
    'formatVersion': 2,
    'targetId': event.id,
    'sessionNote': null,
    'progress': const <Json>[],
  };

  @override
  Widget build(BuildContext context) => FormRead<_LogState>(
    bench,
    load: () async {
      final t = context.lang.t;
      final work = context.work;
      final account = work.account.id;
      final (book, state) = await (
        ClassLogbook.read(work, event.classId, event.offering!, table.subjectIds[event.offering]),
        work.client.runQuery('get-teacher-workflow-state', {'proposal': _blank}),
      ).wait;
      final pending = state.list('corrections').where((r) => r['status'] == 'pending').firstOrNull;
      if (pending != null && pending['authorSubjectId'] != account) {
        throw Refusal(
          t(
            'A correction of this entry is waiting for a decision.',
            'Une correction de cette séance attend une décision.',
          ),
        );
      }
      return (book: book, state: state, pending: pending);
    },
    builder: (context, data) {
      final t = context.t;
      final (:book, :state, :pending) = data;
      final source = (pending ?? const {}).obj('proposal').isNotEmpty
          ? pending!.obj('proposal')
          : state.obj('official');
      final note = LessonNote(source.opt('sessionNote'));
      final locked = state.on('locked');
      final progress = {for (final row in source.list('progress')) row.s('matterId'): row};
      return FormPanel.on(
        bench,
        title: t('Logbook', 'Cahier de textes'),
        subtitle: Text(event.subject.isEmpty ? event.title : event.subject),
        submit: locked
            ? t('Ask for the correction', 'Demander la correction')
            : t('Save', 'Enregistrer'),
        done: locked
            ? t('Correction sent for review.', 'Correction envoyée pour validation.')
            : t('Logbook saved.', 'Cahier enregistré.'),
        allowUnchanged: false,
        draft: 'log-${event.id}',
        items: [
          if (locked)
            NoteItem(
              t(
                'This entry was validated. Your change is applied once someone approves it.',
                'Cette séance est validée. Votre changement s’applique après approbation.',
              ),
              tone: Tone.warn,
            ),
          TextItem(
            'content',
            t('What was done', 'Travail réalisé'),
            initial: note.content,
            required: false,
            lines: 6,
          ),
          if (book.chapters.isNotEmpty) HeadItem(t('Chapters', 'Chapitres')),
          for (final chapter in book.chapters.entries) ...[
            ChoiceItem(
              'state-${chapter.key}',
              chapter.value,
              initial: progress[chapter.key] == null
                  ? ''
                  : progress[chapter.key]!.on('completed')
                  ? 'done'
                  : 'started',
              options: {
                '': t('Not this time', 'Pas cette fois'),
                'started': t('Worked on', 'Abordé'),
                'done': t('Finished', 'Terminé'),
              },
            ),
            TextItem(
              'note-${chapter.key}',
              t('Note on “${chapter.value}”', 'Remarque sur « ${chapter.value} »'),
              initial: progress[chapter.key]?.s('notes') ?? '',
              required: false,
              when: (v) => v['state-${chapter.key}'] != '',
            ),
          ],
          if (locked) TextItem.reason(t('Why change it?', 'Pourquoi ce changement ?')),
        ],
        onSubmit: (values) async {
          final body = {
            'expectedVersion': pending?['version'] ?? state['version'],
            'proposal': {
              ..._blank,
              'sessionNote': note.update(values.s('content')),
              'progress': [
                for (final id in book.chapters.keys)
                  if (values.opt('state-$id') case final chosen?)
                    {
                      'matterId': id,
                      'completed': chosen == 'done',
                      'notes': values.opt('note-$id'),
                    },
              ],
            },
            if (locked) 'reason': values.s('reason'),
            if (pending != null) 'correctionId': pending.id,
          };
          await context.session.run(
            pending != null
                ? 'revise-teacher-correction'
                : locked
                ? 'request-teacher-correction'
                : 'save-teacher-logbook',
            body,
            touches: const ['logbook', 'corrections', 'timetable'],
          );
        },
      );
    },
  );
}

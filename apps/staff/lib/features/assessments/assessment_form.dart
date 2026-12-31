import 'dart:convert';

import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/class_context.dart';
import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../../core/week.dart';
import '../shared/list_bench.dart';
import '../timetable/lesson_forms.dart' show decimalOf;
import 'assessment.dart';
import 'assessments.dart';

/// The assessment as it is now, or a refusal when it is no longer the one
/// that was opened.
Future<Json> unchanged(BuildContext context, AssessmentBook book, Assessment item) async {
  final t = context.lang.t;
  final raw = await context.work.client.getAssessmentEditorContext({
    'classGroupId': book.group.id,
    'periodId': book.period.id,
  });
  final fresh = raw.list('assessmentsRaw').where((r) => r.id == item.id).firstOrNull;
  if (fresh == null || jsonEncode(fresh) != jsonEncode(item.row)) {
    throw Refusal(
      t(
        'This assessment changed since you opened it. Close this form and open it again.',
        'Cette évaluation a changé depuis son ouverture. Fermez ce formulaire puis rouvrez-le.',
      ),
    );
  }
  return fresh;
}

class AssessmentForm extends StatelessWidget {
  const AssessmentForm(this.bench, this.book, {super.key, this.item});
  final Bench bench;
  final AssessmentBook book;
  final Assessment? item;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final row = item?.row;
    final session = context.session;
    String? day(String key) {
      final at = row?.at(key);
      return at == null ? null : dayKey(wallClock(work, at));
    }

    String? clock(String key) {
      final at = row?.at(key);
      if (at == null) return null;
      final local = wallClock(work, at);
      return clockText(local.hour * 60 + local.minute);
    }

    final today = schoolToday(work);
    final first = book.period.day('startDate'), last = book.period.day('endDate');
    final start = today.compareTo(first) >= 0 && today.compareTo(last) <= 0 ? today : last;
    String? positive(String value) => (decimalOf(value) ?? 0) > 0
        ? null
        : t('Enter a number above zero.', 'Saisissez un nombre supérieur à zéro.');
    bool homework(FormValues v) => (row?['kind'] ?? v['kind']) == 'homework';
    const decimal = TextInputType.numberWithOptions(decimal: true);
    return FormPanel.on(
      bench,
      title: row == null
          ? t('New assessment', 'Nouvelle évaluation')
          : t('Edit the assessment', 'Modifier l’évaluation'),
      subtitle: Text('${book.group.name} · ${book.period.s('name')}'),
      submit: row == null ? t('Create', 'Créer') : t('Save', 'Enregistrer'),
      done: row == null
          ? t('Assessment created.', 'Évaluation créée.')
          : t('Assessment saved.', 'Évaluation enregistrée.'),
      allowUnchanged: row == null,
      draft: row == null ? 'assessment-${book.group.id}' : null,
      items: [
        if (row == null)
          ChoiceItem(
            'kind',
            t('Type', 'Type'),
            initial: 'quiz',
            options: {for (final kind in assessmentKinds) kind: kindName(kind, t)},
          ),
        PickItem.of(
          'subject',
          t('Subject', 'Matière'),
          initial:
              row?.s('classSubjectId') ?? (book.available.length == 1 ? book.available.first : ''),
          options: [
            for (final id in {...book.available, ?row?.s('classSubjectId')})
              Pick(id, catalogLabel(book.offerings[id]?.s('name') ?? '', lang.code)),
          ],
        ),
        TextItem('title', t('Title', 'Intitulé'), initial: row?.s('title') ?? ''),
        DateItem(
          'day',
          t('Date', 'Date'),
          initial:
              day('startsAt') ?? (row?.opt('dueAt') == null ? start : civilDay(row?.opt('dueAt'))),
          first: work.year?.day('startDate'),
          last: work.year?.day('endDate'),
          help: t(
            'For homework, the day it is due.',
            'Pour un devoir à la maison, le jour où il est à rendre.',
          ),
        ),
        PairItem(
          TimeItem('start', t('Starts', 'Début'), initial: clock('startsAt') ?? '08:00'),
          TimeItem('end', t('Ends', 'Fin'), initial: clock('endsAt') ?? '09:00'),
          when: (v) => !homework(v),
        ),
        PairItem(
          TextItem(
            'max',
            t('Marked out of', 'Notée sur'),
            initial: '${row?['maxScore'] ?? 20}',
            kind: decimal,
            check: positive,
          ),
          TextItem(
            'coefficient',
            t('Coefficient', 'Coefficient'),
            initial: '${row?['coefficient'] ?? 1}',
            kind: decimal,
            check: positive,
          ),
        ),
        TextItem(
          'description',
          t('Instructions', 'Consignes'),
          initial: row?.s('description') ?? '',
          required: false,
          lines: 3,
        ),
        CustomItem(
          'files',
          t('Files handed out', 'Fichiers distribués'),
          initial: [
            for (final file in item?.attachments ?? const <Json>[])
              {'name': file.s('name'), 'size': file.s('size')},
          ],
          help: t(
            'Only the name and size are kept, so families know what to look for.',
            'Seuls le nom et la taille sont conservés, pour que les familles sachent quoi chercher.',
          ),
          check: (value) => rows(value).any((f) => f.opt('name') == null || f.opt('size') == null)
              ? t(
                  'Give each file a name and a size.',
                  'Indiquez le nom et la taille de chaque fichier.',
                )
              : null,
          builder: (context, value, onChanged, _) => _Files(rows(value), onChanged),
        ),
      ],
      onSubmit: (values) async {
        final paper = homework(values);
        if (!paper) {
          final from = minutesOf(values.s('start')), to = minutesOf(values.s('end'));
          if (from == null || to == null || to <= from) {
            throw Refusal(
              t('The end must be after the start.', 'La fin doit être après le début.'),
            );
          }
        }
        String at(String key) =>
            schoolInstant(work, values.s('day'), values.s(key)).toIso8601String();
        final body = {
          'classSubjectId': values.s('subject'),
          'title': values.s('title'),
          'coefficient': decimalOf(values.s('coefficient')),
          'maxScore': decimalOf(values.s('max')),
          'attachments': [
            for (final f in rows(values['files']))
              {'name': f.s('name').trim(), 'size': f.s('size').trim()},
          ],
          'dueAt': paper ? values.s('day') : null,
          'startsAt': paper ? null : at('start'),
          'endsAt': paper ? null : at('end'),
        };
        if (row == null) {
          final form = values.s(PanelForm.identity);
          bench.opensNext('asm-$form');
          await session.run(
            'create-assessment',
            {
              ...body,
              'id': 'asm-$form',
              'classGroupId': book.group.id,
              'periodId': book.period.id,
              'kind': values['kind'],
              'description': ?values.opt('description'),
              'createdAt': session.momentOf(form),
            },
            touches: const ['assessments', 'timetable'],
          );
          return;
        }
        final fresh = await unchanged(context, book, item!);
        await session.run(
          'update-assessment',
          {
            ...body,
            'assessmentId': row.id,
            'description': values.opt('description'),
            'lessonSessionId': paper ? null : fresh['lessonSessionId'],
          },
          touches: const ['assessments', 'timetable', 'grades'],
        );
      },
    );
  }
}

class _Files extends StatelessWidget {
  const _Files(this.files, this.onChanged);
  final List<Json> files;
  final ValueChanged<Object?> onChanged;

  void _set(int at, String key, String value) => onChanged([
    for (final (i, file) in files.indexed) i == at ? {...file, key: value} : file,
  ]);

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, file) in files.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.sm),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: TextFormField(
                    key: ValueKey(('name', i, files.length)),
                    initialValue: file.s('name'),
                    decoration: InputDecoration(labelText: t('Name', 'Nom')),
                    onChanged: (value) => _set(i, 'name', value),
                  ),
                ),
                const SizedBox(width: Gap.sm),
                Expanded(
                  child: TextFormField(
                    key: ValueKey(('size', i, files.length)),
                    initialValue: file.s('size'),
                    decoration: InputDecoration(labelText: t('Size', 'Taille')),
                    onChanged: (value) => _set(i, 'size', value),
                  ),
                ),
                IconButton(
                  tooltip: t('Remove', 'Retirer'),
                  onPressed: () => onChanged([...files]..removeAt(i)),
                  icon: const Icon(Icons.close, size: 18),
                ),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => onChanged([
              ...files,
              {'name': '', 'size': ''},
            ]),
            icon: const Icon(Icons.attach_file, size: 18),
            label: Text(t('Add a file name', 'Ajouter un nom de fichier')),
          ),
        ),
      ],
    );
  }
}

import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/clock.dart';
import '../../core/class_context.dart';
import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import 'student_file.dart';
import 'student_forms.dart';

/// Where the student is placed, what they take, and where they were before.
class StudentPlacement extends StatelessWidget {
  const StudentPlacement(this.bench, this.file, {super.key});
  final Bench bench;
  final StudentFile file;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final manages = file.can('ENROLLMENT_MANAGE') && file.work.yearId != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          t('Class', 'Classe'),
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  file.group?.s('name') ??
                      (file.classId == null
                          ? t('No class this year', 'Sans classe cette année')
                          : t('Placed in a class', 'Placé dans une classe')),
                  style: context.type.titleMedium,
                ),
                Text(
                  [?file.group?.opt('gradeName'), ?file.work.year?.opt('name')].join(' · '),
                  style: context.type.bodySmall,
                ),
                if (manages) ...[
                  const SizedBox(height: Gap.md),
                  Wrap(
                    spacing: Gap.sm,
                    runSpacing: Gap.sm,
                    children: [
                      FilledButton.tonal(
                        onPressed: () => bench.act('move'),
                        child: Text(
                          file.enrollmentId == null
                              ? t('Place in a class', 'Placer dans une classe')
                              : t('Change class', 'Changer de classe'),
                        ),
                      ),
                      if (file.enrollmentId != null) ...[
                        OutlinedButton(
                          onPressed: () => bench.act('leave'),
                          child: Text(t('Left the school', 'Départ de l’école')),
                        ),
                        OutlinedButton(
                          onPressed: () => bench.act('graduate'),
                          child: Text(t('Graduated', 'Fin de scolarité')),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ],
        ),
        if (file.work.yearId != null)
          SectionCard(
            t('Subjects this year', 'Matières de l’année'),
            trailing: !manages || file.enrollmentId == null
                ? null
                : TextButton(
                    onPressed: () => bench.act('subjects'),
                    child: Text(t('Optional subjects', 'Matières facultatives')),
                  ),
            children: [_Subjects(file)],
          ),
        SectionCard(t('Class history', 'Parcours'), children: [_History(file)]),
      ],
    );
  }
}

class _Subjects extends StatelessWidget {
  const _Subjects(this.file);
  final StudentFile file;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Reads<Json>(
      topics: const ['enrollments', 'student-subjects'],
      load: () => file.work.client.runQuery('get-student-subject-enrollments', {
        'studentId': file.id,
        'academicYearId': file.work.yearId,
      }),
      builder: (context, data) {
        final offerings = {for (final o in data.list('offerings')) o.id: o};
        final periods = namesOf(data.list('periods'));
        final now = clock();
        final taken = [
          for (final e in data.list('enrollments'))
            if (e['deletedAt'] == null &&
                (e['endedAt'] == null || e.at('endedAt')!.isAfter(now)) &&
                offerings.containsKey(e['classSubjectId']))
              e,
        ];
        if (taken.isEmpty) {
          return Text(
            t('No subjects yet.', 'Aucune matière pour le moment.'),
            style: context.type.bodySmall,
          );
        }
        String label(Json e) =>
            catalogLabel(offerings[e['classSubjectId']]!.s('name'), context.lang.code);
        taken.sort((a, b) => label(a).compareTo(label(b)));
        return Wrap(
          spacing: Gap.sm,
          runSpacing: Gap.sm,
          children: [
            for (final e in taken)
              StatusPill(
                [
                  label(e),
                  if (offerings[e['classSubjectId']]!.on('isOptional')) t('optional', 'facultatif'),
                  if (e['scope'] == 'periods')
                    e.list('periods').map((p) => periods[p['periodId']] ?? '').join(', '),
                ].join(' · '),
                tone: offerings[e['classSubjectId']]!.on('isOptional')
                    ? Tone.primary
                    : Tone.neutral,
              ),
          ],
        );
      },
    );
  }
}

class _History extends StatelessWidget {
  const _History(this.file);
  final StudentFile file;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    return Reads<Json>(
      topics: const ['enrollments'],
      load: () =>
          file.work.client.runQuery('get-student-placement-history', {'studentId': file.id}),
      builder: (context, data) {
        final classes = namesOf(data.list('classes'));
        final years = namesOf(rows(file.work.catalog['years']));
        final all = data.list('enrollments')
          ..sort((a, b) => b.i('enrollmentIndex').compareTo(a.i('enrollmentIndex')));
        if (all.isEmpty) {
          return Text(
            t('Never placed in a class.', 'Jamais placé dans une classe.'),
            style: context.type.bodySmall,
          );
        }
        return Ruled(gap: 0, [
          for (final row in all)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  Expanded(
                    child: TwoLine(
                      classes[row['classGroupId']] ?? t('A class', 'Une classe'),
                      [
                        ?years[row['academicYearId']],
                        if (row['enrolledAt'] != null) lang.date(row.day('enrolledAt')),
                        if (row['endedAt'] != null) '→ ${lang.date(row.day('endedAt'))}',
                        ?row.opt('progressionNotes'),
                      ].join(' · '),
                    ),
                  ),
                  StatusPill(
                    _state(row, t),
                    tone: row['status'] == 'closed' ? Tone.neutral : Tone.ok,
                  ),
                ],
              ),
            ),
        ]);
      },
    );
  }

  static String _state(Json row, String Function(String, String) t) =>
      switch (row['progressionDecision'] ?? row['endReason'] ?? row['status']) {
        'promoted' => t('Moved up', 'Admis'),
        'retained' => t('Repeats', 'Redouble'),
        'graduated' => t('Graduated', 'Diplômé'),
        'transferred' => t('Changed class', 'Changement de classe'),
        'withdrawn' => t('Left', 'Parti'),
        'completed' => t('Completed', 'Terminé'),
        'closed' => t('Ended', 'Terminé'),
        _ => t('Current', 'En cours'),
      };
}

/// The change of class. It says first what the student would lose and whether
/// this person may place someone in that class at all.
Widget moveStudent(BuildContext context, Bench bench, StudentFile file) {
  final t = context.t;
  final work = file.work;
  final session = context.session;
  final placed = file.enrollmentId;
  return FormPanel.on(
    bench,
    title: placed == null
        ? t('Place in a class', 'Placer dans une classe')
        : t('Change class', 'Changer de classe'),
    subtitle: Text(file.name),
    submit: placed == null ? t('Place', 'Placer') : t('Change class', 'Changer de classe'),
    done: t('Class updated.', 'Classe mise à jour.'),
    draft: 'move-${file.id}',
    items: [
      if (placed != null)
        NoteItem(
          t(
            'Marks and attendance recorded so far stay in the file. New ones follow the new class.',
            'Les notes et présences déjà saisies restent dans la fiche. Les suivantes seront celles de la nouvelle classe.',
          ),
        ),
      PickItem(
        'classId',
        t('New class', 'Nouvelle classe'),
        placeholder: t('Choose a class', 'Choisir une classe'),
        search: (text) async {
          final classes = await context.book.classes();
          final names = classPicks(classes);
          return searchIn([
            for (final c in classes)
              if (c.id != file.classId)
                Pick(
                  c.id,
                  names[c.id]!,
                  work.forStudent('ENROLLMENT_MANAGE', file.id, c.id)
                      ? null
                      : t('You cannot place students here', 'Vous ne pouvez pas y placer d’élèves'),
                ),
          ])(text);
        },
      ),
      ViewItem(
        (context, values) => Notice(
          t(
            'Your access does not cover this class. Ask someone who manages it to make the change.',
            'Votre accès ne couvre pas cette classe. Demandez à une personne qui la gère.',
          ),
          tone: Tone.warn,
        ),
        when: (v) =>
            v.opt('classId') != null &&
            !work.forStudent('ENROLLMENT_MANAGE', file.id, v.s('classId')),
      ),
      if (placed != null)
        CustomItem(
          'dropped',
          t('Optional subjects', 'Matières facultatives'),
          initial: '',
          when: (v) =>
              v.opt('classId') != null &&
              work.forStudent('ENROLLMENT_MANAGE', file.id, v.s('classId')),
          check: (value) => value == null || '$value'.isEmpty
              ? t(
                  'Wait for the check, then confirm what the student gives up.',
                  'Attendez la vérification, puis confirmez ce que l’élève abandonne.',
                )
              : null,
          builder: (context, value, onChanged, values) => _DropCheck(
            key: ValueKey(values['classId']),
            file: file,
            next: values.s('classId'),
            value: value as String? ?? '',
            onChanged: onChanged,
          ),
        ),
      DateItem(
        'day',
        t('From', 'À partir du'),
        initial: schoolToday(work),
        first: work.year?.day('startDate'),
        last: work.year?.day('endDate'),
      ),
    ],
    onSubmit: (values) async {
      final next = values.s('classId');
      if (!work.forStudent('ENROLLMENT_MANAGE', file.id, next)) {
        throw Refusal(
          t('Your access does not cover this class.', 'Votre accès ne couvre pas cette classe.'),
        );
      }
      final form = values.s(PanelForm.identity);
      final id = 'enr-${file.id}-$form';
      final at = values.s('day') == schoolToday(work)
          ? session.momentOf(form)
          : values.midnight('day')!;
      const touches = ['students', 'enrollments', 'classes', 'student-subjects'];
      if (placed == null) {
        await session.run('enroll-student', {
          'id': id,
          'studentId': file.id,
          'classGroupId': next,
          'enrolledAt': at,
        }, touches: touches);
      } else {
        await session.run('transfer-student', {
          'enrollmentId': placed,
          'nextEnrollmentId': id,
          'nextClassGroupId': next,
          'acknowledgedDroppedSubjectIds': values
              .s('dropped')
              .split(',')
              .where((v) => v.isNotEmpty && v != _none)
              .toList(),
          'effectiveAt': at,
        }, touches: touches);
      }
    },
  );
}

const _none = 'none';

class _DropCheck extends StatelessWidget {
  const _DropCheck({
    super.key,
    required this.file,
    required this.next,
    required this.value,
    required this.onChanged,
  });
  final StudentFile file;
  final String next, value;
  final ValueChanged<Object?> onChanged;

  Future<List<Json>> _lost() async {
    final client = file.work.client;
    final (current, offered) = await (
      client.runQuery('get-student-subject-enrollments', {
        'studentId': file.id,
        'academicYearId': file.work.yearId,
      }),
      client.classSubjects.listAll({'classGroupId': next}),
    ).wait;
    final kept = {
      for (final o in offered)
        if (o['isOffered'] != false) o['subjectId'],
    };
    final offerings = {for (final o in current.list('offerings')) o.id: o};
    final lost = <String, Json>{
      for (final e in current.list('enrollments'))
        if (e['deletedAt'] == null &&
            e['endedAt'] == null &&
            e['studentClassEnrollmentId'] == file.enrollmentId)
          if (offerings[e['classSubjectId']] case final o?)
            if (o.on('isOptional') && !kept.contains(o['subjectId'])) o.s('subjectId'): o,
    };
    return lost.values.toList();
  }

  @override
  Widget build(BuildContext context) => Reads<List<Json>>(
    load: () async {
      final lost = await _lost();
      // Nothing to give up needs no confirmation.
      if (lost.isEmpty && value.isEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) => onChanged(_none));
      }
      return lost;
    },
    waiting: Text(
      context.t('Checking optional subjects…', 'Vérification des matières facultatives…'),
    ),
    failed: (context, error, retry) =>
        FailedState(message: describeRead(error, context.t), retry: retry),
    builder: (context, lost) {
      final t = context.t;
      if (lost.isEmpty) {
        return Text(
          t(
            'The new class offers everything this student takes.',
            'La nouvelle classe propose tout ce que l’élève suit.',
          ),
          style: context.type.bodySmall,
        );
      }
      final names = lost.map((o) => catalogLabel(o.s('name'), context.lang.code)).join(', ');
      final ids = lost.map((o) => o.s('subjectId')).join(',');
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Notice(
            t('Not offered in the new class: $names.', 'Absent de la nouvelle classe : $names.'),
            tone: Tone.warn,
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: value == ids,
            onChanged: (on) => onChanged(on ?? false ? ids : ''),
            title: Text(t('The student gives up these subjects', 'L’élève abandonne ces matières')),
          ),
        ],
      );
    },
  );
}

Widget endPlacement(BuildContext context, Bench bench, StudentFile file) {
  final t = context.t;
  return FormPanel.on(
    bench,
    title: t('Left the school', 'Départ de l’école'),
    subtitle: Text(file.name),
    submit: t('End the placement', 'Terminer l’inscription'),
    danger: true,
    done: t('Placement ended.', 'Inscription terminée.'),
    items: [
      NoteItem(
        t(
          'The student leaves ${file.group?.s('name') ?? 'their class'} and its registers. The file, marks and payments stay. '
              'You can then issue a withdrawal certificate under Documents.',
          'L’élève quitte ${file.group?.s('name') ?? 'sa classe'} et ses appels. La fiche, les notes et les paiements restent. '
              'Vous pourrez ensuite établir un certificat de radiation dans Documents.',
        ),
        tone: Tone.warn,
      ),
      DateItem(
        'day',
        t('Last day', 'Dernier jour'),
        initial: schoolToday(file.work),
        last: schoolToday(file.work),
      ),
    ],
    onSubmit: (values) => context.session.run(
      'close-enrollment',
      {
        'enrollmentId': file.enrollmentId,
        'endReason': 'withdrawn',
        'endedAt': values.s('day') == schoolToday(file.work)
            ? context.session.momentOf(values.s(PanelForm.identity))
            : values.midnight('day'),
      },
      touches: const ['students', 'enrollments', 'classes'],
    ),
  );
}

Widget graduate(BuildContext context, Bench bench, StudentFile file) {
  final t = context.t;
  return FormPanel.on(
    bench,
    title: t('Graduated', 'Fin de scolarité'),
    subtitle: Text(file.name),
    submit: t('Record it', 'Enregistrer'),
    done: t('Recorded.', 'Enregistré.'),
    danger: true,
    items: [
      NoteItem(
        t(
          'The placement ends and the student is marked as graduated.',
          'L’inscription se termine et l’élève est marqué comme diplômé.',
        ),
        tone: Tone.warn,
      ),
      DateItem('day', t('On', 'Le'), initial: schoolToday(file.work), last: schoolToday(file.work)),
      TextItem('notes', t('Notes', 'Remarques'), required: false, lines: 2),
    ],
    onSubmit: (values) => context.session.run(
      'graduate-student',
      {
        'enrollmentId': file.enrollmentId,
        'effectiveAt': values.s('day') == schoolToday(file.work)
            ? context.session.momentOf(values.s(PanelForm.identity))
            : values.midnight('day'),
        'notes': ?values.opt('notes'),
      },
      touches: const ['students', 'enrollments', 'classes'],
    ),
  );
}

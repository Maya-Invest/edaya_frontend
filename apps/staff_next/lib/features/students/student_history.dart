import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/class_context.dart';
import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../attendance/writer.dart';
import '../shared/list_bench.dart';
import '../shared/more_list.dart';
import 'student_file.dart';

String markName(String? status, String Function(String, String) t) => switch (status) {
  'present' => t('Present', 'Présent'),
  'late' => t('Late', 'En retard'),
  'absent' => t('Absent', 'Absent'),
  _ => t('Not marked', 'Non pointé'),
};

Tone markTone(String? status) => switch (status) {
  'present' => Tone.ok,
  'late' => Tone.warn,
  'absent' => Tone.danger,
  _ => Tone.neutral,
};

class StudentAttendance extends StatelessWidget {
  const StudentAttendance(this.bench, this.file, {super.key});
  final Bench bench;
  final StudentFile file;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final group = file.group;
    final writer = AttendanceWriter(file.work, gradeOf: (_) => group?.opt('gradeLevelId'));
    final daily = group != null && group['attendanceMode'] != 'session';
    final records = file.classId != null && writer.allowed('ATTENDANCE_RECORD', file.classId!);
    Future<Json> read([String? cursor]) =>
        file.work.client.getStudentAttendanceHistory({'studentId': file.id, 'cursor': ?cursor});
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (records)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.lg),
            child: Align(
              alignment: Alignment.centerLeft,
              child: daily
                  ? FilledButton.tonal(
                      onPressed: () => bench.act('absence'),
                      child: Text(t('Record an absence', 'Saisir une absence')),
                    )
                  : OutlinedButton(
                      onPressed: () => context.nav.open(
                        '/classes/${Uri.encodeComponent(file.classId!)}/timetable',
                      ),
                      child: Text(
                        t('Open the lessons of the class', 'Ouvrir les cours de la classe'),
                      ),
                    ),
            ),
          ),
        Reads<Json>(
          topics: const ['attendance'],
          load: read,
          builder: (context, data) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: Gap.sm,
                children: [
                  for (final key in marks)
                    StatusPill(
                      '${markName(key, t)} · ${lang.number(data.i(key))}',
                      tone: markTone(key),
                    ),
                ],
              ),
              const SizedBox(height: Gap.md),
              if (data.list('items').isEmpty)
                EmptyState(
                  icon: Icons.event_available_outlined,
                  title: t('No attendance recorded yet', 'Aucune présence saisie'),
                )
              else
                MoreList(
                  first: data,
                  next: read,
                  builder: (context, items) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final row in items)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Expanded(
                                child: TwoLine(
                                  lang.longDay(row.day('date')),
                                  row['eventKind'] == 'daily'
                                      ? t('Whole day', 'Journée entière')
                                      : [
                                          ?row.opt('time'),
                                          catalogLabel(row.s('label'), lang.code),
                                        ].join(' · '),
                                ),
                              ),
                              StatusPill(
                                markName(row.opt('status'), t),
                                tone: markTone(row.opt('status')),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class AbsenceForm extends StatelessWidget {
  const AbsenceForm(this.bench, this.file, {super.key});
  final Bench bench;
  final StudentFile file;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final today = schoolToday(file.work);
    final writer = AttendanceWriter(file.work, gradeOf: (_) => file.group?.opt('gradeLevelId'));
    return FormPanel.on(
      bench,
      title: t('Record an absence', 'Saisir une absence'),
      subtitle: Text(file.name),
      submit: t('Record', 'Enregistrer'),
      done: t('Attendance saved.', 'Présence enregistrée.'),
      items: [
        ChoiceItem(
          'status',
          t('The student was', 'L’élève était'),
          initial: 'absent',
          options: {'absent': t('Absent', 'Absent'), 'late': t('Late', 'En retard')},
        ),
        DateItem('day', t('On', 'Le'), initial: today, last: today),
        NoteItem(
          t(
            'If the class register for that day is already submitted, this corrects it.',
            'Si l’appel de ce jour est déjà validé, cette saisie le corrige.',
          ),
        ),
      ],
      onSubmit: (values) async {
        try {
          await writer.save(Occurrence.daily(file.classId!, values.s('day')), {
            file.id: values.s('status'),
          }, () => true);
        } on ApiError catch (error) {
          if (error.status != 409 || error.body != null) rethrow;
          throw Refusal(
            t(
              'The register changed or the student was not in this class that day.',
              'L’appel a changé ou l’élève n’était pas dans cette classe ce jour-là.',
            ),
          );
        }
        if (context.mounted) context.session.touch(const ['attendance', 'students']);
      },
    );
  }
}

class StudentMarks extends StatefulWidget {
  const StudentMarks(this.file, {super.key});
  final StudentFile file;

  @override
  State<StudentMarks> createState() => _StudentMarksState();
}

class _StudentMarksState extends State<StudentMarks> with LevitStateMixin {
  late final _subject = own(LxVar<String?>(null));

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final lang = context.lang;
    final file = widget.file;
    final subject = _subject();
    Future<Json> read([String? cursor]) => file.work.client.getStudentGradeHistory({
      'studentId': file.id,
      'subject': ?subject,
      'cursor': ?cursor,
    });
    return Reads<Json>(
      key: ValueKey(subject),
      topics: const ['grades'],
      load: read,
      builder: (context, data) {
        final subjects = data.list('subjects');
        if (data.i('total') == 0 && subject == null) {
          return EmptyState(icon: Icons.grading_outlined, title: t('No marks yet', 'Aucune note'));
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: Gap.lg,
              runSpacing: Gap.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ChoiceFilter<String>(
                  label: t('Subject', 'Matière'),
                  value: subject,
                  options: {
                    for (final s in subjects)
                      s.s('subject'): catalogLabel(s.s('subject'), lang.code),
                    for (final held in [?subject]) held: catalogLabel(held, lang.code),
                  },
                  onChanged: (value) => _subject.value = value,
                ),
                Text(
                  [
                    if (data.n('average') case final value?)
                      t('Average ${lang.number(value)} / 20', 'Moyenne ${lang.number(value)} / 20'),
                    t(
                      '${data.i('graded')} of ${data.i('total')} assessments marked',
                      '${data.i('graded')} évaluations notées sur ${data.i('total')}',
                    ),
                  ].join(' · '),
                  style: context.type.bodySmall,
                ),
              ],
            ),
            if (subject == null && subjects.length > 1) ...[
              SectionTitle(t('By subject', 'Par matière')),
              for (final s in subjects)
                InkWell(
                  onTap: () => _subject.value = s.s('subject'),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                    child: Row(
                      children: [
                        Expanded(child: Text(catalogLabel(s.s('subject'), lang.code))),
                        Text(
                          s.n('average') == null ? '—' : lang.number(s.n('average')!),
                          style: context.type.titleSmall!.copyWith(fontFeatures: tabular),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
            SectionTitle(t('Marks', 'Notes')),
            MoreList(
              first: data,
              next: read,
              builder: (context, items) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final row in items)
                    InkWell(
                      onTap: row.opt('classGroupId') == null || !file.work.can('ASSESSMENT_READ')
                          ? null
                          : () => context.nav.open(
                              '/classes/${Uri.encodeComponent(row.s('classGroupId'))}'
                              '/evaluations/${Uri.encodeComponent(row.s('assessmentId'))}',
                            ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: TwoLine(
                                row.s('title'),
                                [
                                  catalogLabel(row.s('subject'), lang.code),
                                  lang.date(row.day('date')),
                                  if (row.n('coefficient') case final c?)
                                    t('coef. ${lang.number(c)}', 'coef. ${lang.number(c)}'),
                                ].join(' · '),
                              ),
                            ),
                            Text(
                              row.n('score') == null
                                  ? t('Not marked', 'Non noté')
                                  : '${lang.number(row.n('score')!)} / ${lang.number(row.n('outOf') ?? 20)}',
                              style: context.type.titleSmall!.copyWith(fontFeatures: tabular),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  });
}

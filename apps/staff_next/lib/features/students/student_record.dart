import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/listing.dart';
import '../../core/school_period.dart';
import '../../core/scope.dart';
import '../incidents/student_incidents.dart';
import '../shared/documents.dart';
import '../shared/list_bench.dart';
import '../shared/people.dart';
import 'student_documents.dart';
import 'student_file.dart';
import 'student_forms.dart';
import 'student_history.dart';
import 'student_money.dart';
import 'student_placement.dart';
import 'student_profile.dart';
import 'student_report.dart';
import 'subject_choices.dart';

/// Everything the school knows about one student, in one place.
class StudentRecord extends StatelessWidget {
  const StudentRecord({super.key, required this.bench, required this.id, this.classId});

  final Bench bench;
  final String id;
  final String? classId;

  static Map<String, String> tabs(StudentFile file, String Function(String, String) t) => {
    '': t('Profile', 'Profil'),
    if (file.can('ENROLLMENT_READ')) 'enrollments': t('Class and subjects', 'Classe et matières'),
    if (file.can('ATTENDANCE_READ')) 'attendance': t('Attendance', 'Présences'),
    if (file.can('GRADE_READ')) 'grades': t('Marks', 'Notes'),
    if (file.can('REPORT_CARD_READ')) 'report-card': t('Report card', 'Bulletin'),
    if (file.can('DISCIPLINE_READ')) 'incidents': t('Incidents', 'Incidents'),
    if (file.can('PAYMENT_READ')) 'finances': t('Money', 'Finances'),
    'documents': t('Documents', 'Documents'),
  };

  @override
  Widget build(BuildContext context) {
    final work = context.work;
    final lang = context.lang;
    final book = context.book;
    final period = classId == null
        ? null
        : bench.filterOrNull('periodId') ?? schoolPeriod(work, Uri())?['id'] as String?;
    return Reads<StudentFile>(
      key: ValueKey((id, period)),
      topics: const ['students', 'enrollments'],
      load: () => StudentFile.load(
        work,
        id,
        lang,
        classById: book.classById,
        classId: classId,
        periodId: period,
      ),
      waiting: Inspector(title: '', onClose: bench.close, child: const LoadingState()),
      failed: (context, error, retry) => ReadFailure(bench, error, retry),
      builder: (context, file) {
        final form = bench.action == null ? null : _form(context, file);
        return form ?? _file(context, file);
      },
    );
  }

  Widget? _form(BuildContext context, StudentFile file) => switch (bench.action) {
    'edit' when file.can('STUDENT_MANAGE') => editStudent(context, bench, file),
    'identifier' when file.can('STUDENT_MANAGE') => correctIdentifier(context, bench, file),
    'status' when file.can('STUDENT_MANAGE') => studentStatus(context, bench, file),
    'guardian' when file.can('PARENT_MANAGE') => GuardianLinkForm(bench, file),
    'year' when file.can('STUDENT_MANAGE') => YearProfileForm(bench, file),
    'health' when file.can('STUDENT_HEALTH_UPDATE') => HealthForm(bench, file),
    'note' when file.can('STUDENT_NOTE_MANAGE') => NoteForm(bench, file),
    'photo' when file.can('STUDENT_MANAGE') => PhotoReview(bench, file),
    'move' when file.can('ENROLLMENT_MANAGE') => moveStudent(context, bench, file),
    'leave' when file.can('ENROLLMENT_MANAGE') && file.enrollmentId != null => endPlacement(
      context,
      bench,
      file,
    ),
    'graduate' when file.can('ENROLLMENT_MANAGE') && file.enrollmentId != null => graduate(
      context,
      bench,
      file,
    ),
    'subjects'
        when file.can('ENROLLMENT_MANAGE') && file.enrollmentId != null && file.classId != null =>
      SubjectChoices(
        students: [
          {...file.student, 'enrollmentId': file.enrollmentId, 'classId': file.classId},
        ],
        classId: file.classId!,
        onClose: bench.endAction,
      ),
    'absence' => AbsenceForm(bench, file),
    'incident' when file.can('DISCIPLINE_CREATE') => newStudentIncident(context, bench, file),
    'document' => DocumentForm(bench, file),
    'void' => voidDocument(context, bench, file.name),
    'annual' => AnnualReport(bench, file),
    'comments' => ReportComments(bench, file),
    _ => null,
  };

  Widget _file(BuildContext context, StudentFile file) {
    final t = context.t;
    final lang = context.lang;
    final all = tabs(file, t);
    final tab = all.containsKey(bench.tab) ? bench.tab : '';
    final before = bench.neighbour(-1), after = bench.neighbour(1);
    return Inspector(
      cards: true,
      title: file.name,
      leading: Portrait(
        file.student,
        size: 52,
        student: true,
        muted: file.student['status'] != 'active',
      ),
      subtitle: Wrap(
        spacing: Gap.md,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(file.student.opt('identifier') ?? t('No identifier', 'Sans matricule')),
          if (file.group case final group?)
            TextButton(
              style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 26)),
              onPressed: () => context.nav.peek('class', group.id),
              child: Text(group.s('name')),
            )
          else
            Text(t('No class this year', 'Sans classe cette année')),
          if (file.average != null)
            Text(
              t('Average ${lang.number(file.average!)}', 'Moyenne ${lang.number(file.average!)}'),
            ),
          if (file.attendance != null)
            Text(
              t(
                'Present ${lang.number(file.attendance!)} %',
                'Présence ${lang.number(file.attendance!)} %',
              ),
            ),
        ],
      ),
      status: [PersonStatus(file.student.opt('status'))],
      onClose: bench.close,
      trailing: [
        IconButton(
          tooltip: t('Previous student', 'Élève précédent'),
          onPressed: before == null ? null : () => bench.open(before),
          icon: const Icon(Icons.keyboard_arrow_up),
        ),
        IconButton(
          tooltip: t('Next student', 'Élève suivant'),
          onPressed: after == null ? null : () => bench.open(after),
          icon: const Icon(Icons.keyboard_arrow_down),
        ),
      ],
      tabs: TabStrip(value: tab, tabs: all, onChanged: bench.show),
      actions: file.can('STUDENT_MANAGE') ? studentActions(context, bench, file) : const [],
      child: KeyedSubtree(
        key: ValueKey(tab),
        child: switch (tab) {
          'enrollments' => StudentPlacement(bench, file),
          'attendance' => StudentAttendance(bench, file),
          'grades' => StudentMarks(file),
          'report-card' => StudentReport(bench, file),
          'incidents' => StudentIncidents(bench, file),
          'finances' => StudentMoney(bench, file),
          'documents' => StudentDocuments(bench, file),
          _ => StudentProfile(bench, file),
        },
      ),
    );
  }
}

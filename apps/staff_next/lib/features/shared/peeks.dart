import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/scope.dart';
import 'people.dart';

/// Where the full record of a kind opens.
String recordPath(String kind, String id) {
  final at = Uri.encodeComponent(id);
  return switch (kind) {
    'student' => '/school/students/$at/profile',
    'guardian' => '/school/guardians/$at',
    'staff' => '/school/staff/$at/profile',
    'teacher' => '/school/teachers/$at/profile',
    'class' => '/classes/$at/students',
    'charge' => '/finance/billing/$at',
    _ => '/dashboard',
  };
}

typedef PeekView = ({
  String title,
  Widget? leading,
  Widget? subtitle,
  List<Widget> status,
  Widget body,
});

/// The essentials of one linked record. It never edits, so it can open over
/// anything.
class PeekCard extends StatelessWidget {
  const PeekCard({super.key, required this.kind, required this.id});
  final String kind, id;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Reads<PeekView>(
      load: () => _load(context),
      topics: const ['students', 'guardians', 'staff', 'teachers', 'classes', 'money'],
      failed: (context, error, retry) => _frame(
        context,
        title: t('Record', 'Fiche'),
        body: missing(error)
            ? Notice(
                t('This record no longer exists.', 'Cette fiche n’existe plus.'),
                tone: Tone.warn,
              )
            : forbidden(error)
            ? Notice(describeRead(error, t), tone: Tone.warn)
            : FailedState(message: describeRead(error, t), retry: retry),
      ),
      waiting: _frame(context, title: '', body: const LoadingState()),
      builder: (context, view) => _frame(
        context,
        title: view.title,
        leading: view.leading,
        subtitle: view.subtitle,
        status: view.status,
        body: view.body,
        open: true,
      ),
    );
  }

  Widget _frame(
    BuildContext context, {
    required String title,
    required Widget body,
    Widget? leading,
    Widget? subtitle,
    List<Widget> status = const [],
    bool open = false,
  }) => Inspector(
    title: title,
    leading: leading,
    subtitle: subtitle,
    status: status,
    onClose: context.nav.endPeek,
    actionsOnTop: true,
    actions: [
      if (open)
        OutlinedButton.icon(
          onPressed: () => context.nav.jump(recordPath(kind, id)),
          icon: const Icon(Icons.open_in_full, size: 16),
          label: Text(context.t('Open full record', 'Ouvrir la fiche')),
        ),
    ],
    child: body,
  );

  Future<PeekView> _load(BuildContext context) => switch (kind) {
    'student' => _student(context),
    'guardian' => _guardian(context),
    'staff' => _staff(context),
    'teacher' => _teacher(context),
    'class' => _class(context),
    'charge' => _charge(context),
    _ => throw Refusal(context.t('Unknown record', 'Fiche inconnue')),
  };

  Future<PeekView> _student(BuildContext context) async {
    final t = context.lang.t;
    final lang = context.lang;
    final work = context.work;
    final book = context.book;
    final found = (await work.client.runQuery('get-student-profile', {
      'studentId': id,
    })).obj('profile');
    if (found.isEmpty) {
      throw Refusal(t('This record no longer exists.', 'Cette fiche n’existe plus.'));
    }
    final student = found.obj('student');
    final group = await _tolerate(() => book.classById(found.s('classId')));
    final contacts = work.can('PARENT_READ')
        ? await _tolerate(() => work.client.runQuery('get-student-contacts', {'studentId': id}))
        : null;
    return (
      title: personName(student),
      leading: Portrait(student, size: 44, student: true),
      subtitle: Text(student.opt('identifier') ?? t('No identifier', 'Sans matricule')),
      status: [PersonStatus(student.opt('status'))],
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Facts([
            (
              t('Class', 'Classe'),
              group == null
                  ? t('None this year', 'Aucune cette année')
                  : _Link(group.s('name'), 'class', group.id),
            ),
            if (student.opt('birthDate') != null)
              (t('Born', 'Naissance'), lang.date(student.day('birthDate'))),
            if (studentAverage(found) case final value?)
              (t('Average', 'Moyenne'), '${lang.number(value)} / 20'),
            if (found.n('attendance') case final value?)
              (t('Attendance', 'Présence'), '${lang.number(value)} %'),
          ]),
          if (contacts != null) ...[
            _Part(t('Guardians', 'Responsables')),
            for (final link in contacts.list('links'))
              if (contacts.list('guardians').where((g) => g.id == link['guardianId']).firstOrNull
                  case final person?)
                _Person(
                  person,
                  kind: 'guardian',
                  detail: relationshipName(link.opt('relationship'), t),
                ),
            if (contacts.list('links').isEmpty)
              Text(t('None linked yet', 'Aucun pour le moment'), style: null),
          ],
        ],
      ),
    );
  }

  Future<PeekView> _guardian(BuildContext context) async {
    final t = context.lang.t;
    final work = context.work;
    final book = context.book;
    final found = await work.client.runQuery('get-guardian-profile', {'guardianId': id});
    final person = found.obj('guardian');
    if (person.isEmpty) {
      throw Refusal(t('This record no longer exists.', 'Cette fiche n’existe plus.'));
    }
    final links = found.list('links');
    final students = await _tolerate(
      () => studentsOf(work, [for (final link in links) link.s('studentId')]),
    );
    final classes = namesOf(await _tolerate(book.classes) ?? const []);
    return (
      title: personName(person),
      leading: Portrait(person, size: 44),
      subtitle: person.opt('occupation') == null ? null : Text(person.s('occupation')),
      status: const <Widget>[],
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Contacts(person),
          _Part(t('Children at the school', 'Enfants à l’école')),
          for (final link in links)
            if (students?[link['studentId']] case final student?)
              _Person(
                student,
                kind: 'student',
                detail:
                    classes[student['classId']] ??
                    t('No class this year', 'Sans classe cette année'),
              )
            else
              Text(t('A student you cannot open', 'Un élève hors de votre accès')),
          for (final link in links)
            if (link.opt('contactRestrictions') case final note?) ...[
              const SizedBox(height: Gap.md),
              Notice(note, tone: Tone.warn),
            ],
        ],
      ),
    );
  }

  Future<PeekView> _staff(BuildContext context) async {
    final t = context.lang.t;
    final work = context.work;
    final found = (await work.client.runQuery('get-staff-profile', {
      'staffId': id,
      'schoolId': work.schoolId,
    })).obj('profile');
    final person = found.obj('staff');
    if (person.isEmpty) {
      throw Refusal(t('This record no longer exists.', 'Cette fiche n’existe plus.'));
    }
    final groups = namesOf(found.list('groups'));
    final held = {
      for (final row in found.list('assignments')) groups[row['classGroupId']],
    }.nonNulls.toList();
    return (
      title: personName(person),
      leading: Portrait(person, size: 44),
      subtitle: Text(roleName(person.opt('profileRole'), t)),
      status: [PersonStatus(lifeCycle(person))],
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Contacts(person),
          if (held.isNotEmpty) ...[_Part(t('Classes', 'Classes')), Text(held.join(', '))],
        ],
      ),
    );
  }

  Future<PeekView> _teacher(BuildContext context) async {
    final t = context.lang.t;
    final work = context.work;
    final book = context.book;
    final person = await work.client.teachers.get(id);
    final held = work.yearId == null
        ? null
        : await _tolerate(
            () => work.client.teacherAssignments.listAll({
              'teacherId': id,
              'academicYearId': work.yearId,
            }),
          );
    final classes = namesOf(await _tolerate(book.classes) ?? const []);
    return (
      title: personName(person),
      leading: Portrait(person, size: 44),
      subtitle: Text(person.opt('identifier') ?? t('Teacher', 'Enseignant')),
      status: [PersonStatus(lifeCycle(person))],
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Contacts(person),
          if (held != null) ...[
            _Part(t('Classes this year', 'Classes cette année')),
            Text(
              {
                for (final row in held) classes[row['classGroupId']],
              }.nonNulls.join(', ').ifEmpty(t('None yet', 'Aucune pour le moment')),
            ),
          ],
        ],
      ),
    );
  }

  Future<PeekView> _class(BuildContext context) async {
    final t = context.lang.t;
    final group = await context.book.classById(id);
    if (group == null) {
      throw Refusal(
        t('This class is not in the open year.', 'Cette classe n’est pas dans l’année ouverte.'),
      );
    }
    return (
      title: group.s('name'),
      leading: null,
      subtitle: Text(group.s('gradeName')),
      status: const <Widget>[],
      body: Facts([
        (
          t('Students', 'Élèves'),
          group['capacity'] == null
              ? '${group.i('students')}'
              : t(
                  '${group.i('students')} of ${group.i('capacity')} places',
                  '${group.i('students')} pour ${group.i('capacity')} places',
                ),
        ),
        (
          t('Attendance', 'Appel'),
          group['attendanceMode'] == 'session'
              ? t('Each lesson', 'À chaque cours')
              : t('Once a day', 'Une fois par jour'),
        ),
      ]),
    );
  }

  Future<PeekView> _charge(BuildContext context) async {
    final t = context.lang.t;
    final lang = context.lang;
    final work = context.work;
    final row = await work.client.studentCharges.get(id);
    String money(num value) => moneyText(work, lang, value, row.opt('currency'));
    final due = row.i('expectedAmount') + row.i('adjustmentAmount') - row.i('waiverAmount');
    return (
      title: row.s('label'),
      leading: null,
      subtitle: row['dueDate'] == null
          ? null
          : Text(
              t(
                'Due ${lang.date(row.day('dueDate'))}',
                'Échéance ${lang.date(row.day('dueDate'))}',
              ),
            ),
      status: const <Widget>[],
      body: Facts([
        (t('Amount due', 'Montant dû'), money(due)),
        (t('Paid', 'Payé'), money(row.i('allocatedAmount'))),
        (t('Remaining', 'Reste à payer'), money(due - row.i('allocatedAmount'))),
      ]),
    );
  }
}

Future<T?> _tolerate<T>(Future<T?> Function() read) async {
  try {
    return await read();
  } catch (_) {
    return null;
  }
}

/// Students by id with their class this year, for the ones this person may
/// read.
Future<Map<String, Json>> studentsOf(Workspace work, List<String> ids) async {
  final found = <String, Json>{};
  final wanted = ids.where((id) => id.isNotEmpty).toSet().toList();
  for (var i = 0; i < wanted.length; i += 50) {
    final batch = wanted.skip(i).take(50).toList();
    final (people, places) = await (
      work.client.students.listAll({
        'id': {r'$in': batch},
      }),
      work.can('CLASS_READ')
          ? work.client.enrollments.listAll({
              'studentId': {r'$in': batch},
              'academicYearId': ?work.yearId,
              'status': 'active',
            })
          : Future.value(const <Json>[]),
    ).wait;
    final classes = {for (final p in places) p['studentId']: p['classGroupId']};
    for (final person in people) {
      found[person.id] = {...person, 'classId': classes[person.id]};
    }
  }
  return found;
}

/// A job title. The school's own titles are shown as written.
String roleName(String? role, String Function(String en, String fr) t) => switch (role) {
  'owner' => t('School owner', 'Propriétaire de l’école'),
  'directeur' => t('Principal', 'Directeur'),
  'deputy_director' => t('Deputy principal', 'Directeur adjoint'),
  'studies_director' => t('Head of studies', 'Directeur des études'),
  'educateur' => t('Supervisor', 'Éducateur'),
  'cpe' => t('Student life adviser', 'Conseiller d’éducation'),
  'secretary' => t('Secretary', 'Secrétaire'),
  'accountant' => t('Accountant', 'Comptable'),
  'it_admin' => t('IT administrator', 'Administrateur informatique'),
  null || '' || 'staff' => t('Staff member', 'Personnel'),
  final other => other,
};

extension Fallback on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

class _Person extends StatelessWidget {
  const _Person(this.row, {required this.kind, required this.detail});
  final Json row;
  final String kind, detail;

  @override
  Widget build(BuildContext context) => PersonLink(row, kind: kind, detail: detail);
}

class _Link extends StatelessWidget {
  const _Link(this.label, this.kind, this.id);
  final String label, kind, id;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: TextButton(
      style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 28)),
      onPressed: () => context.nav.jump(recordPath(kind, id)),
      child: Text(label),
    ),
  );
}

/// A person on another record. It opens over the page.
class PersonLink extends StatelessWidget {
  const PersonLink(this.row, {super.key, required this.kind, this.detail, this.trailing});
  final Json row;
  final String kind;
  final String? detail;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: RowTap(
      onTap: () => context.nav.peek(kind, row.id),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Portrait(row, size: 34, student: kind == 'student'),
            const SizedBox(width: Gap.md),
            Expanded(child: TwoLine(personName(row), detail)),
            if (trailing case final trailing?)
              largeText(context) ? Flexible(child: trailing) : trailing,
          ],
        ),
      ),
    ),
  );
}

/// A preview stays flat, so a line marks where its next part starts.
class _Part extends StatelessWidget {
  const _Part(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: Gap.lg),
      Divider(height: 1, color: context.ed.line),
      Padding(
        padding: const EdgeInsets.only(top: Gap.lg, bottom: Gap.sm),
        child: Semantics(header: true, child: Text(title, style: context.type.titleSmall)),
      ),
    ],
  );
}

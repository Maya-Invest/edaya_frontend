import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import '../shared/lookups.dart';
import '../shared/people.dart';
import '../shared/people_forms.dart';
import 'student_file.dart';
import 'student_profile.dart';

List<FormItem> _identity(BuildContext context, [Json row = const {}]) {
  final t = context.t;
  final today = schoolToday(context.work);
  return [
    PairItem(
      TextItem('lastName', t('Last name', 'Nom'), initial: row.s('lastName'), max: 100),
      TextItem('firstName', t('First name', 'Prénom'), initial: row.s('firstName'), max: 100),
    ),
    PairItem(
      ChoiceItem(
        'gender',
        t('Gender', 'Sexe'),
        initial: row.opt('gender'),
        options: {null: '—', 'F': t('Female', 'Féminin'), 'M': t('Male', 'Masculin')},
      ),
      DateItem(
        'birthDate',
        t('Birth date', 'Date de naissance'),
        initial: row.day('birthDate'),
        required: false,
        last: today,
      ),
    ),
    PairItem(
      TextItem(
        'placeOfBirth',
        t('Place of birth', 'Lieu de naissance'),
        initial: row.s('placeOfBirth'),
        required: false,
      ),
      TextItem(
        'nationality',
        t('Nationality', 'Nationalité'),
        initial: row.s('nationality'),
        required: false,
      ),
    ),
    PairItem(
      TextItem(
        'globalIdentifier',
        t('National identifier', 'Matricule national'),
        initial: row.s('globalIdentifier'),
        required: false,
      ),
      DateItem(
        'enrollmentDate',
        t('Joined the school on', 'Entrée dans l’école le'),
        initial: row.isEmpty ? schoolToday(context.work) : row.day('enrollmentDate'),
        required: false,
      ),
    ),
  ];
}

Json _person(FormValues values, {required bool creating}) => {
  'lastName': values.s('lastName'),
  'firstName': values.s('firstName'),
  for (final key in const ['gender', 'placeOfBirth', 'nationality', 'globalIdentifier'])
    if (!creating || values.opt(key) != null) key: values.opt(key),
  for (final key in const ['birthDate', 'enrollmentDate'])
    if (!creating || values.opt(key) != null) key: values.midnight(key),
};

Map<String, String> classPicks(List<Json> classes) => {
  for (final c in classes)
    c.id: [
      c.s('name'),
      if (c['capacity'] != null) '${c.i('students')}/${c.i('capacity')}',
    ].join(' · '),
};

Widget newStudent(BuildContext context, Bench bench, {String? classId}) {
  final t = context.t;
  final work = context.work;
  final session = context.session;
  final places = work.yearId != null && work.can('ENROLLMENT_MANAGE') && work.can('CLASS_READ');
  return FormPanel.on(
    bench,
    title: t('Add a student', 'Ajouter un élève'),
    submit: t('Add student', 'Ajouter l’élève'),
    draft: 'new-student',
    done: t('Student added.', 'Élève ajouté.'),
    items: [
      ..._identity(context),
      TextItem(
        'identifier',
        t('School identifier', 'Matricule'),
        required: false,
        check: checkIdentifier(t),
        help: t('Leave empty to get the next one.', 'Laissez vide pour obtenir le suivant.'),
      ),
      if (places)
        PickItem(
          'classId',
          t('Class', 'Classe'),
          required: false,
          initial: classId ?? '',
          initialLabel: classId == null ? null : t('This class', 'Cette classe'),
          placeholder: t('Choose later', 'Choisir plus tard'),
          search: (text) async => searchIn([
            for (final e in classPicks(await context.book.classes()).entries)
              if (work.forStudent('ENROLLMENT_MANAGE', '', e.key)) Pick(e.key, e.value),
          ])(text),
        ),
    ],
    onSubmit: (values) async {
      final id = values.s(PanelForm.identity);
      bench.opensNext(id);
      await session.once('register-$id', () async {
        await session.run(
          'register-student',
          {
            'id': id,
            'schoolId': work.schoolId,
            'identifier': ?values.opt('identifier')?.toUpperCase(),
            ..._person(values, creating: true),
          },
          touches: const ['students', 'counts'],
        );
      });
      if (values.opt('classId') case final group?) {
        try {
          await session.run(
            'enroll-student',
            {'id': 'enr-$id', 'studentId': id, 'classGroupId': group},
            touches: const ['students', 'enrollments', 'classes'],
          );
        } catch (error) {
          throw Refusal(
            t(
              'The student was added but not placed in the class. Save again to retry. ${describeError(error, t)}',
              'L’élève est ajouté mais pas encore placé dans la classe. Enregistrez à nouveau. ${describeError(error, t)}',
            ),
          );
        }
      }
    },
  );
}

Widget editStudent(BuildContext context, Bench bench, StudentFile file) => FormPanel.on(
  bench,
  title: context.t('Edit ${file.name}', 'Modifier ${file.name}'),
  submit: context.t('Save', 'Enregistrer'),
  done: context.t('Saved.', 'Enregistré.'),
  draft: 'student-${file.id}',
  allowUnchanged: false,
  items: _identity(context, file.student),
  onSubmit: (values) => context.session.run(
    'update-student-profile',
    {'studentId': file.id, ..._person(values, creating: false)},
    touches: const ['students'],
  ),
);

Widget correctIdentifier(BuildContext context, Bench bench, StudentFile file) => identifierForm(
  context,
  bench,
  group: 'students',
  row: file.student,
  touches: const ['students'],
);

Widget studentStatus(BuildContext context, Bench bench, StudentFile file) {
  final t = context.t;
  return FormPanel.on(
    bench,
    title: t('Change status', 'Changer le statut'),
    subtitle: Text(file.name),
    submit: t('Change status', 'Changer le statut'),
    done: t('Status changed.', 'Statut changé.'),
    allowUnchanged: false,
    items: [
      ChoiceItem(
        'status',
        t('Status', 'Statut'),
        initial: file.student.opt('status') ?? 'active',
        options: {
          for (final status in {'active', 'inactive', 'archived', ?file.student.opt('status')})
            status: PersonStatus.name(status, t),
        },
      ),
      NoteItem(
        t(
          'This does not remove the student from their class. To do that, end the placement under Class and subjects.',
          'L’élève reste dans sa classe. Pour l’en retirer, terminez l’inscription dans Classe et matières.',
        ),
        when: (v) => v['status'] != 'active' && file.enrollmentId != null,
      ),
    ],
    onSubmit: (values) => context.session.run(
      'update-student-status',
      {'studentId': file.id, 'status': values['status']},
      touches: const ['students'],
    ),
  );
}

class GuardianLinkForm extends StatelessWidget {
  const GuardianLinkForm(this.bench, this.file, {super.key});
  final Bench bench;
  final StudentFile file;

  @override
  Widget build(BuildContext context) => FormRead<Json>(
    bench,
    load: () => file.work.client.runQuery('get-student-contacts', {'studentId': file.id}),
    builder: (context, data) {
      final t = context.t;
      final links = data.list('links');
      final link = links.where((l) => l.id == bench.subject).firstOrNull;
      final person = data.list('guardians').where((g) => g.id == link?['guardianId']).firstOrNull;
      final held = {for (final l in links) l.s('guardianId')};
      return FormPanel.on(
        bench,
        title: link == null
            ? t('Link a guardian', 'Lier un responsable')
            : t('Edit link', 'Modifier le lien'),
        subtitle: Text(person == null ? file.name : '${personName(person)} · ${file.name}'),
        submit: link == null ? t('Link', 'Lier') : t('Save', 'Enregistrer'),
        done: link == null ? t('Guardian linked.', 'Responsable lié.') : t('Saved.', 'Enregistré.'),
        allowUnchanged: link == null,
        items: [
          if (link == null) ...[
            PickItem(
              'guardianId',
              t('Guardian', 'Responsable'),
              placeholder: t('Name, phone or email', 'Nom, téléphone ou courriel'),
              search: (text) => findGuardians(file.work, text, without: held),
            ),
            if (file.work.scopes('PARENT_MANAGE').whereType<SchoolGrantScope>().isNotEmpty)
              ViewItem(
                (context, _) => PanelLink(
                  icon: Icons.person_add_alt,
                  label: t('Not in the list? Add them', 'Absent de la liste ? Ajoutez-le'),
                  detail: t(
                    'The new guardian will be linked to ${file.name}.',
                    'Le nouveau responsable sera lié à ${file.name}.',
                  ),
                  onTap: () => context.nav.open('/school/guardians', {'do': 'new', 'on': file.id}),
                ),
              ),
          ],
          ...linkItems(context, link ?? const {}, takenPriorities(links, link?.id)),
          if (link != null)
            ViewItem(
              (_, _) => EndLink(
                bench,
                link,
                guardian: person == null
                    ? t('This guardian', 'Ce responsable')
                    : personName(person),
                student: file.name,
              ),
            ),
        ],
        onSubmit: (values) => link == null
            ? context.session.run(
                'link-guardian-to-student',
                {
                  'id': 'gl-${values['guardianId']}-${file.id}',
                  'guardianId': values['guardianId'],
                  'studentId': file.id,
                  ...linkBody(values),
                },
                touches: const ['guardians', 'students', 'student-columns'],
              )
            : context.session.run(
                'update-guardian-student-link',
                {'guardianId': link['guardianId'], 'studentId': file.id, ...linkBody(values)},
                touches: const ['guardians', 'students', 'student-columns'],
              ),
      );
    },
  );
}

class YearProfileForm extends StatelessWidget {
  const YearProfileForm(this.bench, this.file, {super.key});
  final Bench bench;
  final StudentFile file;

  @override
  Widget build(BuildContext context) => FormRead<(Json?, List<Json>)>(
    bench,
    load: () => (yearProfile(file), context.book.placementStatuses()).wait,
    builder: (context, data) {
      final t = context.t;
      final (row, statuses) = data;
      return FormPanel.on(
        bench,
        title: t('This school year', 'Cette année scolaire'),
        subtitle: Text('${file.name} · ${file.work.year?.s('name') ?? ''}'),
        submit: t('Save', 'Enregistrer'),
        done: t('Saved.', 'Enregistré.'),
        items: [
          ChoiceItem(
            'placementStatusId',
            t('Placement status', 'Statut d’affectation'),
            initial: row?.opt('placementStatusId'),
            options: {null: '—', for (final s in statuses) s.id: s.s('name')},
          ),
          ChoiceItem(
            'isRepeating',
            t('Repeating the year', 'Redoublant'),
            initial: row?['isRepeating'],
            options: {
              null: t('Not known', 'Non renseigné'),
              true: t('Yes', 'Oui'),
              false: t('No', 'Non'),
            },
          ),
        ],
        onSubmit: (values) => context.session.run(
          'upsert-student-academic-year-profile',
          {
            'studentId': file.id,
            'academicYearId': file.work.yearId,
            'placementStatusId': values['placementStatusId'],
            'isRepeating': values['isRepeating'],
          },
          touches: const ['student-year', 'student-columns'],
        ),
      );
    },
  );
}

class HealthForm extends StatelessWidget {
  const HealthForm(this.bench, this.file, {super.key});
  final Bench bench;
  final StudentFile file;

  @override
  Widget build(BuildContext context) => FormRead<Json?>(
    bench,
    load: () => healthProfile(file),
    builder: (context, row) {
      final t = context.t;
      return FormPanel.on(
        bench,
        title: t('Health', 'Santé'),
        subtitle: Text(file.name),
        submit: t('Save', 'Enregistrer'),
        done: t('Saved.', 'Enregistré.'),
        allowUnchanged: false,
        items: [
          ChoiceItem(
            'bloodType',
            t('Blood type', 'Groupe sanguin'),
            initial: row?.opt('bloodType'),
            options: {
              null: t('Not known', 'Non renseigné'),
              for (final type in const ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'])
                type: type,
            },
          ),
          TextItem(
            'allergies',
            t('Allergies', 'Allergies'),
            initial: row?.s('allergies') ?? '',
            required: false,
            lines: 2,
          ),
          TextItem(
            'emergencyProtocols',
            t('What to do in an emergency', 'Que faire en cas d’urgence'),
            initial: row?.s('emergencyProtocols') ?? '',
            required: false,
            lines: 4,
          ),
        ],
        onSubmit: (values) => context.session.run(
          'upsert-student-health-profile',
          {
            'id': row?.id ?? 'shp-${file.id}',
            'studentId': file.id,
            'bloodType': values['bloodType'],
            'allergies': values.opt('allergies'),
            'emergencyProtocols': values.opt('emergencyProtocols'),
          },
          touches: const ['student-health', 'student-columns'],
        ),
      );
    },
  );
}

class NoteForm extends StatelessWidget {
  const NoteForm(this.bench, this.file, {super.key});
  final Bench bench;
  final StudentFile file;

  @override
  Widget build(BuildContext context) => FormRead<Json?>(
    bench,
    load: () async => bench.subject == null
        ? null
        : (await file.work.client.runQuery('get-student-notes-with-authors', {
            'studentId': file.id,
            'includeAuthors': false,
          })).list('notes').where((n) => n.id == bench.subject).firstOrNull,
    builder: (context, note) {
      final t = context.t;
      return FormPanel.on(
        bench,
        title: note == null
            ? t('Write a note', 'Écrire une observation')
            : t('Edit note', 'Modifier l’observation'),
        subtitle: Text(file.name),
        submit: t('Save note', 'Enregistrer'),
        done: t('Note saved.', 'Observation enregistrée.'),
        draft: 'note-${file.id}-${note?.id ?? 'new'}',
        allowUnchanged: note == null,
        items: [
          ChoiceItem(
            'category',
            t('About', 'Sujet'),
            initial: note?.opt('category') ?? 'behavior',
            options: {
              for (final key in const ['behavior', 'work', 'progress', 'encouragement'])
                key: noteCategory(key, t),
            },
          ),
          TextItem(
            'title',
            t('Title', 'Titre'),
            initial: note?.s('title') ?? '',
            required: false,
            max: 160,
          ),
          TextItem('body', t('Note', 'Observation'), initial: note?.s('body') ?? '', lines: 5),
          ChoiceItem(
            'visibility',
            t('Who can read it', 'Qui peut la lire'),
            initial: note?.opt('visibility') ?? 'staff',
            options: {
              for (final key in {
                'staff',
                'guardian_visible',
                if (file.work.isSchoolOwner || note?['visibility'] == 'admin_only') 'admin_only',
              })
                key: noteVisibility(key, t),
            },
          ),
        ],
        onSubmit: (values) {
          final body = {
            'title': values.opt('title'),
            'category': values['category'],
            'body': values.s('body'),
            'visibility': values['visibility'],
          };
          return note == null
              ? context.session.run(
                  'create-student-note',
                  {
                    'id': 'note-${file.id}-${values[PanelForm.identity]}',
                    'studentId': file.id,
                    ...body,
                  },
                  touches: const ['student-notes'],
                )
              : context.session.run(
                  'update-student-note',
                  {'noteId': note.id, ...body},
                  touches: const ['student-notes'],
                );
        },
      );
    },
  );
}

/// The photo a guardian sent, beside the one in use.
class PhotoReview extends StatelessWidget {
  const PhotoReview(this.bench, this.file, {super.key});
  final Bench bench;
  final StudentFile file;

  @override
  Widget build(BuildContext context) => FormRead<List<Json>>(
    bench,
    load: () => file.work.client.studentPhotoSubmissions.listAll({
      'studentId': file.id,
      'status': 'pending',
    }),
    builder: (context, pending) {
      final t = context.t;
      final sent = pending.firstOrNull;
      if (sent == null) {
        return Inspector(
          title: t('New photo', 'Nouvelle photo'),
          onClose: bench.endAction,
          child: Notice(
            t('Nothing is waiting for approval any more.', 'Plus rien n’attend une validation.'),
          ),
        );
      }
      return FormPanel.on(
        bench,
        title: t('New photo', 'Nouvelle photo'),
        subtitle: Text(file.name),
        submit: t('Confirm', 'Confirmer'),
        done: t('Decision saved.', 'Décision enregistrée.'),
        items: [
          ViewItem(
            (context, _) => Wrap(
              spacing: Gap.xl,
              runSpacing: Gap.md,
              children: [
                for (final (label, path) in [
                  (t('In use', 'Actuelle'), file.student.opt('photoUrl')),
                  (t('Sent', 'Envoyée'), '/core/files/${sent['attachmentId']}/content'),
                ])
                  Column(
                    children: [
                      Portrait({...file.student, 'photoUrl': path}, size: 168),
                      const SizedBox(height: 6),
                      Text(label, style: context.type.labelMedium),
                    ],
                  ),
              ],
            ),
          ),
          ChoiceItem(
            'decision',
            t('Decision', 'Décision'),
            initial: 'approve',
            options: {
              'approve': t('Use this photo', 'Utiliser cette photo'),
              'reject': t('Refuse it', 'La refuser'),
            },
          ),
          TextItem(
            'reason',
            t('Reason, sent to the guardian', 'Motif, envoyé au responsable'),
            when: (v) => v['decision'] == 'reject',
            lines: 2,
            max: 500,
          ),
        ],
        onSubmit: (values) => context.session.run(
          'review-student-photo',
          {
            'submissionId': sent.id,
            'expectedVersion': sent['version'],
            'decision': values['decision'],
            if (values['decision'] == 'reject') 'rejectionReason': values.s('reason'),
          },
          touches: const ['students'],
        ),
      );
    },
  );
}

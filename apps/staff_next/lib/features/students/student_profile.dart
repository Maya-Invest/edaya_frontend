import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/listing.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import '../shared/peeks.dart';
import '../shared/people.dart';
import 'columns.dart';
import 'student_file.dart';

class StudentProfile extends StatelessWidget {
  const StudentProfile(this.bench, this.file, {super.key});
  final Bench bench;
  final StudentFile file;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final student = file.student;
    final manages = file.can('STUDENT_MANAGE');
    String day(String key) => student.opt(key) == null ? '—' : lang.longDay(student.day(key));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (manages) ...[
          _PendingPhoto(bench, file),
          Wrap(
            spacing: Gap.sm,
            runSpacing: Gap.sm,
            children: [
              FilledButton.tonal(
                onPressed: () => bench.act('edit'),
                child: Text(t('Edit', 'Modifier')),
              ),
              OutlinedButton(
                onPressed: () => changePhoto(
                  context,
                  kind: 'student',
                  actor: file.id,
                  save: (path) => context.session.run(
                    'publish-student-photo',
                    {'studentId': file.id, 'attachmentId': Uri.parse(path).pathSegments[2]},
                    touches: const ['students'],
                  ),
                ),
                child: Text(
                  student.opt('photoUrl') == null
                      ? t('Add a photo', 'Ajouter une photo')
                      : t('Change photo', 'Changer la photo'),
                ),
              ),
              OutlinedButton(
                onPressed: () => bench.act('status'),
                child: Text(t('Change status', 'Changer le statut')),
              ),
              if (student.opt('identifier') != null)
                OutlinedButton(
                  onPressed: () => bench.act('identifier'),
                  child: Text(t('Correct the identifier', 'Corriger le matricule')),
                ),
            ],
          ),
          const SizedBox(height: Gap.lg),
        ],
        Facts([
          (t('Last name', 'Nom'), student.opt('lastName') ?? '—'),
          (t('First name', 'Prénom'), student.opt('firstName') ?? '—'),
          (t('Identifier', 'Matricule'), student.opt('identifier') ?? '—'),
          (t('National identifier', 'Matricule national'), student.opt('globalIdentifier') ?? '—'),
          (t('Gender', 'Sexe'), genderName(student.opt('gender'), t)),
          (t('Birth date', 'Date de naissance'), day('birthDate')),
          (t('Place of birth', 'Lieu de naissance'), student.opt('placeOfBirth') ?? '—'),
          (t('Nationality', 'Nationalité'), student.opt('nationality') ?? '—'),
          (t('Joined the school', 'Entrée dans l’école'), day('enrollmentDate')),
          if (student.opt('sourceFullName') case final name?)
            (t('Name as supplied', 'Nom complet fourni'), name),
          (
            t('App account', 'Compte'),
            student.opt('subjectId') == null ? t('Not linked', 'Non lié') : t('Linked', 'Lié'),
          ),
        ]),
        if (file.can('PARENT_READ')) _Guardians(bench, file),
        if (file.work.yearId != null) _Year(bench, file),
        if (file.can('STUDENT_HEALTH_READ')) _Health(bench, file),
        if (file.can('STUDENT_NOTE_READ')) _Notes(bench, file),
      ],
    );
  }
}

class _PendingPhoto extends StatelessWidget {
  const _PendingPhoto(this.bench, this.file);
  final Bench bench;
  final StudentFile file;

  @override
  Widget build(BuildContext context) => Reads<List<Json>>(
    topics: const ['students'],
    load: () => file.work.client.studentPhotoSubmissions.listAll({
      'studentId': file.id,
      'status': 'pending',
    }),
    waiting: const SizedBox.shrink(),
    failed: (_, _, _) => const SizedBox.shrink(),
    builder: (context, pending) => pending.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: Gap.lg),
            child: Notice(
              context.t(
                'A guardian sent a new photo. It is shown to nobody until you approve it.',
                'Un responsable a envoyé une nouvelle photo. Personne ne la voit avant votre accord.',
              ),
              tone: Tone.warn,
              action: TextButton(
                onPressed: () => bench.act('photo', on: pending.first.id),
                child: Text(context.t('Review', 'Vérifier')),
              ),
            ),
          ),
  );
}

class _Guardians extends StatelessWidget {
  const _Guardians(this.bench, this.file);
  final Bench bench;
  final StudentFile file;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final manages = file.can('PARENT_MANAGE');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          t('Guardians', 'Responsables'),
          trailing: !manages
              ? null
              : TextButton.icon(
                  onPressed: () => bench.act('guardian'),
                  icon: const Icon(Icons.add, size: 17),
                  label: Text(t('Link a guardian', 'Lier un responsable')),
                ),
        ),
        Reads<Json>(
          topics: const ['guardians'],
          load: () => file.work.client.runQuery('get-student-contacts', {'studentId': file.id}),
          builder: (context, data) {
            final people = {for (final g in data.list('guardians')) g.id: g};
            final links = data.list('links')
              ..sort((a, b) => (b.on('isPrimary') ? 1 : 0) - (a.on('isPrimary') ? 1 : 0));
            if (links.isEmpty) {
              return Notice(
                t(
                  'Nobody is linked. The school has no one to call, and no family sees this student.',
                  'Personne n’est lié. L’école n’a personne à appeler et aucune famille ne voit cet élève.',
                ),
                tone: Tone.warn,
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final link in links)
                  if (people[link['guardianId']] case final person?) ...[
                    PersonLink(
                      person,
                      kind: 'guardian',
                      detail: [
                        relationshipName(link.opt('relationship'), t),
                        ?person.opt('phone') ?? person.opt('email'),
                      ].join(' · '),
                      trailing: !manages
                          ? null
                          : TextButton(
                              onPressed: () => bench.act('guardian', on: link.id),
                              child: Text(t('Edit link', 'Modifier le lien')),
                            ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 54, bottom: Gap.sm),
                      child: LinkRights(link),
                    ),
                  ],
              ],
            );
          },
        ),
      ],
    );
  }
}

/// What one guardian may do for one student, in words.
class LinkRights extends StatelessWidget {
  const LinkRights(this.link, {super.key});
  final Json link;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final rights = [
      if (link.on('isPrimary')) t('Main contact', 'Contact principal'),
      if (link.on('isBillingContact')) t('Receives bills', 'Reçoit les factures'),
      if (link.on('legalGuardian')) t('Legal guardian', 'Responsable légal'),
      if (link.on('canPickup')) t('May pick up', 'Peut venir chercher'),
      if (link['receivesAcademicReports'] != false) t('Report cards', 'Bulletins'),
      if (link['receivesAttendanceAlerts'] != false) t('Attendance alerts', 'Alertes de présence'),
      if (link.n('emergencyContactPriority') case final order?)
        t('Emergency contact $order', 'Contact d’urgence $order'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(rights.join(' · '), style: context.type.bodySmall),
        if (link.opt('contactRestrictions') case final note?)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Notice(note, tone: Tone.warn),
          ),
        if (link.opt('notes') case final note?) Text(note, style: context.type.bodySmall),
      ],
    );
  }
}

class _Year extends StatelessWidget {
  const _Year(this.bench, this.file);
  final Bench bench;
  final StudentFile file;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final messenger = context;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          t('This school year', 'Cette année scolaire'),
          trailing: !file.can('STUDENT_MANAGE')
              ? null
              : TextButton(onPressed: () => bench.act('year'), child: Text(t('Edit', 'Modifier'))),
        ),
        Reads<(Json?, Map<String, String>)>(
          topics: const ['student-year', 'placement-statuses'],
          load: () async {
            final book = context.book;
            final (found, statuses) = await (
              yearProfile(file),
              book.placementStatuses().catchError((Object _) => <Json>[]),
            ).wait;
            return (found, namesOf(statuses));
          },
          builder: (context, data) {
            final (row, statuses) = data;
            if (row == null) {
              return Text(
                t('Nothing recorded for this year.', 'Rien n’est noté pour cette année.'),
                style: context.type.bodySmall,
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Facts([
                  (
                    t('Placement status', 'Statut d’affectation'),
                    statuses[row['placementStatusId']] ?? '—',
                  ),
                  (
                    t('Repeating the year', 'Redoublant'),
                    switch (row['isRepeating']) {
                      true => t('Yes', 'Oui'),
                      false => t('No', 'Non'),
                      _ => '—',
                    },
                  ),
                ]),
                if (file.can('STUDENT_MANAGE'))
                  TextButton(
                    onPressed: () async {
                      final sure = await confirm(
                        context,
                        title: t('Clear this year’s details?', 'Effacer les détails de l’année ?'),
                        detail: t(
                          'The placement status and repeating mark are removed for this year only.',
                          'Le statut d’affectation et le redoublement sont retirés pour cette année seulement.',
                        ),
                        action: t('Clear', 'Effacer'),
                        danger: true,
                      );
                      if (!sure || !messenger.mounted) return;
                      await runNow(
                        messenger,
                        () => messenger.session.run(
                          'remove-student-academic-year-profile',
                          {'id': row.id},
                          touches: const ['student-year', 'student-columns'],
                        ),
                        done: t('Cleared.', 'Effacé.'),
                      );
                    },
                    child: Text(t('Clear', 'Effacer')),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

Future<Json?> yearProfile(StudentFile file) async =>
    (await file.work.client.studentAcademicYearProfiles.listAll({
      'studentId': file.id,
      'academicYearId': file.work.yearId,
    })).firstOrNull;

Future<Json?> healthProfile(StudentFile file) async =>
    (await file.work.client.studentHealthProfiles.listAll({'studentId': file.id})).firstOrNull;

class _Health extends StatelessWidget {
  const _Health(this.bench, this.file);
  final Bench bench;
  final StudentFile file;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          t('Health', 'Santé'),
          trailing: !file.can('STUDENT_HEALTH_UPDATE')
              ? null
              : TextButton(
                  onPressed: () => bench.act('health'),
                  child: Text(t('Edit', 'Modifier')),
                ),
        ),
        Reads<Json?>(
          topics: const ['student-health'],
          load: () => healthProfile(file),
          builder: (context, row) => row == null
              ? Text(t('Nothing recorded.', 'Rien n’est noté.'), style: context.type.bodySmall)
              : Facts([
                  (t('Blood type', 'Groupe sanguin'), row.opt('bloodType') ?? '—'),
                  (t('Allergies', 'Allergies'), row.opt('allergies') ?? '—'),
                  (t('In an emergency', 'En cas d’urgence'), row.opt('emergencyProtocols') ?? '—'),
                ]),
        ),
      ],
    );
  }
}

String noteCategory(String? key, String Function(String, String) t) => switch (key) {
  'behavior' => t('Behaviour', 'Comportement'),
  'work' => t('Work', 'Travail'),
  'progress' => t('Progress', 'Progrès'),
  'encouragement' => t('Encouragement', 'Encouragement'),
  _ => t('Note', 'Note'),
};

String noteVisibility(String? key, String Function(String, String) t) => switch (key) {
  'guardian_visible' => t('Guardians can read it', 'Visible par les responsables'),
  'admin_only' => t('Owner only', 'Propriétaire uniquement'),
  _ => t('Staff only', 'Personnel uniquement'),
};

class _Notes extends StatelessWidget {
  const _Notes(this.bench, this.file);
  final Bench bench;
  final StudentFile file;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final manages = file.can('STUDENT_NOTE_MANAGE');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          t('Notes', 'Observations'),
          trailing: !manages
              ? null
              : TextButton.icon(
                  onPressed: () => bench.act('note'),
                  icon: const Icon(Icons.add, size: 17),
                  label: Text(t('Write a note', 'Écrire une observation')),
                ),
        ),
        Reads<Json>(
          topics: const ['student-notes'],
          load: () => file.work.client.runQuery('get-student-notes-with-authors', {
            'studentId': file.id,
            'includeAuthors': file.work.can('STAFF_READ'),
          }),
          builder: (context, data) {
            final authors = namesOf(data.list('authors'));
            final notes = data.list('notes')
              ..sort((a, b) => b.s('createdAt').compareTo(a.s('createdAt')));
            if (notes.isEmpty) {
              return Text(t('No notes yet.', 'Aucune observation.'), style: context.type.bodySmall);
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final note in notes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: Gap.md),
                    child: Surface(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  note.opt('title') ?? noteCategory(note.opt('category'), t),
                                  style: context.type.titleSmall,
                                ),
                              ),
                              if (manages)
                                TextButton(
                                  onPressed: () => bench.act('note', on: note.id),
                                  child: Text(t('Edit', 'Modifier')),
                                ),
                            ],
                          ),
                          SelectableText(note.s('body')),
                          const SizedBox(height: 6),
                          Text(
                            [
                              if (note.opt('title') != null) noteCategory(note.opt('category'), t),
                              ?authors[note['authorStaffId']],
                              if (note.opt('createdAt') != null)
                                context.lang.date(note.day('createdAt')),
                              noteVisibility(note.opt('visibility'), t),
                            ].join(' · '),
                            style: context.type.labelSmall,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

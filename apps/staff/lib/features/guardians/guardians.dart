import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/scope.dart';
import '../shared/invitations.dart';
import '../shared/list_bench.dart';
import '../shared/lookups.dart';
import '../shared/peeks.dart';
import '../shared/people.dart';
import '../shared/people_forms.dart';
import '../students/student_profile.dart';

bool _manages(Workspace work) =>
    work.scopes('PARENT_MANAGE').whereType<SchoolGrantScope>().isNotEmpty;

const _touches = ['guardians', 'students', 'student-columns'];

/// The people who answer for the students.
class GuardiansPage extends StatefulWidget {
  const GuardiansPage({super.key});

  @override
  State<GuardiansPage> createState() => _GuardiansPageState();
}

class _GuardiansPageState extends State<GuardiansPage> with LevitStateMixin {
  late final _shown = own(LxVar<Set<String>>(savedColumns('guardians') ?? const {}));

  static Future<ListPage> _load(BuildContext context, ListQuery query) async {
    final book = context.book;
    final data = await context.work.client.runGetQuery('/core/directory/guardians', {
      'q': query.text.isEmpty ? null : query.text,
      'sort': query.sort,
      'sortDir': query.descending ? 'desc' : null,
      'offset': query.offset,
      'limit': pageSize,
    });
    var classes = const <String, String>{};
    try {
      classes = namesOf(await book.classes());
    } catch (_) {
      // Class names are a convenience.
    }
    final students = {for (final s in data.list('studentsRaw')) s.id: s};
    final placed = {
      for (final e in data.list('enrollmentsRaw'))
        if (e['status'] != 'closed') e['studentId']: classes[e['classGroupId']],
    };
    final links = <String, List<Json>>{};
    for (final link in data.list('linksRaw')) {
      (links[link.s('guardianId')] ??= []).add(link);
    }
    final rows = [
      for (final g in data.list('guardiansRaw'))
        {
          ...g,
          'links': links[g.id] ?? const <Json>[],
          'children': [
            for (final link in links[g.id] ?? const <Json>[])
              if (students[link['studentId']] case final s?)
                [personName(s), ?placed[s.id]].join(' · '),
          ].join(', '),
          'relation': links[g.id]?.firstOrNull?.opt('relationship'),
        },
    ];
    final total = data.i('total');
    return ListPage(
      rows,
      offset: query.offset,
      total: total,
      more: rows.isNotEmpty && query.offset + rows.length < total,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final manages = _manages(context.work);
    final optional = {
      'identifier': t('Identifier', 'Matricule'),
      'email': t('Email', 'Courriel'),
      'alternativePhone': t('Other phone', 'Autre téléphone'),
      'occupation': t('Occupation', 'Profession'),
      'sourceFullName': t('Supplied full name', 'Nom complet fourni'),
      'account': t('Account', 'Compte'),
    };
    String text(Json row, String key) => key == 'account'
        ? (row.opt('subjectId') == null ? t('Not linked', 'Non lié') : t('Linked', 'Lié'))
        : row.opt(key) ?? '—';
    return LWatch(() {
      final shown = _shown();
      return ListBench(
        base: '/school/guardians',
        title: t('Guardians', 'Responsables'),
        byPath: true,
        panelWidth: 520,
        topics: const ['guardians'],
        load: (query) => _load(context, query),
        search: t('Name, phone or email', 'Nom, téléphone ou courriel'),
        labelOf: (row) => '${personName(row)}, ${_childrenOf(row, t)}',
        emptyTitle: t('No guardian yet', 'Aucun responsable pour le moment'),
        emptyIcon: Icons.family_restroom_outlined,
        actions: (context, bench, _) => [
          if (manages)
            FilledButton.icon(
              onPressed: bench.create,
              icon: const Icon(Icons.add, size: 18),
              label: Text(t('Add a guardian', 'Ajouter un responsable')),
            ),
        ],
        filters: (context, bench) => [
          ColumnPicker(
            options: optional,
            shown: shown,
            onChanged: (keys) {
              _shown.value = keys;
              saveColumns('guardians', keys);
            },
          ),
        ],
        leading: (context, row) => Portrait(row),
        columns: [
          Col(
            label: t('Guardian', 'Responsable'),
            flex: 3,
            sort: 'name',
            cell: (_, row) => TwoLine(personName(row), relationshipName(row.opt('relation'), t)),
            // Two guardians may share a name. Their children tell them apart.
            narrow: (below: 640, cell: (_, row) => TwoLine(personName(row), _childrenOf(row, t))),
          ),
          Col(
            label: t('Children', 'Enfants'),
            flex: 3,
            from: 640,
            sort: 'students',
            cell: (_, row) => Cell(_childrenOf(row, t)),
          ),
          Col(
            label: t('Phone', 'Téléphone'),
            width: 160,
            from: 480,
            sort: 'phone',
            cell: (_, row) => Cell(row.opt('phone') ?? row.opt('email') ?? '—'),
          ),
          for (final key in shown)
            if (optional[key] case final label?)
              Col(label: label, flex: 2, from: 900, cell: (_, row) => Cell(text(row, key))),
        ],
        csvName: 'guardians',
        csv: [
          (t('Last name', 'Nom'), (r) => r['lastName']),
          (t('First name', 'Prénom'), (r) => r['firstName']),
          (t('Phone', 'Téléphone'), (r) => r['phone']),
          (t('Email', 'Courriel'), (r) => r['email']),
          (t('Children', 'Enfants'), (r) => r['children']),
          for (final key in shown)
            if (optional[key] case final label? when key != 'email') (label, (r) => text(r, key)),
        ],
        panel: (context, bench, id, row) {
          if (id == null) {
            return bench.action == 'new' && manages ? _NewGuardian(bench) : null;
          }
          return Reads<Json>(
            key: ValueKey(id),
            topics: const ['guardians'],
            load: () => context.work.client.runQuery('get-guardian-profile', {'guardianId': id}),
            waiting: Inspector(title: '', onClose: bench.close, child: const LoadingState()),
            failed: (context, error, retry) => ReadFailure(bench, error, retry),
            builder: (context, data) {
              final person = data.obj('guardian');
              if (person.isEmpty) return MissingRecord(bench);
              return switch (bench.action) {
                    'edit' when manages => _guardianForm(context, bench, person: person),
                    'identifier' when manages => identifierForm(
                      context,
                      bench,
                      group: 'guardians',
                      row: person,
                      touches: _touches,
                    ),
                    'link' => _ChildLink(bench, person, data.list('links')),
                    'invite' when invites(context.work) => InviteForm(
                      bench: bench,
                      kind: 'guardian',
                      row: person,
                    ),
                    _ => null,
                  } ??
                  _Guardian(bench, person, data.list('links'));
            },
          );
        },
      );
    });
  }
}

String _childrenOf(Json row, Translate t) {
  final children = row.s('children');
  return children.isEmpty ? t('None linked', 'Aucun lien') : children;
}

class _Guardian extends StatelessWidget {
  const _Guardian(this.bench, this.person, this.links);
  final Bench bench;
  final Json person;
  final List<Json> links;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final work = context.work;
    final manages = _manages(work);
    String yes(String key) => person[key] == false ? t('Off', 'Non') : t('On', 'Oui');
    return Inspector(
      cards: true,
      title: personName(person),
      leading: Portrait(person, size: 48),
      subtitle: person.opt('occupation') == null ? null : Text(person.s('occupation')),
      status: [
        if (person['hasAccess'] == false)
          StatusPill(t('Access closed', 'Accès fermé'), tone: Tone.warn),
      ],
      onClose: bench.close,
      actions: [
        if (manages) ...[
          FilledButton.tonal(
            onPressed: () => bench.act('edit'),
            child: Text(t('Edit', 'Modifier')),
          ),
          Popover(
            width: 240,
            anchor: (context, toggle, _) =>
                OutlinedButton(onPressed: toggle, child: Text(t('More', 'Plus'))),
            content: (_, close) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PopoverOption(
                  label: t('Change photo', 'Changer la photo'),
                  onTap: () {
                    close();
                    changePhoto(
                      context,
                      kind: 'guardian',
                      actor: person.id,
                      save: (path) => context.session.run('update-guardian-profile', {
                        'guardianId': person.id,
                        'photoUrl': path,
                      }, touches: _touches),
                    );
                  },
                ),
                if (person.opt('identifier') != null)
                  PopoverOption(
                    label: t('Correct the identifier', 'Corriger le matricule'),
                    onTap: () {
                      close();
                      bench.act('identifier');
                    },
                  ),
                PopoverOption(
                  label: t('Remove', 'Supprimer'),
                  onTap: () {
                    close();
                    _remove(context);
                  },
                ),
              ],
            ),
          ),
        ],
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionCard(t('Contact', 'Coordonnées'), children: [Contacts(person)]),
          SectionCard(
            t('Children at the school', 'Enfants à l’école'),
            trailing: !work.can('PARENT_MANAGE')
                ? null
                : TextButton.icon(
                    onPressed: () => bench.act('link'),
                    icon: const Icon(Icons.add, size: 17),
                    label: Text(t('Link a student', 'Lier un élève')),
                  ),
            children: [
              Reads<(Map<String, Json>, Map<String, String>)>(
                key: ValueKey(links.map((l) => l.id).join()),
                topics: const ['students', 'enrollments'],
                load: () async {
                  final book = context.book;
                  final found = await studentsOf(work, [for (final l in links) l.s('studentId')]);
                  var classes = const <String, String>{};
                  try {
                    classes = namesOf(await book.classes());
                  } catch (_) {
                    // Shown without the class.
                  }
                  return (found, classes);
                },
                builder: (context, data) {
                  final (students, classes) = data;
                  if (links.isEmpty) {
                    return Notice(
                      t(
                        'Linked to no student, so this person sees nothing in the app.',
                        'Lié à aucun élève : cette personne ne voit rien dans l’application.',
                      ),
                      tone: Tone.warn,
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Ruled(gap: 4, [
                        for (final link in links)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (students[link['studentId']] case final student?)
                                PersonLink(
                                  student,
                                  kind: 'student',
                                  detail: [
                                    relationshipName(link.opt('relationship'), t),
                                    classes[student['classId']] ?? t('no class', 'sans classe'),
                                  ].join(' · '),
                                  trailing:
                                      !work.forStudent(
                                        'PARENT_MANAGE',
                                        student.id,
                                        student.opt('classId'),
                                      )
                                      ? null
                                      : TextButton(
                                          onPressed: () => bench.act('link', on: link.id),
                                          child: Text(t('Edit link', 'Modifier le lien')),
                                        ),
                                )
                              else
                                Text(
                                  t('A student you cannot open', 'Un élève hors de votre accès'),
                                ),
                              Padding(
                                padding: const EdgeInsets.only(left: 46, bottom: Gap.sm),
                                child: LinkRights(link),
                              ),
                            ],
                          ),
                      ]),
                    ],
                  );
                },
              ),
            ],
          ),
          SectionCard(
            t('Details', 'Détails'),
            children: [
              Facts([
                (t('Identifier', 'Matricule'), person.opt('identifier') ?? '—'),
                (t('Name as supplied', 'Nom complet fourni'), person.opt('sourceFullName') ?? '—'),
                (
                  t('Email notifications', 'Notifications par courriel'),
                  yes('emailNotificationsEnabled'),
                ),
                (
                  t('App notifications', 'Notifications de l’application'),
                  yes('pushNotificationsEnabled'),
                ),
              ]),
            ],
          ),
          AccountAccess(bench: bench, kind: 'guardian', row: person),
        ],
      ),
    );
  }

  Future<void> _remove(BuildContext context) async {
    final t = context.t;
    final sure = await confirm(
      context,
      title: t('Remove ${personName(person)}?', 'Supprimer ${personName(person)} ?'),
      detail: t(
        'Their links to students and their access to this school end. This cannot be undone.',
        'Ses liens avec les élèves et son accès à l’école prennent fin. C’est irréversible.',
      ),
      action: t('Remove', 'Supprimer'),
      danger: true,
    );
    if (!sure || !context.mounted) return;
    final session = context.session;
    final gone = await runNow(context, () async {
      // The server keeps a guardian who is still linked to a student.
      final held = await session.desk.client.guardianLinks.listAll({'guardianId': person.id});
      for (final link in held) {
        await EndLink.send(session, link);
      }
      await session.run('remove-guardian', {'guardianId': person.id}, touches: _touches);
    }, done: t('Guardian removed.', 'Responsable supprimé.'));
    if (gone) bench.close();
  }
}

/// A new guardian, linked at once to the student they were opened from.
class _NewGuardian extends StatelessWidget {
  const _NewGuardian(this.bench);
  final Bench bench;

  @override
  Widget build(BuildContext context) => FormRead<(Json, Set<int>)?>(
    bench,
    load: () async {
      final id = bench.subject;
      if (id == null) return null;
      final work = context.work;
      final (student, contacts) = await (
        work.client.students.get(id),
        work.client.runQuery('get-student-contacts', {'studentId': id}),
      ).wait;
      return (student, takenPriorities(contacts.list('links'), null));
    },
    builder: (context, child) =>
        _guardianForm(context, bench, student: child?.$1, taken: child?.$2 ?? const {}),
  );
}

Widget _guardianForm(
  BuildContext context,
  Bench bench, {
  Json? person,
  Json? student,
  Set<int> taken = const {},
}) {
  final t = context.t;
  final work = context.work;
  final session = context.session;
  final row = person ?? const <String, dynamic>{};
  final mayInvite = person == null && invites(work);
  return FormPanel.on(
    bench,
    title: person == null
        ? t('Add a guardian', 'Ajouter un responsable')
        : t('Edit ${personName(person)}', 'Modifier ${personName(person)}'),
    subtitle: student == null
        ? null
        : Text(t('Linked to ${personName(student)}', 'Lié à ${personName(student)}')),
    submit: person == null ? t('Add guardian', 'Ajouter') : t('Save', 'Enregistrer'),
    done: person == null ? t('Guardian added.', 'Responsable ajouté.') : t('Saved.', 'Enregistré.'),
    draft: 'guardian-${person?.id ?? student?.id ?? 'new'}',
    allowUnchanged: person == null,
    onDone: student == null ? null : () => context.nav.open(recordPath('student', student.id)),
    items: [
      PairItem(
        TextItem('lastName', t('Last name', 'Nom'), initial: row.s('lastName'), max: 100),
        TextItem('firstName', t('First name', 'Prénom'), initial: row.s('firstName'), max: 100),
      ),
      PairItem(
        TextItem(
          'phone',
          t('Phone', 'Téléphone'),
          initial: row.s('phone'),
          required: false,
          kind: TextInputType.phone,
          hint: '+225 07 00 00 00 00',
        ),
        TextItem(
          'alternativePhone',
          t('Other phone', 'Autre téléphone'),
          initial: row.s('alternativePhone'),
          required: false,
          kind: TextInputType.phone,
        ),
      ),
      TextItem(
        'email',
        t('Email address', 'Adresse courriel'),
        initial: row.s('email'),
        required: false,
        kind: TextInputType.emailAddress,
        check: checkEmail(t),
      ),
      TextItem(
        'occupation',
        t('Occupation', 'Profession'),
        initial: row.s('occupation'),
        required: false,
      ),
      if (person == null)
        TextItem(
          'identifier',
          t('Identifier', 'Matricule'),
          required: false,
          check: checkIdentifier(t),
          help: t('Leave empty to get the next one.', 'Laissez vide pour obtenir le suivant.'),
        ),
      ToggleItem(
        'emailNotificationsEnabled',
        t('Send emails', 'Envoyer des courriels'),
        initial: row['emailNotificationsEnabled'] != false,
      ),
      ToggleItem(
        'pushNotificationsEnabled',
        t('Send app notifications', 'Envoyer des notifications'),
        initial: row['pushNotificationsEnabled'] != false,
      ),
      ToggleItem(
        'hasAccess',
        t('May use the app for this school', 'Peut utiliser l’application pour cette école'),
        initial: row['hasAccess'] != false,
      ),
      if (mayInvite)
        ToggleItem(
          'invite',
          t('Email an invitation now', 'Envoyer une invitation maintenant'),
          initial: true,
          when: (v) => v.opt('email') != null && v['hasAccess'] == true,
        ),
      if (student != null) ...[
        HeadItem(t('Link with ${personName(student)}', 'Lien avec ${personName(student)}')),
        ...linkItems(context, const {}, taken),
      ],
    ],
    onSubmit: (values) async {
      final body = {
        for (final key in const ['lastName', 'firstName']) key: values.s(key),
        for (final key in const ['phone', 'alternativePhone', 'email', 'occupation'])
          key: values.opt(key),
        for (final key in const [
          'emailNotificationsEnabled',
          'pushNotificationsEnabled',
          'hasAccess',
        ])
          key: values[key] == true,
      };
      if (person != null) {
        await session.run('update-guardian-profile', {
          'guardianId': person.id,
          ...body,
        }, touches: _touches);
        return;
      }
      final id = values.s(PanelForm.identity);
      bench.opensNext(id);
      await session.once('guardian-$id', () async {
        await session.run('register-guardian', {
          'id': id,
          'schoolId': work.schoolId,
          'smsNotificationsEnabled': false,
          'identifier': ?values.opt('identifier')?.toUpperCase(),
          ...body,
        }, touches: _touches);
      });
      final problems = <String>[];
      if (student != null) {
        try {
          await session.once('link-$id', () async {
            await session.run('link-guardian-to-student', {
              'id': 'gl-$id-${student.id}',
              'guardianId': id,
              'studentId': student.id,
              ...linkBody(values),
            }, touches: _touches);
          });
        } catch (error) {
          problems.add(
            t(
              'They were added but not linked to ${personName(student)} yet. ${describeError(error, t)}',
              'La personne est ajoutée mais pas encore liée à ${personName(student)}. ${describeError(error, t)}',
            ),
          );
        }
      }
      if (mayInvite && values['invite'] == true && values.opt('email') != null) {
        try {
          await session.once('invite-$id', () async {
            await session.run(
              'send-account-invitation',
              {
                'kind': 'guardian',
                'targetId': id,
                'locale': work.school.opt('defaultLocale') ?? 'fr',
                'contactChannel': 'email',
                'contactValue': values.s('email'),
              },
              touches: const ['invitations'],
            );
          });
        } catch (error) {
          problems.add(
            t(
              'They were added but the invitation was not sent. ${describeError(error, t)}',
              'La personne est ajoutée mais l’invitation n’est pas partie. ${describeError(error, t)}',
            ),
          );
        }
      }
      if (problems.isNotEmpty) {
        throw Refusal(
          '${problems.join(' ')} ${t('Send again to finish.', 'Envoyez à nouveau pour terminer.')}',
        );
      }
    },
  );
}

/// The link seen from the guardian. The rights are the same as on the
/// student's own file.
class _ChildLink extends StatelessWidget {
  const _ChildLink(this.bench, this.person, this.links);
  final Bench bench;
  final Json person;
  final List<Json> links;

  @override
  Widget build(BuildContext context) {
    final work = context.work;
    final link = links.where((l) => l.id == bench.subject).firstOrNull;
    return FormRead<Set<int>>(
      bench,
      load: () async => link == null
          ? const {}
          : takenPriorities(
              await work.client.guardianLinks.listAll({'studentId': link['studentId']}),
              link.id,
            ),
      builder: (context, taken) {
        final t = context.t;
        final held = {for (final l in links) l['studentId']};
        return FormPanel.on(
          bench,
          title: link == null
              ? t('Link a student', 'Lier un élève')
              : t('Edit link', 'Modifier le lien'),
          subtitle: Text(personName(person)),
          submit: link == null ? t('Link', 'Lier') : t('Save', 'Enregistrer'),
          done: link == null ? t('Student linked.', 'Élève lié.') : t('Saved.', 'Enregistré.'),
          allowUnchanged: link == null,
          items: [
            if (link == null)
              PickItem(
                'studentId',
                t('Student', 'Élève'),
                placeholder: t('Name or identifier', 'Nom ou matricule'),
                search: (text) => findStudents(
                  work,
                  text,
                  where: (row) =>
                      !held.contains(row.id) &&
                      work.forStudent('PARENT_MANAGE', row.id, row.opt('classId')),
                ),
              ),
            ...linkItems(context, link ?? const {}, taken),
            if (link != null)
              ViewItem(
                (_, _) => EndLink(
                  bench,
                  link,
                  guardian: personName(person),
                  student: t('this student', 'cet élève'),
                ),
              ),
          ],
          onSubmit: (values) async {
            final session = context.session;
            final student = link?.s('studentId') ?? values.s('studentId');
            final order = values['emergencyContactPriority'];
            if (link == null && order != null) {
              final others = await work.client.guardianLinks.listAll({'studentId': student});
              if (takenPriorities(others, null).contains(order)) {
                throw Refusal(
                  t(
                    'Another guardian already is emergency contact $order for this student.',
                    'Un autre responsable est déjà le contact d’urgence $order de cet élève.',
                  ),
                );
              }
            }
            await session.run(
              link == null ? 'link-guardian-to-student' : 'update-guardian-student-link',
              {
                if (link == null) 'id': 'gl-${person.id}-$student',
                'guardianId': person.id,
                'studentId': student,
                ...linkBody(values),
              },
              touches: _touches,
            );
          },
        );
      },
    );
  }
}

import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/permission_names.dart';
import '../../core/scope.dart';
import '../shared/invitations.dart';
import '../shared/list_bench.dart';
import '../shared/lookups.dart';
import '../shared/peeks.dart';
import '../shared/people.dart';
import '../shared/people_forms.dart';
import 'access.dart';
import 'staff_rights.dart';

const _roles = [
  'directeur',
  'deputy_director',
  'studies_director',
  'educateur',
  'cpe',
  'secretary',
  'accountant',
  'it_admin',
];

bool _school(Workspace work, String permission) =>
    work.scopes(permission).whereType<SchoolGrantScope>().isNotEmpty;

/// Adds to a staff member what the directory sends beside the list: classes
/// they answer for, and whether they own the school.
Json staffMember(Json row, Json source) {
  final groups = {
    for (final g in source.list(source.containsKey('groups') ? 'groups' : 'classGroups')) g.id: g,
  };
  final held = [
    for (final a in source.list('assignments'))
      if (a['staffId'] == row['id']) a,
  ];
  final classes = {
    for (final a in held) ?a.opt('classGroupId'),
    for (final g in groups.values)
      if (g['homeroomStaffId'] == row['id']) g.id,
  };
  final owner = row.opt('subjectId') != null && row['subjectId'] == source['ownerSubjectId'];
  return {
    ...row,
    'owner': owner,
    'role': owner ? 'owner' : row.opt('profileRole') ?? 'staff',
    'classIds': classes.toList(),
    'classes': [for (final id in classes) groups[id]?.opt('name') ?? '…'].join(', '),
    'responsibilities': {for (final a in held) ?a.opt('responsibility')}.join(', '),
  };
}

class StaffPage extends StatefulWidget {
  const StaffPage({super.key});

  @override
  State<StaffPage> createState() => _StaffPageState();
}

class _StaffPageState extends State<StaffPage> with LevitStateMixin {
  late final _shown = own(LxVar<Set<String>>(savedColumns('staff') ?? const {}));

  Future<ListPage> _load(BuildContext context, ListQuery query, bool audit) async {
    final work = context.work;
    final t = context.lang.t;
    final data = await work.client.getStaffDirectory({
      'q': query.text.isEmpty ? null : query.text,
      'sort': query.sort,
      'sortDir': query.descending ? 'desc' : null,
      'offset': query.offset,
      'limit': pageSize,
    });
    final people = [for (final row in data.list('staff')) staffMember(row, data)];
    if (audit && work.yearId != null && people.isNotEmpty && _shown.value.contains('rights')) {
      final rights = await work.client.staffManualPermissionAssignments.listAll({
        'staffId': {
          r'$in': [for (final p in people) p.id],
        },
        'academicYearId': work.yearId,
      });
      for (final person in people) {
        person['rights'] = [
          for (final row in rights)
            if (row['staffId'] == person['id'] && row['status'] == 'active')
              permissionName(row.s('permission'), t),
        ].join(', ');
      }
    }
    final total = data.i('total');
    return ListPage(
      people,
      offset: query.offset,
      total: total,
      more: people.isNotEmpty && query.offset + people.length < total,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final work = context.work;
    final manages = _school(work, 'STAFF_MANAGE');
    final audit = _school(work, 'ACCESS_CONTROL_READ');
    final optional = {
      'identifier': t('Identifier', 'Matricule'),
      'phone': t('Phone', 'Téléphone'),
      'email': t('Email', 'Courriel'),
      'account': t('Account', 'Compte'),
      'responsibilities': t('Responsibilities', 'Responsabilités'),
      if (audit && work.yearId != null) 'rights': t('Single rights', 'Droits individuels'),
    };
    String text(Json row, String key) => key == 'account'
        ? (row.opt('subjectId') == null ? t('Not linked', 'Non lié') : t('Linked', 'Lié'))
        : row.opt(key) ?? '—';
    return LWatch(() {
      final shown = _shown();
      return ListBench(
        base: '/school/staff',
        title: t('Staff', 'Personnel'),
        byPath: true,
        panelWidth: 640,
        topics: const ['staff', 'classes', 'access'],
        load: (query) => _load(context, query, audit),
        search: t('Name, identifier, phone or email', 'Nom, matricule, téléphone ou courriel'),
        labelOf: personName,
        emptyTitle: t('No staff member yet', 'Aucun membre du personnel pour le moment'),
        emptyIcon: Icons.badge_outlined,
        actions: (context, bench, _) => [
          if (audit)
            OutlinedButton(
              onPressed: () => context.nav.open('/configuration/permission-profiles'),
              child: Text(t('Access profiles', 'Profils d’accès')),
            ),
          if (manages)
            FilledButton.icon(
              onPressed: bench.create,
              icon: const Icon(Icons.add, size: 18),
              label: Text(t('Add someone', 'Ajouter une personne')),
            ),
        ],
        filters: (context, bench) => [
          ColumnPicker(
            options: optional,
            shown: shown,
            onChanged: (keys) {
              final needs = keys.contains('rights') && !shown.contains('rights');
              _shown.value = keys;
              saveColumns('staff', keys);
              if (needs) bench.refresh();
            },
          ),
        ],
        leading: (context, row) => Portrait(row),
        columns: [
          Col(
            label: t('Name', 'Nom'),
            flex: 3,
            sort: 'name',
            cell: (_, row) => TwoLine(personName(row), roleName(row.opt('role'), t)),
          ),
          Col(
            label: t('Classes', 'Classes'),
            flex: 2,
            from: 520,
            sort: 'classes',
            cell: (_, row) => Cell(row.opt('classes') ?? '—'),
          ),
          Col(
            label: t('Status', 'Statut'),
            width: 120,
            from: 640,
            cell: (_, row) => PersonStatus(lifeCycle(row) ?? 'active'),
          ),
          for (final key in shown)
            if (optional[key] case final label?)
              Col(label: label, flex: 2, from: 860, cell: (_, row) => Cell(text(row, key))),
        ],
        csvName: 'staff',
        csv: [
          (t('Last name', 'Nom'), (r) => r['lastName']),
          (t('First name', 'Prénom'), (r) => r['firstName']),
          (t('Job', 'Fonction'), (r) => roleName(r.opt('role'), t)),
          (t('Classes', 'Classes'), (r) => r['classes']),
          (t('Status', 'Statut'), (r) => lifeCycle(r)),
          for (final key in shown)
            if (optional[key] case final label?) (label, (r) => text(r, key)),
        ],
        panel: (context, bench, id, row) => id == null
            ? bench.action == 'new' && manages
                  ? _NewStaff(bench)
                  : null
            : _StaffRecord(bench, id, manages: manages, audit: audit),
      );
    });
  }
}

class _StaffRecord extends StatelessWidget {
  const _StaffRecord(this.bench, this.id, {required this.manages, required this.audit});
  final Bench bench;
  final String id;
  final bool manages, audit;

  @override
  Widget build(BuildContext context) {
    final work = context.work;
    return Reads<Json>(
      key: ValueKey(id),
      topics: const ['staff'],
      load: () async {
        final profile = (await work.client.getStaffProfile({
          'staffId': id,
          'schoolId': work.schoolId,
        })).obj('profile');
        final person = profile.obj('staff');
        if (person.isEmpty || person['accountKind'] == 'service') throw ApiError(404, null);
        return staffMember(person, profile);
      },
      waiting: Inspector(title: '', onClose: bench.close, child: const LoadingState()),
      failed: (context, error, retry) => ReadFailure(bench, error, retry),
      builder: (context, person) {
        final assigns = audit && _school(work, 'ACCESS_CONTROL_MANAGE') && work.yearId != null;
        return switch (bench.action) {
              'edit' when manages => _staffForm(context, bench, person),
              'identifier' when manages => identifierForm(
                context,
                bench,
                group: 'staff',
                row: person,
                touches: const ['staff'],
              ),
              'invite' when invites(work) => InviteForm(bench: bench, kind: 'staff', row: person),
              'defaults' || 'profile' || 'right' when assigns => RightsForm(bench, person),
              _ => null,
            } ??
            _file(context, person, assigns);
      },
    );
  }

  Widget _file(BuildContext context, Json person, bool assigns) {
    final t = context.t;
    final work = context.work;
    final active = person['isActive'] != false;
    // Nobody can lock themselves or the owner out.
    final fixed = person['owner'] == true || id == work.member.actor;
    final tabs = {
      '': t('Profile', 'Fiche'),
      if (audit && work.yearId != null) 'permissions': t('Rights', 'Droits'),
    };
    final tab = tabs.containsKey(bench.tab) ? bench.tab : '';
    return Inspector(
      cards: true,
      title: personName(person),
      leading: Portrait(person, size: 48),
      subtitle: Text(roleName(person.opt('role'), t)),
      status: [if (!active) const PersonStatus('inactive')],
      onClose: bench.close,
      tabs: tabs.length < 2 ? null : TabStrip(value: tab, tabs: tabs, onChanged: bench.show),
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
                      kind: 'staff',
                      actor: id,
                      save: (path) => context.session.run(
                        'update-staff-member-profile',
                        {'staffId': id, 'photoUrl': path},
                        touches: const ['staff'],
                      ),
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
                if (!fixed) ...[
                  PopoverOption(
                    label: active
                        ? t('Suspend access', 'Suspendre l’accès')
                        : t('Restore access', 'Rétablir l’accès'),
                    onTap: () {
                      close();
                      _toggle(context, person, active);
                    },
                  ),
                  PopoverOption(
                    label: t('Remove', 'Supprimer'),
                    onTap: () {
                      close();
                      _remove(context, person);
                    },
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
      child: tab == 'permissions'
          ? StaffRights(bench, person, assign: assigns)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionCard(t('Contact', 'Coordonnées'), children: [Contacts(person)]),
                SectionCard(
                  t('Details', 'Détails'),
                  children: [
                    Facts([
                      (t('Identifier', 'Matricule'), person.opt('identifier') ?? '—'),
                      (t('Classes', 'Classes'), person.opt('classes') ?? '—'),
                      if (person.opt('responsibilities') != null)
                        (t('Responsibilities', 'Responsabilités'), person.s('responsibilities')),
                    ]),
                  ],
                ),
                AccountAccess(bench: bench, kind: 'staff', row: person),
              ],
            ),
    );
  }

  Future<void> _toggle(BuildContext context, Json person, bool active) async {
    final t = context.t;
    if (active) {
      final sure = await confirm(
        context,
        title: t('Suspend ${personName(person)}?', 'Suspendre l’accès de ${personName(person)} ?'),
        detail: t(
          'They can no longer open the school. Their record and what they did are kept.',
          'Cette personne ne peut plus ouvrir l’école. Sa fiche et son travail sont conservés.',
        ),
        action: t('Suspend', 'Suspendre'),
        danger: true,
      );
      if (!sure || !context.mounted) return;
    }
    await runNow(
      context,
      () => context.session.run(
        'update-staff-member-status',
        {'staffId': id, 'isActive': !active},
        touches: const ['staff'],
      ),
      done: active
          ? t('Access suspended.', 'Accès suspendu.')
          : t('Access restored.', 'Accès rétabli.'),
    );
  }

  Future<void> _remove(BuildContext context, Json person) async {
    final t = context.t;
    final sure = await confirm(
      context,
      title: t('Remove ${personName(person)}?', 'Supprimer ${personName(person)} ?'),
      detail: t(
        'Their record and their rights in this school end. To keep the record, suspend the access instead.',
        'Sa fiche et ses droits dans l’école prennent fin. Pour garder la fiche, suspendez plutôt l’accès.',
      ),
      action: t('Remove', 'Supprimer'),
      danger: true,
    );
    if (!sure || !context.mounted) return;
    final gone = await runNow(
      context,
      () => context.session.run(
        'remove-staff-member',
        {'staffId': id},
        touches: const ['staff', 'access'],
      ),
      done: t('Removed.', 'Supprimé.'),
    );
    if (gone) bench.close();
  }
}

/// The jobs a school uses, or the usual ones when it has no list.
Future<Map<String, String>> _jobs(BuildContext context, String? held) async {
  final book = context.book;
  final t = context.lang.t;
  // A school that adds its first own title keeps the usual ones, except those
  // it has put aside.
  final titles = {..._roles};
  try {
    for (final role in await book.staffRoles()) {
      final key = _roles.contains(role['shortName']) ? role.s('shortName') : role.s('name');
      role['isActive'] == false ? titles.remove(key) : titles.add(key);
    }
  } catch (error) {
    if (!forbidden(error)) rethrow;
  }
  return {
    for (final key in {...titles, ?held}) key: roleName(key, t),
  };
}

List<FormItem> _personItems(BuildContext context, Json row, Map<String, String> jobs) {
  final t = context.t;
  return [
    PairItem(
      TextItem('lastName', t('Last name', 'Nom'), initial: row.s('lastName'), max: 100),
      TextItem('firstName', t('First name', 'Prénom'), initial: row.s('firstName'), max: 100),
    ),
    ChoiceItem(
      'profileRole',
      t('Job', 'Fonction'),
      initial:
          row.opt('profileRole') ??
          (row.isEmpty && jobs.containsKey('secretary')
              ? 'secretary'
              : jobs.containsKey('staff')
              ? 'staff'
              : jobs.keys.first),
      options: jobs,
      help: t(
        'The job title alone gives no right.',
        'La fonction ne donne à elle seule aucun droit.',
      ),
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
        'email',
        t('Email address', 'Adresse courriel'),
        initial: row.s('email'),
        required: false,
        kind: TextInputType.emailAddress,
        check: checkEmail(t),
      ),
    ),
    if (row.opt('identifier') == null)
      TextItem(
        'identifier',
        t('Identifier', 'Matricule'),
        required: false,
        check: checkIdentifier(t),
        help: t('Leave empty to get the next one.', 'Laissez vide pour obtenir le suivant.'),
      ),
  ];
}

Json _personBody(FormValues values) => {
  for (final key in const ['firstName', 'lastName']) key: values.s(key),
  for (final key in const ['email', 'phone']) key: values.opt(key),
  'identifier': ?values.opt('identifier')?.toUpperCase(),
};

Widget _staffForm(BuildContext context, Bench bench, Json person) => FormRead<Map<String, String>>(
  bench,
  load: () => _jobs(context, person.opt('profileRole') ?? 'staff'),
  builder: (context, jobs) {
    final t = context.t;
    final session = context.session;
    final mine = person.id == context.work.member.actor;
    return FormPanel.on(
      bench,
      title: t('Edit ${personName(person)}', 'Modifier ${personName(person)}'),
      submit: t('Save', 'Enregistrer'),
      done: t('Saved.', 'Enregistré.'),
      draft: 'staff-${person.id}',
      allowUnchanged: false,
      items: _personItems(context, person, jobs),
      onSubmit: (values) async {
        await session.run(
          'update-staff-member-profile',
          {
            'staffId': person.id,
            ..._personBody(values),
            if (values['profileRole'] != (person.opt('profileRole') ?? 'staff'))
              'profileRole': values['profileRole'],
          },
          touches: const ['staff'],
        );
        if (mine) await session.restore();
      },
    );
  },
);

/// A new member of staff, with their rights in the same step.
class _NewStaff extends StatelessWidget {
  const _NewStaff(this.bench);
  final Bench bench;

  @override
  Widget build(BuildContext context) {
    final work = context.work;
    final assigns =
        _school(work, 'ACCESS_CONTROL_READ') &&
        _school(work, 'ACCESS_CONTROL_MANAGE') &&
        work.yearId != null;
    return FormRead<(Map<String, String>, AccessCatalog?, ScopeLists?)>(
      bench,
      load: () async {
        if (!assigns) return (await _jobs(context, null), null, null);
        final (jobs, catalog, lists) = await (
          _jobs(context, null),
          AccessCatalog.load(work),
          ScopeLists.load(context),
        ).wait;
        return (jobs, catalog, lists);
      },
      builder: (context, data) {
        final t = context.t;
        final session = context.session;
        final (jobs, catalog, lists) = data;
        Limits limits(FormValues v) =>
            catalog!.limits(catalog.profile(v.opt('access'))?.strings('permissions') ?? const []);
        return FormPanel.on(
          bench,
          title: t('Add someone to the staff', 'Ajouter un membre du personnel'),
          submit: t('Add', 'Ajouter'),
          done: t('Staff member added.', 'Membre du personnel ajouté.'),
          draft: 'staff-new',
          items: [
            ..._personItems(context, const {}, jobs),
            if (catalog != null && catalog.profiles.isNotEmpty) ...[
              HeadItem(t('What they may do', 'Ce que cette personne peut faire')),
              PickItem.of(
                'access',
                t('Access profile', 'Profil d’accès'),
                required: false,
                help: t(
                  'Without one they can sign in but see nothing of the school.',
                  'Sans profil, la personne se connecte mais ne voit rien de l’école.',
                ),
                options: [
                  for (final p in catalog.profiles) Pick(p.id, p.s('name'), p.opt('description')),
                ],
              ),
              CustomItem(
                'scopes',
                t('Where it applies', 'Où il s’applique'),
                initial: const <String, ({Json scope, String label})>{},
                when: (v) => limits(v).grains.isNotEmpty,
                builder: (context, value, onChanged, values) => ScopeField(
                  limits: limits(values),
                  lists: lists!,
                  value: value is Scopes ? value : const {},
                  onChanged: onChanged,
                  students: (text) => findStudents(work, text),
                ),
              ),
            ],
            ToggleItem(
              'invite',
              t('Email an invitation now', 'Envoyer une invitation maintenant'),
              initial: true,
              when: (v) => v.opt('email') != null,
            ),
          ],
          onSubmit: (values) async {
            final id = values.s(PanelForm.identity);
            final access = values.opt('access');
            final (:grains, :classNeeded) = access == null
                ? (grains: const <String>[], classNeeded: false)
                : limits(values);
            final scopes = [
              for (final scope in scopesOf(values['scopes'] is Scopes ? values['scopes'] : null))
                if (grains.contains(grainOf(scope)) &&
                    (!classNeeded || grainOf(scope) != 'subject' || scope['classGroupId'] != null))
                  scope,
            ];
            if (grains.isNotEmpty && scopes.isEmpty) {
              throw Refusal(
                t('Choose where the profile applies.', 'Choisissez où le profil s’applique.'),
              );
            }
            await session.once(
              'staff-$id',
              () => session.run(
                'register-staff-member',
                {
                  'id': id,
                  'schoolId': work.schoolId,
                  'accountKind': 'human',
                  'isActive': true,
                  'serviceElevated': false,
                  'sendAccountInvitation': values['invite'] == true && values.opt('email') != null,
                  'profileRole': values['profileRole'],
                  ..._personBody(values),
                },
                touches: const ['staff', 'invitations'],
              ),
            );
            if (access != null) {
              try {
                await session.once(
                  'access-$id-$access',
                  () => session.run('apply-staff-permission-profile', {
                    'staffId': id,
                    'profileId': access,
                    'academicYearId': work.yearId,
                    'customScopes': scopes,
                    'useDefaultScopes': false,
                  }, touches: rightsTouches),
                );
              } catch (error) {
                throw Refusal(
                  t(
                    'They were added, but the profile was not given. ${describeError(error, t)} Send again to finish.',
                    'La personne est ajoutée, mais le profil n’est pas donné. ${describeError(error, t)} Envoyez à nouveau pour terminer.',
                  ),
                );
              }
            }
            if (!context.mounted) return;
            bench.opensNext(id);
          },
        );
      },
    );
  }
}

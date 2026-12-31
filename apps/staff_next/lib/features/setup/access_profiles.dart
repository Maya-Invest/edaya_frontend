import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/listing.dart';
import '../../core/permission_names.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import '../staff/access.dart';

class AccessProfilesPage extends StatelessWidget {
  const AccessProfilesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final work = context.work;
    final manages = work.can('ACCESS_CONTROL_MANAGE');
    AccessCatalog? catalogOf(Bench bench) => bench.page().lastValue?.extra as AccessCatalog?;
    return ListBench(
      base: '/configuration/permission-profiles',
      title: t('Access profiles', 'Profils d’accès'),
      description: t(
        'A profile is a set of rights. Give it to staff members from their record.',
        'Un profil est un ensemble de droits. Donnez-le au personnel depuis chaque fiche.',
      ),
      byPath: true,
      panelWidth: 560,
      topics: const ['access'],
      search: t('Name or description', 'Nom ou description'),
      load: (query) async {
        final (catalog, bindings) = await (
          AccessCatalog.load(work),
          work.client.staffPermissionProfileBindings.listAll({'schoolId': work.schoolId}),
        ).wait;
        final held = <String, Set<String>>{};
        for (final row in bindings) {
          (held[row.s('profileId')] ??= {}).add(row.s('staffId'));
        }
        return ListPage.all(
          [
            for (final p in catalog.profiles) {...p, 'people': held[p.id]?.length ?? 0},
          ],
          query,
          extra: catalog,
          search: (row) => [row['name'], row['description']],
        );
      },
      labelOf: (row) => row.s('name'),
      emptyTitle: t('No access profile yet', 'Aucun profil d’accès pour le moment'),
      emptyIcon: Icons.shield_outlined,
      actions: (context, bench, _) => [
        if (manages)
          FilledButton.icon(
            onPressed: bench.create,
            icon: const Icon(Icons.add, size: 18),
            label: Text(t('New profile', 'Nouveau profil')),
          ),
      ],
      columns: [
        Col(
          label: t('Profile', 'Profil'),
          flex: 4,
          cell: (_, row) => TwoLine(row.s('name'), row.opt('description')),
        ),
        Col(
          label: t('Rights', 'Droits'),
          width: 90,
          end: true,
          from: 420,
          cell: (_, row) => Cell('${row.strings('permissions').length}'),
        ),
        Col(
          label: t('People', 'Personnes'),
          width: 100,
          end: true,
          cell: (_, row) => Cell('${row['people']}'),
        ),
      ],
      csvName: 'permission-profiles',
      csv: [
        (t('Profile', 'Profil'), (r) => r['name']),
        (t('Rights', 'Droits'), (r) => r.strings('permissions').length),
        (t('People', 'Personnes'), (r) => r['people']),
      ],
      panel: (context, bench, id, row) {
        final catalog = catalogOf(bench);
        if (catalog == null) return null;
        if (id == null) {
          return bench.action == 'new' && manages ? _form(context, bench, catalog, null) : null;
        }
        if (row == null) return MissingRecord(bench);
        if (bench.action == 'edit' && manages) return _form(context, bench, catalog, row);
        final groups = <String, List<String>>{};
        for (final code in row.strings('permissions')) {
          (groups[permissionGroup(code)] ??= []).add(code);
        }
        return Inspector(
          cards: true,
          title: row.s('name'),
          subtitle: row.opt('description') == null ? null : Text(row.s('description')),
          onClose: bench.close,
          actions: [
            if (manages) ...[
              FilledButton.tonal(
                onPressed: () => bench.act('edit'),
                child: Text(t('Edit', 'Modifier')),
              ),
              TextButton(
                onPressed: () => _remove(context, bench, row),
                child: Text(t('Delete', 'Supprimer')),
              ),
            ],
          ],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionCard(
                t('Who has it', 'Qui l’a'),
                children: [
                  Text(switch (row.i('people')) {
                    0 => t('Nobody has this profile.', 'Personne n’a ce profil.'),
                    1 => t('One person has this profile.', 'Une personne a ce profil.'),
                    final n => t('$n people have this profile.', '$n personnes ont ce profil.'),
                  }),
                ],
              ),
              if (groups.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: Gap.md),
                  child: Notice(
                    t('This profile gives no right.', 'Ce profil ne donne aucun droit.'),
                  ),
                ),
              for (final e in groups.entries)
                SectionCard(
                  permissionGroupName(e.key, t),
                  children: [
                    Ruled(gap: 0, [
                      for (final code in e.value)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: TwoLine(
                            permissionName(code, t),
                            catalog.kinds(code).isEmpty
                                ? null
                                : t(
                                    'can be limited by ${catalog.kinds(code).map((k) => scopeKindName(k, t).toLowerCase()).join(', ')}',
                                    'peut être limité par ${catalog.kinds(code).map((k) => scopeKindName(k, t).toLowerCase()).join(', ')}',
                                  ),
                          ),
                        ),
                    ]),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _remove(BuildContext context, Bench bench, Json row) async {
    final t = context.t;
    final work = context.work;
    final session = context.session;
    final people = row.i('people');
    final sure = await confirm(
      context,
      title: t('Delete “${row.s('name')}”?', 'Supprimer « ${row.s('name')} » ?'),
      detail: people == 0
          ? t('Nobody has this profile.', 'Personne n’a ce profil.')
          : people == 1
          ? t(
              '1 person loses the rights that only this profile gives them, at once.',
              '1 personne perd immédiatement les droits que seul ce profil lui donne.',
            )
          : t(
              '$people people lose the rights that only this profile gives them, at once.',
              '$people personnes perdent immédiatement les droits que seul ce profil leur donne.',
            ),
      action: t('Delete', 'Supprimer'),
      danger: true,
    );
    if (!sure || !context.mounted) return;
    final gone = await runNow(context, () async {
      await work.client.staffPermissionProfiles.delete(id: row.id);
      session.touch(const ['access', 'staff']);
    }, done: t('Profile deleted.', 'Profil supprimé.'));
    if (gone) bench.close();
  }

  Widget _form(BuildContext context, Bench bench, AccessCatalog catalog, Json? row) {
    final t = context.t;
    final work = context.work;
    final session = context.session;
    // A right this server no longer lets schools give stays until unticked.
    final codes = {...catalog.assignable, ...?row?.strings('permissions')};
    final options = {
      for (final code
          in codes.toList()..sort(
            (a, b) => permissionGroupName(
              permissionGroup(a),
              t,
            ).compareTo(permissionGroupName(permissionGroup(b), t)),
          ))
        code: permissionName(code, t),
    };
    return FormPanel.on(
      bench,
      title: row == null
          ? t('New access profile', 'Nouveau profil d’accès')
          : t('Edit “${row.s('name')}”', 'Modifier « ${row.s('name')} »'),
      submit: row == null ? t('Create', 'Créer') : t('See what changes', 'Voir ce qui change'),
      done: row == null
          ? t('Profile created.', 'Profil créé.')
          : t('Profile saved.', 'Profil enregistré.'),
      allowUnchanged: row == null,
      items: [
        TextItem('name', t('Name', 'Nom'), initial: row?.s('name') ?? '', max: 100),
        TextItem(
          'shortName',
          t('Short name', 'Nom court'),
          initial: row?.s('shortName') ?? '',
          required: row != null,
          max: 32,
          help: row == null
              ? t('Leave empty to use the name.', 'Laissez vide pour reprendre le nom.')
              : null,
        ),
        TextItem(
          'description',
          t('Description', 'Description'),
          initial: row?.s('description') ?? '',
          required: false,
          lines: 2,
        ),
        CustomItem(
          'permissions',
          t('Rights', 'Droits'),
          initial: row?.strings('permissions') ?? const <String>[],
          help: t(
            'Where a right applies is chosen when the profile is given to someone.',
            'L’endroit où un droit s’applique se choisit en donnant le profil à quelqu’un.',
          ),
          builder: (context, value, onChanged, _) => Checklist(
            options: options,
            groupOf: (code) => permissionGroupName(permissionGroup(code), t),
            value: {...(value as List? ?? const []).cast<String>()},
            onChanged: (next) => onChanged(next.toList()),
          ),
        ),
      ],
      onSubmit: (values) async {
        final name = values.s('name');
        final body = <String, dynamic>{
          'id': row?.id ?? values.s(PanelForm.identity),
          'schoolId': work.schoolId,
          'name': name,
          'shortName': values.opt('shortName') ?? name.characters.take(32).toString().trim(),
          'description': values.opt('description'),
          'permissions': values['permissions'],
        };
        Future<void> save() =>
            session.run('configure-permission-profile', body, touches: const ['access', 'staff']);
        if (row == null) return save();
        await reviewed(
          context,
          preview: (extra) =>
              work.client.runCommand('configure-permission-profile', {...body, ...extra}),
          apply: save,
        );
      },
    );
  }
}

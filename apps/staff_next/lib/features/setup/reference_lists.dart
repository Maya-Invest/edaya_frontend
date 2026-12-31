import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/errors.dart' show Translate;
import '../../core/listing.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import '../shared/peeks.dart' show roleName;

bool holds(Workspace work, String permission) =>
    work.scopes(permission).whereType<SchoolGrantScope>().isNotEmpty;

/// The short lists other pages choose from. They all work the same way.
enum Reference {
  disciplines(
    '/configuration/other/academic-disciplines',
    'configure-academic-discipline',
    ['disciplines'],
    ('Academic disciplines', 'Disciplines'),
    ('New discipline', 'Nouvelle discipline'),
  ),
  placements(
    '/configuration/other/placement-statuses',
    'configure-placement-status',
    ['placement-statuses'],
    ('Placement statuses', 'Statuts d’affectation'),
    ('New status', 'Nouveau statut'),
  ),
  roles(
    '/configuration/other/staff-roles',
    'configure-staff-role',
    ['staff-roles', 'staff'],
    ('Job titles', 'Fonctions'),
    ('New job title', 'Nouvelle fonction'),
  ),
  categories(
    '/configuration/other/subject-categories',
    'configure-subject-category',
    ['subject-categories', 'subjects'],
    ('Subject categories', 'Catégories de matières'),
    ('New category', 'Nouvelle catégorie'),
  );

  const Reference(this.path, this.command, this.topics, this.title, this.add);
  final String path, command;
  final List<String> topics;
  final (String, String) title, add;

  EntityResource resource(Workspace work) => switch (this) {
    disciplines => work.client.academicDisciplines,
    placements => work.client.placementStatuses,
    roles => work.client.staffRoles,
    categories => work.client.subjectCategories,
  };

  bool manages(Workspace work) =>
      holds(work, 'ACADEMIC_CATALOG_MANAGE') || this == roles && holds(work, 'STAFF_MANAGE');

  String name(Json row, Translate t) => switch (this) {
    roles =>
      roleName(row.opt('shortName') ?? row.opt('name'), t) == row.opt('shortName')
          ? row.s('name')
          : roleName(row.opt('shortName') ?? row.opt('name'), t),
    categories => switch (row.s('name').trim()) {
      'Scientifique' || 'Science' => t('Science', 'Scientifique'),
      'Littéraire' || 'Literature' => t('Literature', 'Littéraire'),
      'Langues' || 'Languages' => t('Languages', 'Langues'),
      'Sciences humaines' || 'Humanities' => t('Humanities', 'Sciences humaines'),
      final other => other,
    },
    _ => row.s('name'),
  };
}

class ReferencePage extends StatelessWidget {
  const ReferencePage(this.kind, {super.key});
  final Reference kind;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final work = context.work;
    final manages = kind.manages(work);
    // Categories have no "in use" switch on the server.
    final switchable = kind != Reference.categories;
    return ListBench(
      base: kind.path,
      title: t(kind.title.$1, kind.title.$2),
      topics: kind.topics,
      search: t('Name', 'Nom'),
      load: (query) async => ListPage.all(
        await kind.resource(work).listAll({'schoolId': work.schoolId})
          ..sort((a, b) => plain(a.s('name')).compareTo(plain(b.s('name')))),
        query,
        search: (row) => [row['name'], row['shortName'], kind.name(row, t)],
        where: (row) =>
            query['state'] == null || (row['isActive'] != false) == (query['state'] == 'active'),
      ),
      labelOf: (row) => kind.name(row, t),
      emptyTitle: t('Nothing here yet', 'Rien pour le moment'),
      emptyIcon: Icons.list_alt_outlined,
      actions: (context, bench, _) => [
        if (manages)
          FilledButton.icon(
            onPressed: bench.create,
            icon: const Icon(Icons.add, size: 18),
            label: Text(t(kind.add.$1, kind.add.$2)),
          ),
      ],
      filters: !switchable
          ? null
          : (context, bench) => [
              ChoiceFilter<String>(
                label: t('State', 'État'),
                value: bench.filterOrNull('state'),
                options: {'active': t('In use', 'Utilisés'), 'inactive': t('Retired', 'Retirés')},
                onChanged: (value) => bench.setFilter({'state': value}),
              ),
            ],
      columns: [
        Col(
          label: t('Name', 'Nom'),
          flex: 4,
          cell: (_, row) => TwoLine(
            kind.name(row, t),
            row['shortName'] == row['name'] || kind == Reference.roles
                ? null
                : row.opt('shortName'),
          ),
        ),
        if (switchable)
          Col(
            label: t('State', 'État'),
            width: 120,
            cell: (_, row) => row['isActive'] == false
                ? StatusPill(t('Retired', 'Retiré'))
                : StatusPill(t('In use', 'Utilisé'), tone: Tone.ok),
          ),
      ],
      csvName: kind.path.split('/').last,
      csv: [
        (t('Name', 'Nom'), (r) => r['name']),
        (t('Short name', 'Nom court'), (r) => r['shortName']),
        if (switchable) (t('In use', 'Utilisé'), (r) => r['isActive'] != false),
      ],
      panel: (context, bench, id, row) {
        if (!manages) {
          return row == null
              ? null
              : Inspector(
                  cards: true,
                  title: kind.name(row, t),
                  onClose: bench.close,
                  child: SectionCard(
                    t('Details', 'Détails'),
                    children: [
                      Facts([(t('Short name', 'Nom court'), row.opt('shortName') ?? '—')]),
                    ],
                  ),
                );
        }
        if (id == null) return bench.action == 'new' ? _form(context, bench, null) : null;
        return row == null ? MissingRecord(bench) : _form(context, bench, row);
      },
    );
  }

  Widget _form(BuildContext context, Bench bench, Json? row) {
    final t = context.t;
    final work = context.work;
    final session = context.session;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: FormPanel(
            key: ValueKey(row?.id),
            title: row == null ? t(kind.add.$1, kind.add.$2) : kind.name(row, t),
            submit: row == null ? t('Add', 'Ajouter') : t('Save', 'Enregistrer'),
            done: t('Saved.', 'Enregistré.'),
            allowUnchanged: row == null,
            onClose: bench.close,
            items: [
              TextItem('name', t('Name', 'Nom'), initial: row?.s('name') ?? '', max: 100),
              TextItem(
                'shortName',
                t('Short name', 'Nom court'),
                initial: row?.s('shortName') ?? '',
                required: false,
                max: 32,
                help: t('For narrow tables. Optional.', 'Pour les tableaux étroits. Facultatif.'),
              ),
              if (kind != Reference.categories)
                ToggleItem(
                  'isActive',
                  t('Offered in new choices', 'Proposé dans les nouveaux choix'),
                  initial: row?['isActive'] != false,
                ),
            ],
            onSubmit: (values) => session.run(kind.command, {
              'id': row?.id ?? values.s(PanelForm.identity),
              'name': values.s('name'),
              'shortName': values.opt('shortName') ?? shorten(values.s('name')),
              if (kind != Reference.categories) 'isActive': values['isActive'],
            }, touches: kind.topics),
          ),
        ),
        if (row != null)
          DeleteBar(
            name: kind.name(row, t),
            detail: t(
              'If records use it, the server keeps it. Retire it instead.',
              'S’il est utilisé, le serveur le conserve. Retirez-le plutôt des choix.',
            ),
            onDelete: () async {
              await kind.resource(work).delete(id: row.id);
              session.touch(kind.topics);
            },
            onGone: bench.close,
          ),
      ],
    );
  }
}

/// A name cut to what a narrow table can show.
String shorten(String name) =>
    name.trim().replaceAll(RegExp(r'\s+'), ' ').characters.take(32).toString().trim();

/// Deletion kept apart from the form, so it is never pressed by habit.
class DeleteBar extends StatelessWidget {
  const DeleteBar({
    super.key,
    required this.name,
    required this.detail,
    required this.onDelete,
    required this.onGone,
    this.label,
  });
  final String name, detail;
  final String? label;
  final Future<void> Function() onDelete;
  final VoidCallback onGone;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.ed.line)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.sm),
      alignment: AlignmentDirectional.centerStart,
      child: TextButton.icon(
        style: TextButton.styleFrom(foregroundColor: context.ed.danger),
        onPressed: () async {
          final sure = await confirm(
            context,
            title: t('Delete “$name”?', 'Supprimer « $name » ?'),
            detail: detail,
            action: t('Delete', 'Supprimer'),
            danger: true,
          );
          if (!sure || !context.mounted) return;
          if (await runNow(context, onDelete, done: t('Deleted.', 'Supprimé.'))) onGone();
        },
        icon: const Icon(Icons.delete_outline, size: 18),
        label: Text(label ?? t('Delete', 'Supprimer')),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/listing.dart';
import '../../core/models.dart';
import '../../core/scope.dart';
import '../../core/session.dart';
import '../../ui/controls.dart';
import '../../ui/crest.dart';
import '../../ui/form.dart';
import '../../ui/lang.dart';
import '../../ui/records.dart';
import '../../ui/theme.dart';
import '../../ui/workbench.dart';
import '../shared/listing_bench.dart';

class OrganizationsController extends ListingController<Organization> {
  OrganizationsController(super.session, super.nav) : super(path: '/organizations');

  @override
  String idOf(Organization item) => item.id;

  /// How many schools the open organization has. Archiving needs zero.
  late final schools = lxAsyncComputed<int?>(() async {
    final id = selectedId;
    if (id == null || !session.can('SCHOOL_READ')) return null;
    final result = await session.api.listSchools({'organizationId': id, 'limit': 1, 'offset': 0});
    return result.total.toInt();
  }, emitWaitingOnRecompute: true);

  /// The id of a new organization is chosen here so a retry cannot create two.
  late String draftId = newRequestId();

  @override
  Future<ListPage<Organization>> load(Map<String, String> query, int offset) async {
    final result = await session.api.listOrganizations({
      'offset': offset,
      'limit': pageSize + 1,
      if (query['q'] case final q? when q.isNotEmpty) 'search': q,
    });
    return probe([for (final row in result.items) Organization(row)], offset);
  }

  Future<void> save(Organization? row, FormValues values, {bool? archived}) async {
    String? text(String key) {
      final value = values[key] as String?;
      return value == null || value.isEmpty ? null : value;
    }

    await session.change('organization.save', {
      'id': row?.id ?? draftId,
      'revision': row?.revision ?? 0,
      'organization': {
        'name': values['name'],
        'email': text('email'),
        'phone': text('phone'),
        'address': text('address'),
        'archived': archived ?? values['archived'] == true,
      },
    }, session.api.saveOrganization);
    if (row == null) draftId = newRequestId();
  }
}

class OrganizationsPage extends StatelessWidget {
  const OrganizationsPage({super.key});

  @override
  Widget build(BuildContext context) => LScopedView<OrganizationsController>.put(
    () => OrganizationsController(context.session, context.nav),
    autoWatch: false,
    builder: (context, c) {
      final manage = context.session.can('ORGANIZATION_MANAGE');
      return ListingBench<Organization>(
        controller: c,
        title: context.t('Organizations', 'Organisations'),
        description: context.t(
          'Groups that run several schools.',
          'Les groupes qui gèrent plusieurs écoles.',
        ),
        actions: (context, _) => [
          if (manage)
            FilledButton.icon(
              onPressed: c.create,
              icon: const Icon(Icons.add, size: 18),
              label: Text(context.t('Add organization', 'Ajouter une organisation')),
            ),
        ],
        filters: (context) => [
          SearchField(
            hint: context.t('Organization name', 'Nom de l’organisation'),
            value: c.filter('q'),
            onChanged: (value) => c.setFilter({'q': value}),
          ),
        ],
        emptyTitle: context.t('No organizations yet', 'Aucune organisation pour le moment'),
        emptyDetail: context.t(
          'Add one to group schools that belong together.',
          'Ajoutez-en une pour regrouper des écoles liées.',
        ),
        emptyIcon: Icons.account_tree_outlined,
        leading: (context, row) => Avatar(label: row.name, size: 36, muted: row.archived),
        labelOf: (row) => row.name,
        columns: [
          Col(
            label: context.t('Organization', 'Organisation'),
            flex: 4,
            cell: (_, row) => TwoLine(row.name),
          ),
          Col(
            label: context.t('Email', 'Courriel'),
            flex: 3,
            from: 620,
            cell: (_, row) => Cell(row.email ?? '—'),
          ),
          Col(
            label: context.t('Phone', 'Téléphone'),
            width: 150,
            from: 780,
            cell: (_, row) => Cell(row.phone ?? '—'),
          ),
          Col(
            label: context.t('Status', 'État'),
            width: 112,
            cell: (context, row) => row.archived
                ? StatusPill(context.t('Archived', 'Archivée'), icon: Icons.inventory_2_outlined)
                : StatusPill(context.t('Active', 'Active'), tone: Tone.ok),
          ),
        ],
        panel: (context, row, action) {
          if (action == 'create' || (action == 'edit' && row != null)) {
            return _OrganizationEditor(c, action == 'create' ? null : row);
          }
          return row == null ? null : _OrganizationProfile(c, row);
        },
      );
    },
  );
}

class _OrganizationProfile extends StatelessWidget {
  const _OrganizationProfile(this.c, this.row);
  final OrganizationsController c;
  final Organization row;

  @override
  Widget build(BuildContext context) => Inspector(
    key: ValueKey(row.id),
    leading: Avatar(label: row.name, size: 44, muted: row.archived),
    title: row.name,
    status: [
      if (row.archived)
        StatusPill(context.t('Archived', 'Archivée'), icon: Icons.inventory_2_outlined),
    ],
    onClose: c.close,
    actions: [
      if (context.session.can('ORGANIZATION_MANAGE'))
        OutlinedButton.icon(
          onPressed: () => c.act('edit'),
          icon: const Icon(Icons.edit_outlined, size: 18),
          label: Text(context.t('Edit', 'Modifier')),
        ),
    ],
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Facts([
          if (context.session.can('SCHOOL_READ'))
            (
              context.t('Schools', 'Écoles'),
              LWatch(() {
                final count = c.schools().lastValue;
                return Text(
                  count == null ? '…' : context.lang.number(count),
                  style: context.type.bodyMedium,
                );
              }),
            ),
          (context.t('Email', 'Courriel'), row.email == null ? '—' : CopyableId(row.email!)),
          (context.t('Phone', 'Téléphone'), row.phone),
          (context.t('Address', 'Adresse'), row.address),
          (context.t('Created', 'Création'), context.lang.dateTime(row.createdAt)),
        ]),
        if (context.session.can('SCHOOL_READ')) ...[
          const SizedBox(height: Gap.md),
          PanelLink(
            icon: Icons.school_outlined,
            label: context.t('See its schools', 'Voir ses écoles'),
            onTap: () => context.nav.open('/schools', {'organization': row.id}),
          ),
        ],
      ],
    ),
  );
}

class _OrganizationEditor extends StatelessWidget {
  const _OrganizationEditor(this.c, this.row);
  final OrganizationsController c;
  final Organization? row;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final count = row == null ? null : c.schools().lastValue;
    final occupied = (count ?? 0) > 0;
    return Inspector(
      title: row == null
          ? context.t('Add organization', 'Ajouter une organisation')
          : context.t('Edit organization', 'Modifier l’organisation'),
      onClose: () async {
        if (await context.drafts.confirmLeave(context)) c.endAction();
      },
      scroll: false,
      child: PanelForm(
        key: ValueKey((row?.id, 'edit')),
        submit: row == null
            ? context.t('Add organization', 'Ajouter l’organisation')
            : context.t('Save', 'Enregistrer'),
        items: [
          TextItem('name', context.t('Name', 'Nom'), initial: row?.name ?? '', max: 200),
          TextItem(
            'email',
            context.t('Email (optional)', 'Courriel (facultatif)'),
            initial: row?.email ?? '',
            required: false,
            max: 254,
            kind: TextInputType.emailAddress,
          ),
          TextItem(
            'phone',
            context.t('Phone (optional)', 'Téléphone (facultatif)'),
            initial: row?.phone ?? '',
            required: false,
            max: 50,
            kind: TextInputType.phone,
          ),
          TextItem(
            'address',
            context.t('Address (optional)', 'Adresse (facultatif)'),
            initial: row?.address ?? '',
            required: false,
            max: 1000,
            lines: 2,
            kind: TextInputType.streetAddress,
          ),
          if (row != null && occupied && !row!.archived)
            NoteItem(
              context.t(
                'It can be archived once its $count schools move elsewhere.',
                'Elle pourra être archivée quand ses $count écoles seront rattachées ailleurs.',
              ),
              tone: Tone.neutral,
            )
          else if (row != null)
            ToggleItem(
              'archived',
              context.t('Archived', 'Archivée'),
              initial: row!.archived,
              help: context.t(
                'Archived organizations cannot receive schools. Only organizations without schools can be archived.',
                'Une organisation archivée ne peut plus recevoir d’écoles. Seules les organisations sans école peuvent être archivées.',
              ),
            ),
        ],
        onSubmit: (values) => c.attempt(context.t, () => c.save(row, values)),
        onCancel: c.endAction,
        onDone: () {
          c.endAction();
          showToast(
            ScaffoldMessenger.of(context),
            context.t('Organization saved', 'Organisation enregistrée'),
          );
        },
      ),
    );
  });
}

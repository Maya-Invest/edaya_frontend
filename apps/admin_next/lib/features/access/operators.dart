import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/directory.dart';
import '../../core/labels.dart';
import '../../core/listing.dart';
import '../../core/models.dart';
import '../../core/scope.dart';
import '../../ui/controls.dart';
import '../../ui/crest.dart';
import '../../ui/form.dart';
import '../../ui/lang.dart';
import '../../ui/records.dart';
import '../../ui/theme.dart';
import '../../ui/workbench.dart';
import '../shared/listing_bench.dart';

class OperatorsController extends ListingController<PlatformUser> {
  OperatorsController(super.session, super.nav, this.directory) : super(path: '/operators');
  final Directory directory;

  @override
  String idOf(PlatformUser item) => item.id;

  /// The API returns every operator at once, so filters apply here.
  @override
  Future<ListPage<PlatformUser>> load(Map<String, String> query, int offset) async {
    final q = (query['q'] ?? '').toLowerCase();
    final rows = [
      for (final row in await session.api.list())
        if (PlatformUser(row).email.toLowerCase().contains(q) &&
            (query['status'] == null ||
                (query['status'] == 'active') == PlatformUser(row).active) &&
            (query['permission'] == null ||
                PlatformUser(row).permissions.contains(query['permission'])))
          PlatformUser(row),
    ]..sort((a, b) => a.active == b.active ? a.email.compareTo(b.email) : (a.active ? -1 : 1));
    return ListPage(rows, total: rows.length);
  }

  Future<void> add(String email, Set<String> permissions) async {
    await session.change('operator.create', {
      'email': email,
      'permissions': permissions.toList(),
    }, session.api.create);
    directory.forgetOperators();
  }

  Future<void> update(PlatformUser row, Set<String> permissions, bool active, String reason) =>
      session.change('operator.update', {
        'id': row.id,
        'revision': row.revision,
        'permissions': permissions.toList(),
        'active': active,
        'reason': reason,
      }, session.api.updateOperator);
}

String permissionGroup(BuildContext context, String code) {
  bool has(List<String> parts) => parts.any(code.contains);
  if (has(['SCHOOL', 'ORGANIZATION', 'INVITATION'])) return context.t('Schools', 'Écoles');
  if (has(['SUPPORT', 'ACCOUNT'])) return context.t('Support', 'Assistance');
  if (has(['AUDIT', 'OPERATIONS', 'NOTIFICATION'])) return context.t('Monitoring', 'Suivi');
  return context.t('Platform', 'Plateforme');
}

/// Known permissions in reading order, then anything newer than this app.
List<String> orderedPermissions(BuildContext context, Iterable<String> codes) {
  final known = permissionLabels.keys.toList();
  final groups = [
    context.t('Schools', 'Écoles'),
    context.t('Support', 'Assistance'),
    context.t('Monitoring', 'Suivi'),
    context.t('Platform', 'Plateforme'),
  ];
  int rank(String code) {
    final index = known.indexOf(code);
    return groups.indexOf(permissionGroup(context, code)) * 1000 + (index < 0 ? 999 : index);
  }

  return codes.toList()..sort((a, b) => rank(a).compareTo(rank(b)));
}

class OperatorsPage extends StatelessWidget {
  const OperatorsPage({super.key});

  @override
  Widget build(BuildContext context) => LScopedView<OperatorsController>.put(
    () => OperatorsController(context.session, context.nav, context.directory),
    autoWatch: false,
    builder: (context, c) {
      final me = context.session.operator?.id;
      return ListingBench<PlatformUser>(
        controller: c,
        title: context.t('Operators', 'Opérateurs'),
        description: context.t(
          'People who can open EDAYA Admin, and what each may do.',
          'Les personnes qui ont accès à EDAYA Admin et ce que chacune peut faire.',
        ),
        actions: (context, _) => [
          if (context.session.can('USER_MANAGE'))
            FilledButton.icon(
              onPressed: c.create,
              icon: const Icon(Icons.person_add_alt, size: 18),
              label: Text(context.t('Add operator', 'Ajouter un opérateur')),
            ),
        ],
        filters: (context) => [
          SearchField(
            hint: context.t('Email', 'Courriel'),
            value: c.filter('q'),
            onChanged: (value) => c.setFilter({'q': value}),
          ),
          ChoiceFilter<String>(
            label: context.t('Status', 'État'),
            value: c.filterOrNull('status'),
            options: {
              'active': context.t('Active', 'Actif'),
              'inactive': context.t('Inactive', 'Inactif'),
            },
            onChanged: (value) => c.setFilter({'status': value}),
          ),
          ChoiceFilter<String>(
            label: context.t('Can', 'Peut'),
            value: c.filterOrNull('permission'),
            options: {
              for (final code in orderedPermissions(context, permissionLabels.keys))
                code: context.permission(code),
            },
            onChanged: (value) => c.setFilter({'permission': value}),
          ),
        ],
        emptyTitle: context.t('No operators', 'Aucun opérateur'),
        emptyIcon: Icons.badge_outlined,
        leading: (_, row) => Avatar(label: row.email, size: 36, muted: !row.active),
        labelOf: (row) => row.email,
        columns: [
          Col(
            label: context.t('Operator', 'Opérateur'),
            flex: 5,
            cell: (context, row) =>
                TwoLine(row.email, row.id == me ? context.t('You', 'Vous') : ''),
          ),
          Col(
            label: context.t('Permissions', 'Autorisations'),
            width: 130,
            from: 560,
            cell: (context, row) => Cell(context.lang.number(row.permissions.length)),
          ),
          Col(
            label: context.t('Changed', 'Modifié'),
            width: 124,
            from: 700,
            cell: (context, row) => Cell(context.lang.date(row.updatedAt)),
          ),
          Col(
            label: context.t('Status', 'État'),
            width: 108,
            cell: (context, row) => row.active
                ? StatusPill(context.t('Active', 'Actif'), tone: Tone.ok)
                : StatusPill(context.t('Inactive', 'Inactif')),
          ),
        ],
        panel: (context, row, action) {
          if (action == 'create') return _OperatorEditor(c, null);
          if (row == null) return null;
          if (action == 'edit' && row.id != me) return _OperatorEditor(c, row);
          return _OperatorProfile(c, row, self: row.id == me);
        },
      );
    },
  );
}

class _OperatorProfile extends StatelessWidget {
  const _OperatorProfile(this.c, this.row, {required this.self});
  final OperatorsController c;
  final PlatformUser row;
  final bool self;

  @override
  Widget build(BuildContext context) {
    String? group;
    return Inspector(
      key: ValueKey(row.id),
      leading: Avatar(label: row.email, size: 44, muted: !row.active),
      title: row.email,
      status: [
        row.active
            ? StatusPill(context.t('Active', 'Actif'), tone: Tone.ok)
            : StatusPill(context.t('Inactive', 'Inactif')),
      ],
      onClose: c.close,
      actions: [
        if (context.session.can('USER_MANAGE') && !self)
          OutlinedButton(
            onPressed: () => c.act('edit'),
            child: Text(context.t('Edit access', 'Modifier l’accès')),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (self)
            Notice(
              context.t(
                'This is you. Another operator must make changes to your access.',
                'C’est vous. Un autre opérateur doit modifier votre accès.',
              ),
            ),
          Facts([
            (context.t('Added', 'Ajout'), context.lang.dateTime(row.createdAt)),
            (
              context.t('Last changed', 'Dernière modification'),
              context.lang.dateTime(row.updatedAt),
            ),
          ]),
          if (context.session.can('AUDIT_READ'))
            PanelLink(
              icon: Icons.history,
              label: context.t('What they changed', 'Ce que cette personne a modifié'),
              onTap: () => context.nav.open('/audit', {'actorId': row.subjectId}),
            ),
          SectionTitle(
            context.t('Permissions', 'Autorisations'),
            trailing: Text('${row.permissions.length}', style: context.type.labelSmall),
          ),
          for (final code in orderedPermissions(context, row.permissions)) ...[
            if (permissionGroup(context, code) != group)
              Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 2),
                child: Text(
                  group = permissionGroup(context, code),
                  style: context.type.labelSmall!.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(Icons.check, size: 16, color: context.ed.ok),
                  ),
                  const SizedBox(width: Gap.sm),
                  Expanded(child: Text(context.permission(code), style: context.type.bodyMedium)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OperatorEditor extends StatelessWidget {
  const _OperatorEditor(this.c, this.row);
  final OperatorsController c;
  final PlatformUser? row;

  @override
  Widget build(BuildContext context) {
    final mine = context.session.operator?.permissions ?? const <String>{};
    // Access this operator has beyond mine cannot be granted again from here.
    final beyond = row == null ? const <String>{} : row!.permissions.difference(mine);
    return Inspector(
      title: row == null
          ? context.t('Add operator', 'Ajouter un opérateur')
          : context.t('Edit access', 'Modifier l’accès'),
      subtitle: row == null ? null : Text(row!.email, style: context.type.bodySmall),
      onClose: () async {
        if (await context.drafts.confirmLeave(context)) c.endAction();
      },
      scroll: false,
      child: PanelForm(
        submit: row == null
            ? context.t('Add operator', 'Ajouter l’opérateur')
            : context.t('Save access', 'Enregistrer l’accès'),
        items: [
          if (row == null)
            TextItem(
              'email',
              context.t('Account email', 'Courriel du compte'),
              kind: TextInputType.emailAddress,
              max: 254,
              help: context.t(
                'The person needs an EDAYA account with this verified email.',
                'La personne doit avoir un compte EDAYA avec ce courriel vérifié.',
              ),
            )
          else
            ToggleItem(
              'active',
              context.t('Can open EDAYA Admin', 'Accès à EDAYA Admin'),
              initial: row!.active,
              help: context.t(
                'Turn this off to remove all access and keep the history.',
                'Désactivez pour retirer tout accès en conservant l’historique.',
              ),
            ),
          if (row != null) TextItem.reason(context.t('Reason', 'Motif')),
          if (beyond.isNotEmpty)
            NoteItem(
              context.t(
                'This operator has ${beyond.length} permissions you do not have. Saving removes them: ${beyond.map(context.permission).join(', ')}.',
                'Cet opérateur a ${beyond.length} autorisations que vous n’avez pas. L’enregistrement les retirera : ${beyond.map(context.permission).join(', ')}.',
              ),
              tone: Tone.warn,
            ),
          CustomItem(
            'permissions',
            context.t('Permissions', 'Autorisations'),
            help: context.t(
              'You can give only the permissions you have.',
              'Vous ne pouvez accorder que vos propres autorisations.',
            ),
            initial: row?.permissions.intersection(mine) ?? const <String>{},
            builder: (context, value, onChanged, _) => Checklist(
              options: {
                for (final code in orderedPermissions(context, mine))
                  code: context.permission(code),
              },
              groupOf: (code) => permissionGroup(context, code),
              value: value! as Set<String>,
              onChanged: onChanged,
            ),
            check: (value) => (value! as Set).isEmpty
                ? context.t(
                    'Choose at least one permission.',
                    'Choisissez au moins une autorisation.',
                  )
                : null,
          ),
        ],
        onSubmit: (v) => c.attempt(
          context.t,
          () => row == null
              ? c.add(v['email']! as String, v['permissions']! as Set<String>)
              : c.update(
                  row!,
                  v['permissions']! as Set<String>,
                  v['active']! as bool,
                  v['reason']! as String,
                ),
        ),
        onCancel: c.endAction,
        onDone: () {
          c.endAction();
          showToast(
            ScaffoldMessenger.of(context),
            row == null
                ? context.t('Operator added', 'Opérateur ajouté')
                : context.t('Access saved', 'Accès enregistré'),
          );
        },
      ),
    );
  }
}

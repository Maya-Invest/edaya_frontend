import '../../design/edaya.dart';
import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/tasks.dart';
import '../../session.dart';
import '../../app/workspace_controller.dart';
import '../../app/feature_view.dart';
import '../../shared/localization/labels.dart';

class OperatorsController extends FeatureController {
  OperatorsController(super.workspace, super.location, this.client);
  final api.PlatformOperators client;

  @override
  Future<Json> read(LevitTaskContext task) async {
    return {
      'items': (await client.list())
          .where(
            (u) => u.email.toLowerCase().contains((q['q'] ?? '').toLowerCase()),
          )
          .toList(),
    };
  }
}

class OperatorsView extends FeatureView<OperatorsController> {
  api.PlatformOperators get client => controller.client;
  @override
  Widget? get primaryAction => can('USER_MANAGE')
      ? createButton(
          t('Add operator', 'Ajouter un opérateur'),
          () => operator(),
        )
      : null;
  @override
  List<Widget> content(Json data) => [
    table(
      data,
      [
        (t('Email', 'Courriel'), DeskField.person),
        (t('Status', 'État'), DeskField.status),
        (t('Permissions', 'Autorisations'), DeskField.number),
        ('Actions', DeskField.actions),
      ],
      (r) => [
        Row(
          children: [
            ExcludeSemantics(
              child: CircleAvatar(
                radius: 14,
                backgroundColor: Theme.of(
                  context,
                ).colorScheme.primary.withValues(alpha: .09),
                child: Text(
                  (r['email'] as String).characters
                      .take(1)
                      .toString()
                      .toUpperCase(),
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: Desk.related),
            Expanded(
              child: Tooltip(
                message: r['email'],
                excludeFromSemantics: true,
                child: Text(
                  r['email'],
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
        badge(r['isActive'] ? 'active' : 'inactive'),
        Text('${r['permissions'].length}'),
        recordActions(r, [
          if (can('USER_MANAGE'))
            (t('Edit access', 'Modifier les accès'), () => operator(r)),
        ]),
      ],
      tools: search(label: t('Search operators', 'Chercher un opérateur')),
      sortValues: (r) => [
        r['email'],
        r['isActive'] ? 'active' : 'inactive',
        r['permissions'].length,
      ],
      paginate: false,
    ),
  ];
  Future<void> operator([Json? r]) async {
    await edit(
      'operator',
      r == null ? t('Add operator', 'Ajouter un opérateur') : r['email'],
      'USER_MANAGE',
      (d) => [
        if (r == null)
          d.field(
            'email',
            t('Verified account email', 'Courriel du compte vérifié'),
          )
        else ...[
          d.check('active', t('Active operator', 'Opérateur actif')),
          d.field('reason', t('Reason', 'Motif')),
        ],
        d.multi(
          'permissions',
          t('Permissions', 'Autorisations'),
          permissionLabels.keys,
        ),
      ],
      (d) => {
        if (r != null) ...{'id': r['id'], 'revision': r['revision']},
        ...d.values,
      },
      r == null ? client.create : client.updateOperator,
      initial: {
        'permissions': r?['permissions'] ?? <String>[],
        if (r != null) 'active': r['isActive'],
      },
      submit: t('Save access', 'Enregistrer les accès'),
    );
  }
}

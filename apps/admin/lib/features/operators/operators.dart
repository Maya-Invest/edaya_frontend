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
  List<Widget> content(Json data) => [
    search(
      extra: [
        if (can('USER_MANAGE'))
          action(
            t('Add operator', 'Ajouter un opérateur'),
            () => operator(),
            primary: true,
          ),
      ],
    ),
    table(
      data,
      [
        t('Email', 'Courriel'),
        t('Status', 'État'),
        t('Permissions', 'Autorisations'),
        'Actions',
      ],
      (r) => [
        Text(r['email']),
        badge(r['isActive'] ? 'active' : 'inactive'),
        Text('${r['permissions'].length}'),
        row([
          view(r),
          if (can('USER_MANAGE'))
            action(t('Edit access', 'Modifier les accès'), () => operator(r)),
        ]),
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

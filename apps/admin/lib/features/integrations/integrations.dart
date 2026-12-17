import '../../design/edaya.dart';
import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/tasks.dart';
import '../../session.dart';
import '../../app/workspace_controller.dart';
import '../../app/feature_view.dart';
import '../../shared/widgets/components.dart';
import '../../shared/editors/editor.dart';
import '../../shared/lookup/school_lookup.dart';

class IntegrationsController extends FeatureController {
  IntegrationsController(super.workspace, super.location, this.client);
  final api.PlatformIntegrations client;
  Future<List<Json>?> catalog() => runLatestOrNull('catalog', (task) async {
    final result = await client.permissionCatalog();
    task.throwIfCancelled();
    return result.items;
  }, metadata: privateTask);

  @override
  Future<Json> read(LevitTaskContext task) async {
    return client.listIntegrations({
      ...paging,
      if (q['schoolId']?.isNotEmpty == true) 'schoolId': q['schoolId'],
    });
  }
}

class IntegrationsView extends FeatureView<IntegrationsController> {
  api.PlatformIntegrations get client => controller.client;
  @override
  Widget? get primaryAction => can('S2S_CLIENT_MANAGE')
      ? createButton(
          t('Create integration', 'Créer une intégration'),
          () => integration('create'),
        )
      : null;
  @override
  List<Widget> content(Json data) => [
    if (q['schoolId'] != null)
      Text("${t('School', 'École')} · ${q['schoolId']}"),
    table(
      data,
      [
        (t('Client', 'Client'), DeskField.detail),
        (t('School', 'École'), DeskField.text),
        (t('Status', 'État'), DeskField.status),
        (t('Requests', 'Requêtes'), DeskField.number),
        (t('Failures', 'Échecs'), DeskField.number),
        ('Actions', DeskField.actions),
      ],
      (r) => [
        recordIdentity(r['clientId'], "${r['keyPrefix']}…"),
        Text(r['schoolId']),
        badge(
          r['isActive']
              ? 'active'
              : r['revokedAt'] != null
              ? 'revoked'
              : 'inactive',
        ),
        Text("${r['requestCount']}"),
        Text("${r['failureCount']}"),
        recordActions(r, [
          if (can('S2S_CLIENT_MANAGE') &&
              r['revokedAt'] == null &&
              r['sparkManaged'] != true) ...[
            (t('Edit', 'Modifier'), () => integration('update', r)),
            if (r['isActive'])
              (
                t('Rotate key', 'Renouveler la clé'),
                () => integration('rotate', r),
              ),
            (t('Revoke', 'Révoquer'), () => integration('revoke', r)),
          ],
        ]),
      ],
      tools: search(
        label: t('Search clients', 'Chercher un client'),
        caption: 'Client',
        pairedWidth: Desk.search,
        extra: [
          SizedBox(
            width: Desk.search,
            child: SchoolLookup(
              s.client,
              t('School', 'École'),
              (id) {
                if (id != '') go({'schoolId': id, 'offset': null});
              },
              hint: t('Search schools', 'Rechercher une école'),
            ),
          ),
        ],
      ),
      sortValues: (r) => [
        r['clientId'],
        r['schoolId'],
        r['isActive']
            ? 'active'
            : r['revokedAt'] != null
            ? 'revoked'
            : 'inactive',
        r['requestCount'],
        r['failureCount'],
      ],
    ),
  ];
  Future<void> integration(String intent, [Json? r]) async {
    final configure = ['create', 'update'].contains(intent);
    final title = {
      'create': t('Create integration', 'Créer une intégration'),
      'update': t('Edit integration', 'Modifier l’intégration'),
      'rotate': t('Rotate key', 'Renouveler la clé'),
      'revoke': t('Revoke', 'Révoquer'),
    }[intent]!;
    final api.PlatformIntegrations service = client;
    final send = {
      'create': service.createIntegration,
      'update': service.updateIntegration,
      'rotate': service.rotateIntegration,
      'revoke': service.revokeIntegration,
    }[intent]!;
    List<Json> catalog = [];
    if (configure) {
      try {
        final result = await controller.catalog();
        if (!active || result == null) return;
        catalog = result;
      } catch (e) {
        notify(message(s, e));
        return;
      }
    }
    final expires = DateTime.tryParse(
      r?['expiresAt'] ?? '',
    )?.toLocal().toIso8601String().substring(0, 16);
    Iterable<String> scopes(Draft d) => catalog
        .where(
          (e) =>
              e['s2sAccess'] != 'none' &&
              (d.values['accessClass'] == 'write' || e['s2sAccess'] == 'read'),
        )
        .map((e) => e['permission'] as String);
    final result = await edit(
      'integration.$intent',
      title,
      'S2S_CLIENT_MANAGE',
      (d) => [
        if (r == null) ...[
          d.school(),
          d.field('clientId', t('Client name', 'Nom du client')),
        ] else ...[
          Text(r['clientId']),
          d.field('reason', t('Reason', 'Motif')),
        ],
        if (configure) ...[
          d.select(
            'accessClass',
            t('Access', 'Accès'),
            {'read': t('Read', 'Lecture'), 'write': t('Write', 'Écriture')},
            after: () {
              d.change(
                'actionScopes',
                (d.values['actionScopes'] as List)
                    .where((p) => scopes(d).contains(p))
                    .toList(),
              );
            },
          ),
          d.field(
            'expiresAt',
            t('Expires (optional)', 'Expiration (facultative)'),
            helper: t('YYYY-MM-DDTHH:mm', 'AAAA-MM-JJTHH:mm'),
            optional: true,
          ),
          d.multi(
            'actionScopes',
            t('Action scopes', 'Autorisations'),
            scopes(d),
          ),
        ],
      ],
      (d) {
        final raw = d.getString('expiresAt');
        final date = DateTime.tryParse(raw);
        if (raw.isNotEmpty && date == null) {
          throw FormatException(t('Invalid date', 'Date invalide'));
        }
        return {
          if (r != null) ...{'id': r['id'], 'revision': r['revision']},
          ...d.values,
          if (configure) 'expiresAt': date?.toUtc().toIso8601String(),
        };
      },
      send,
      initial: {
        if (configure) ...{
          'accessClass': r?['accessClass'] ?? 'read',
          'actionScopes': r?['actionScopes'] ?? <String>[],
          'expiresAt': expires,
        },
        if (r == null) 'schoolId': '',
      },
    );
    if (result?['apiKey'] != null && mounted) {
      await dialog<void>(
        Builder(
          builder: (ctx) => AlertDialog(
            scrollable: true,
            title: Text(t('Save this API key', 'Enregistrez cette clé API')),
            content: SelectableText(result!['apiKey']),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(t('I saved the key', 'J’ai enregistré la clé')),
              ),
            ],
          ),
        ),
        dismissible: false,
      );
    }
  }
}

import '../../design/edaya.dart';
import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../../session.dart';
import '../../app/workspace_controller.dart';
import '../../app/feature_view.dart';
import '../../routing/routes.dart';
import '../../shared/widgets/components.dart';
import '../../shared/localization/labels.dart';
import '../../shared/widgets/filters.dart';

class OperationsController extends FeatureController with FilterDraft {
  OperationsController(super.workspace, super.location, this.client);
  final api.PlatformOperations client;

  final _account = LxVar<Json?>(null, isSensitive: true);
  final _pending = LxVar(false);
  Json? get inspected => _account.value;
  bool get auditPending => _pending.value;
  void showAccount(Json result) {
    _account.value = result;
    _pending.value = false;
  }

  void revoked(Json result) {
    _account.value = {...?_account.value, 'activeSessions': 0};
    _pending.value = result['auditProjectionPending'] == true;
  }

  Future<Json?> delivery(String id) => runLatestOrNull(
    'selection',
    (task) => client.inspectNotificationDelivery({
      'deliveryId': id,
      if (q['schoolId'] != null) 'schoolId': q['schoolId'],
    }),
    metadata: privateTask,
  );

  @override
  Future<Json> read(LevitTaskContext task) async {
    if (tab == 'notifications' && can('NOTIFICATION_LOG_READ')) {
      return client.listNotificationDeliveries({
        'limit': 25,
        'offset': location.offset,
        ...filters(q, tab),
      });
    }
    if (tab == 'jobs' && can('OPERATIONS_READ')) {
      return client.listOperations({...paging, ...filters(q, tab)});
    }
    return {};
  }
}

class OperationsView extends FeatureView<OperationsController>
    with FilterPanel<OperationsController> {
  api.PlatformOperations get client => controller.client;

  Json? get inspected => controller.inspected;
  bool get auditPending => controller.auditPending;
  @override
  Future<void> showSelected(Json data, String id) async {
    if (tab != 'notifications') return super.showSelected(data, id);
    if (!can('NOTIFICATION_LOG_READ')) return;
    final result = await controller.delivery(id);
    if (result != null && active && selection == id) {
      await details(t('Delivery details', 'Détails de l’envoi'), result);
    }
  }

  @override
  List<Widget> content(Json data) => [
    tabs({
      if (can('NOTIFICATION_LOG_READ')) 'notifications': 'Notifications',
      if (can('OPERATIONS_READ'))
        'jobs': t('Background work', 'Tâches en arrière-plan'),
      if (can('ACCOUNT_READ'))
        'accounts': t(
          'Accounts · platform-wide',
          'Comptes · plateforme entière',
        ),
    }),
    if (tab == 'notifications' && can('NOTIFICATION_LOG_READ')) ...[
      heading(t('Notification delivery history', 'Historique des envois')),
      table(
        data,
        [
          ('Notification', DeskField.detail),
          (t('School', 'École'), DeskField.text),
          (t('Status', 'État'), DeskField.status),
          (t('Channels', 'Canaux'), DeskField.text),
          ('Actions', DeskField.actions),
        ],
        (r) => [
          recordIdentity(r['title'], timestamp(r['createdAt'])),
          Text(r['schoolId'] ?? '—'),
          badge(r['status']),
          Text(
            (r['channels'] as List)
                .map((ch) => label(s, ch['channel']))
                .join(', '),
          ),
          RecordButton(
            text: t('Inspect', 'Consulter'),
            select: () => go({'delivery': r['id']}),
          ),
        ],
        tools: filterPanel(tab),
        expandedTools: filterFields(tab),
        sortValues: (r) => [
          r['title'],
          r['schoolId'],
          r['status'],
          (r['channels'] as List).map((ch) => ch['channel']).join(', '),
        ],
      ),
    ] else if (tab == 'jobs' && can('OPERATIONS_READ')) ...[
      table(
        data,
        [
          ('Type', DeskField.identity),
          (t('School', 'École'), DeskField.text),
          (t('Status', 'État'), DeskField.status),
          (t('Attempts', 'Tentatives'), DeskField.number),
          ('Actions', DeskField.actions),
        ],
        (r) => [
          Text(r['kind']),
          Text(r['schoolId'] ?? '—'),
          badge(r['status']),
          Text("${r['attempts']}"),
          recordActions(r, [
            if (r['retryable'] == true &&
                r['schoolId'] != null &&
                can('OPERATIONS_RETRY'))
              (
                t('Retry', 'Relancer'),
                () => edit(
                  'retry',
                  r['kind'],
                  'OPERATIONS_RETRY',
                  (d) => [d.field('reason', t('Reason', 'Motif'))],
                  (d) => {
                    'id': r['id'],
                    'schoolId': r['schoolId'],
                    'updatedAt': r['updatedAt'],
                    ...d.values,
                  },
                  client.retryOperation,
                ),
              ),
          ]),
        ],
        tools: filterPanel(tab),
        expandedTools: filterFields(tab),
        sortValues: (r) => [
          r['kind'],
          r['schoolId'],
          r['status'],
          r['attempts'],
        ],
      ),
    ] else if (tab == 'accounts' && can('ACCOUNT_READ')) ...[
      Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Desk.maxForm),
          child: Panel(
            children: [
              heading(t('Account lookup', 'Recherche de compte')),
              Text(
                t(
                  'Use a verified email address to inspect an account across all schools.',
                  'Utilisez une adresse courriel vérifiée pour consulter un compte dans toutes les écoles.',
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: action(
                  t('Inspect account', 'Consulter le compte'),
                  inspect,
                  primary: true,
                ),
              ),
            ],
          ),
        ),
      ),
      if (inspected != null)
        Panel(
          children: [
            heading(inspected!['email'] ?? t('Account', 'Compte')),
            facts(s, inspected!),
            if (can('ACCOUNT_SESSIONS_REVOKE'))
              action(
                t('Revoke all sessions', 'Révoquer toutes les sessions'),
                revokeSessions,
              ),
            if (auditPending)
              Text(
                t(
                  'Activity update pending',
                  'Mise à jour de l’activité en attente',
                ),
              ),
          ],
        ),
    ] else
      Text(t('Access denied', 'Accès refusé')),
  ];
  Future<void> inspect() async {
    final result = await edit(
      'inspect',
      t('Inspect account', 'Consulter le compte'),
      'ACCOUNT_READ',
      (d) => [
        d.field(
          'email',
          t('Verified account email', 'Courriel du compte vérifié'),
        ),
      ],
      (d) => d.values,
      client.inspectAccount,
      submit: t('Inspect', 'Consulter'),
      reload: false,
    );
    if (result != null && mounted) {
      controller.showAccount(result);
    }
  }

  Future<void> revokeSessions() async {
    final account = inspected!;
    final result = await edit(
      'revoke',
      t('Revoke all sessions', 'Révoquer toutes les sessions'),
      'ACCOUNT_SESSIONS_REVOKE',
      (d) => [d.field('reason', t('Reason', 'Motif'))],
      (d) => {'subjectId': account['subjectId'], ...d.values},
      client.revokeAccountSessions,
      reload: false,
    );
    if (result != null && mounted && account == inspected) {
      controller.revoked(result);
    }
  }
}

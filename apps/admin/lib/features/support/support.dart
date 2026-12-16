import '../../design/edaya.dart';
import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/tasks.dart';
import '../../session.dart';
import '../../app/workspace_controller.dart';
import '../../app/feature_view.dart';
import '../../shared/localization/labels.dart';

class SupportController extends FeatureController {
  SupportController(super.workspace, super.location, this.client);
  final api.PlatformSupport client;

  @override
  Future<Json> read(LevitTaskContext task) async {
    return tab == 'cases'
        ? client.listSupportCases({
            ...paging,
            'unresolved': q['unresolved'] == 'true',
          })
        : client.listSupportGrants(paging);
  }
}

class SupportView extends FeatureView<SupportController> {
  api.PlatformSupport get client => controller.client;
  Widget caseTools() => search(
    label: tab == 'cases'
        ? t('Search cases', 'Chercher un dossier')
        : t('Search access', 'Chercher un accès'),
    extra: [
      if (tab == 'cases') ...[
        FilterChip(
          label: Text(t('Unresolved', 'Non résolus')),
          selected: q['unresolved'] == 'true',
          onSelected: (v) =>
              go({'unresolved': v ? 'true' : null, 'offset': null}),
        ),
      ],
    ],
  );
  @override
  Widget? get primaryAction => tab == 'cases' && can('SUPPORT_MANAGE')
      ? createButton(
          t('Open case', 'Ouvrir un dossier'),
          () => caseEditor('create'),
        )
      : null;
  @override
  List<Widget> content(Json data) {
    bool hasCommand(Json grant) =>
        grant['operatorId'] == user.id && grant['status'] != 'revoked';
    final grants = rows(data);
    final showCommands =
        tab != 'cases' &&
        can('SUPPORT_ACCESS') &&
        (offset > 0 ||
            data['total'] == null ||
            grants.length < data['total'] ||
            grants.any(hasCommand));
    return [
      tabs({
        'cases': t('Cases', 'Dossiers'),
        'access': t('Temporary access', 'Accès temporaire'),
      }),
      if (tab == 'cases')
        table(
          data,
          [
            (t('Case', 'Dossier'), DeskField.detail),
            (t('School', 'École'), DeskField.identifier),
            (t('Status / priority', 'État / priorité'), DeskField.pairedStatus),
            ('Actions', DeskField.actions),
          ],
          (r) => [
            Text(r['subject']),
            Text(r['schoolId']),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Desk.micro,
              children: [badge(r['status']), badge(r['priority'])],
            ),
            recordActions(r, [
              if (can('SUPPORT_MANAGE')) ...[
                (t('Edit', 'Modifier'), () => caseEditor('update', r)),
                (
                  t('Reply / note', 'Réponse / note'),
                  () => caseEditor('reply', r),
                ),
              ],
              if (can('SUPPORT_ACCESS') &&
                  !['resolved', 'closed'].contains(r['status']))
                (
                  t('Request access', 'Demander un accès'),
                  () => caseEditor('request', r),
                ),
            ]),
          ],
          tools: caseTools(),
          sortValues: (r) => [
            r['subject'],
            r['schoolId'],
            '${r['status']} ${r['priority']}',
          ],
        )
      else
        table(
          data,
          [
            (t('Case', 'Dossier'), DeskField.detail),
            (t('Operator', 'Opérateur'), DeskField.identifier),
            (t('Status', 'État'), DeskField.timedStatus),
            if (showCommands) ('Actions', DeskField.actions),
          ],
          (r) => [
            recordIdentity(r['caseId'], r['schoolId']),
            Text(r['operatorId']),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              spacing: Desk.micro,
              children: [
                badge(r['status']),
                Text(
                  timestamp(r['expiresAt'], stacked: true),
                  style: Theme.of(context).textTheme.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
            if (showCommands)
              recordActions(r, [
                if (hasCommand(r)) ...[
                  if (r['status'] == 'approved' &&
                      DateTime.parse(r['expiresAt']).isAfter(DateTime.now()))
                    for (final a in r['actions'])
                      (label(s, a), () => caseEditor('read', r, a)),
                  (t('Revoke', 'Révoquer'), () => caseEditor('revoke', r)),
                ],
              ], showView: false),
          ],
          tools: caseTools(),
          sortValues: (r) => [r['caseId'], r['operatorId'], r['status']],
        ),
    ];
  }

  Future<void> caseEditor(String kind, [Json? item, String? read]) async {
    final r = item ?? {};
    final api.PlatformSupport service = client;
    final send = {
      'create': service.createSupportCase,
      'update': service.updateSupportCase,
      'reply': service.replySupportCase,
      'request': service.requestSupportGrant,
      'read': service.readSupport,
      'revoke': service.decideSupportGrant,
    }[kind]!;
    final title = {
      'create': t('Open case', 'Ouvrir un dossier'),
      'update': t('Edit case', 'Modifier le dossier'),
      'reply': t('Reply / note', 'Réponse / note'),
      'request': t('Request access', 'Demander un accès'),
      'read': label(s, read),
      'revoke': t('Revoke', 'Révoquer'),
    }[kind]!;
    final result = await edit(
      'case.$kind',
      title,
      ['create', 'update', 'reply'].contains(kind)
          ? 'SUPPORT_MANAGE'
          : 'SUPPORT_ACCESS',
      (d) => switch (kind) {
        'create' => [
          d.school(),
          d.field('subject', t('Subject', 'Objet')),
          d.field('description', 'Description', lines: 3),
        ],
        'update' => [
          d.field(
            'assigneeId',
            t('Assignee operator ID', 'Identifiant de l’opérateur'),
            optional: true,
          ),
          for (final key in ['status', 'priority'])
            d.select(key, label(s, key), {
              for (final opt
                  in key == 'status'
                      ? [
                          'open',
                          'in-progress',
                          'waiting-for-school',
                          'resolved',
                          'closed',
                        ]
                      : ['normal', 'high', 'urgent'])
                opt: label(s, opt),
            }),
        ],
        'reply' => [
          d.field('text', 'Message', lines: 3),
          d.check(
            'internal',
            t(
              'Internal note (hidden from the school)',
              'Note interne (masquée à l’école)',
            ),
          ),
        ],
        'request' => [
          d.field(
            'minutes',
            t('Duration in minutes', 'Durée en minutes'),
            min: 1,
            max: 60,
          ),
          d.multi(
            'actions',
            t('Read permissions', 'Autorisations de lecture'),
            ['school.summary', 'school.structure', 'school.onboarding'],
          ),
        ],
        _ => [Text(r['schoolId'])],
      },
      (d) => {
        if (['update', 'reply', 'revoke'].contains(kind)) ...{
          'id': r['id'],
          'revision': r['revision'],
        },
        if (kind == 'request') 'caseId': r['id'],
        if (kind == 'read') ...{'grantId': r['id'], 'action': read},
        if (kind == 'revoke') 'decision': 'revoke',
        ...d.values,
        if (kind == 'update' && d.getString('assigneeId').isEmpty)
          'assigneeId': null,
      },
      send,
      initial: switch (kind) {
        'create' => {'schoolId': ''},
        'update' => {
          for (final k in ['status', 'priority', 'assigneeId']) k: r[k],
        },
        'reply' => {'internal': false},
        'request' => {'minutes': 30, 'actions': <String>[]},
        _ => {},
      },
    );
    if (read != null && result != null) await details(title, result);
  }
}

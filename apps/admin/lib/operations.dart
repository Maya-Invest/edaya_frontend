part of 'main.dart';

const options = {
  'outcome': [
    'failed',
    'uncertain',
    'pending',
    'skipped',
    'accepted_only',
    'confirmed_delivered',
    'read',
  ],
  'status': ['failed', 'dead', 'pending', 'uncertain'],
  'channel': ['email', 'sms', 'whatsapp', 'push'],
  'recipientKind': ['staff', 'teacher', 'guardian', 'student'],
  'retryable': ['true', 'false'],
};
const activityOutcomes = ['succeeded', 'failed', 'denied'];
Map<String, List<String>> filterOptions(String tab) => switch (tab) {
  'activity' => {'outcome': activityOutcomes},
  'jobs' => {'status': options['status']!, 'retryable': options['retryable']!},
  _ => {
    for (final key in ['channel', 'outcome', 'recipientKind'])
      key: options[key]!,
  },
};
List<String> textKeys(String tab) => switch (tab) {
  'activity' => ['actorId', 'action'],
  'jobs' => ['kind', 'failureCode'],
  _ => ['recipientId', 'eventKey'],
};
Json filters(Map<String, String> query, String tab) {
  final result = <String, dynamic>{};
  for (final key in ['schoolId', ...textKeys(tab)]) {
    final v = query[key]?.trim();
    if (v != null && v.isNotEmpty) result[key] = v;
  }
  for (final entry in filterOptions(tab).entries) {
    final raw = query[entry.key];
    if (entry.value.contains(raw)) {
      result[entry.key] = entry.key == 'retryable' ? raw == 'true' : raw;
    }
  }
  for (final key in ['from', 'to']) {
    final v = query[key] ?? '';
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(v)) continue;
    final date = DateTime.tryParse('${v}T00:00:00Z');
    if (date == null || !date.toIso8601String().startsWith(v)) continue;
    final until = DateTime.tryParse(query['until'] ?? '')?.toUtc();
    result[key] = key == 'from'
        ? date.toIso8601String()
        : tab == 'notifications' &&
              until != null &&
              until.toIso8601String().startsWith(v)
        ? until.toIso8601String()
        : '${v}T23:59:59.999Z';
  }
  return result;
}

extension Operations on WorkspaceState {
  Widget filterPanel(String group) {
    final values = {...q};
    return Panel(
      children: [
        row([
          for (final e in filters(q, group).entries)
            InputChip(
              label: Text('${label(s, e.key)} · ${label(s, e.value)}'),
              onDeleted: () => go({
                e.key: null,
                'offset': null,
                'previous': null,
                'until': null,
              }),
            ),
          TextButton(
            onPressed: () => go({'tab': q['tab']}, clear: true),
            child: Text(t('Clear all', 'Tout effacer')),
          ),
        ]),
        ExpansionTile(
          key: ValueKey(widget.uri),
          title: Text(t('Filters', 'Filtres')),
          tilePadding: EdgeInsets.zero,
          children: [
            row([
              for (final key in ['schoolId', 'from', 'to', ...textKeys(group)])
                SizedBox(
                  width: 220,
                  child: TextFormField(
                    initialValue: q[key],
                    decoration: InputDecoration(
                      labelText: label(s, key),
                      hintText: ['from', 'to'].contains(key)
                          ? 'YYYY-MM-DD'
                          : null,
                    ),
                    onChanged: (v) => values[key] = v,
                  ),
                ),
              for (final e in filterOptions(group).entries)
                SizedBox(
                  width: 220,
                  child: choice(label(s, e.key), q[e.key] ?? '', {
                    '': t('All', 'Tous'),
                    for (final item in e.value) item: label(s, item),
                  }, (v) => values[e.key] = v),
                ),
              action(t('Filter', 'Filtrer'), () {
                values.removeWhere(
                  (k, v) =>
                      v.trim().isEmpty ||
                      ['previous', 'offset', 'until'].contains(k),
                );
                go(values, clear: true);
              }, primary: true),
            ]),
          ],
        ),
      ],
    );
  }

  List<Widget> activity(Json data) => [
    filterPanel('activity'),
    table(
      data,
      [
        'Action',
        t('Actor', 'Acteur'),
        t('Outcome', 'Résultat'),
        t('Date', 'Date'),
        'Actions',
      ],
      (r) => [
        Text(r['action']),
        Text(r['actorId'] ?? '—'),
        badge(r['outcome']),
        Text(timestamp(r['createdAt'])),
        view(r),
      ],
    ),
  ];
  List<Widget> operations(Json data) => [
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
      filterPanel(tab),
      heading(t('Notification delivery history', 'Historique des envois')),
      table(
        data,
        [
          'Notification',
          t('School', 'École'),
          t('Status', 'État'),
          t('Channels', 'Canaux'),
          'Actions',
        ],
        (r) => [
          Text("${r['title']}\n${timestamp(r['createdAt'])}"),
          Text(r['schoolId'] ?? '—'),
          badge(r['status']),
          Text(
            (r['channels'] as List)
                .map((ch) => label(s, ch['channel']))
                .join(', '),
          ),
          action(t('Inspect', 'Consulter'), () => go({'delivery': r['id']})),
        ],
      ),
    ] else if (tab == 'jobs' && can('OPERATIONS_READ')) ...[
      filterPanel(tab),
      table(
        data,
        [
          'Type',
          t('School', 'École'),
          t('Status', 'État'),
          t('Attempts', 'Tentatives'),
          'Actions',
        ],
        (r) => [
          Text(r['kind']),
          Text(r['schoolId'] ?? '—'),
          badge(r['status']),
          Text("${r['attempts']}"),
          row([
            view(r),
            if (r['retryable'] == true &&
                r['schoolId'] != null &&
                can('OPERATIONS_RETRY'))
              action(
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
      ),
    ] else if (tab == 'accounts' && can('ACCOUNT_READ')) ...[
      row([
        action(
          t('Inspect account', 'Consulter le compte'),
          inspect,
          primary: true,
        ),
      ]),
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
      updateWorkspace(() {
        inspected = result;
        auditPending = false;
      });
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
      updateWorkspace(() {
        account['activeSessions'] = 0;
        auditPending = result['auditProjectionPending'] == true;
      });
    }
  }

  List<Widget> support(Json data) => [
    tabs({
      'cases': t('Cases', 'Dossiers'),
      'access': t('Temporary access', 'Accès temporaire'),
    }),
    search(
      extra: [
        if (tab == 'cases') ...[
          FilterChip(
            label: Text(t('Unresolved', 'Non résolus')),
            selected: q['unresolved'] == 'true',
            onSelected: (v) =>
                go({'unresolved': v ? 'true' : null, 'offset': null}),
          ),
          if (can('SUPPORT_MANAGE'))
            action(
              t('Open case', 'Ouvrir un dossier'),
              () => caseEditor('create'),
              primary: true,
            ),
        ],
      ],
    ),
    if (tab == 'cases')
      table(
        data,
        [
          t('Case', 'Dossier'),
          t('School', 'École'),
          t('Status / priority', 'État / priorité'),
          'Actions',
        ],
        (r) => [
          Text(r['subject']),
          Text(r['schoolId']),
          row([badge(r['status']), badge(r['priority'])]),
          row([
            view(r),
            if (can('SUPPORT_MANAGE')) ...[
              action(t('Edit', 'Modifier'), () => caseEditor('update', r)),
              action(
                t('Reply / note', 'Réponse / note'),
                () => caseEditor('reply', r),
              ),
            ],
            if (can('SUPPORT_ACCESS') &&
                !['resolved', 'closed'].contains(r['status']))
              action(
                t('Request access', 'Demander un accès'),
                () => caseEditor('request', r),
              ),
          ]),
        ],
      )
    else
      table(
        data,
        [
          t('Case', 'Dossier'),
          t('Operator', 'Opérateur'),
          t('Status', 'État'),
          'Actions',
        ],
        (r) => [
          Text("${r['caseId']}\n${r['schoolId']}"),
          Text(r['operatorId']),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [badge(r['status']), Text(timestamp(r['expiresAt']))],
          ),
          row([
            if (r['operatorId'] == widget.user.id && can('SUPPORT_ACCESS')) ...[
              if (r['status'] == 'approved' &&
                  DateTime.parse(r['expiresAt']).isAfter(DateTime.now()))
                for (final a in r['actions'])
                  action(label(s, a), () => caseEditor('read', r, a)),
              if (r['status'] != 'revoked')
                action(t('Revoke', 'Révoquer'), () => caseEditor('revoke', r)),
            ],
          ]),
        ],
      ),
  ];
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

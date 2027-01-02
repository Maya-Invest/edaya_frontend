import 'package:flutter/material.dart';

import '../core/labels.dart';

enum Section {
  home(('', '')),
  schools(('Schools', 'Écoles')),
  care(('Support', 'Assistance')),
  monitoring(('Monitoring', 'Suivi')),
  platform(('Platform', 'Plateforme'));

  const Section(this.label);
  final Copy label;
}

/// Every place in the product. Anyone sees only what their permissions open.
enum Destination {
  overview('/', Icons.space_dashboard_outlined, ('Overview', 'Vue d’ensemble'), Section.home, []),
  schools(
    '/schools',
    Icons.school_outlined,
    ('Schools', 'Écoles'),
    Section.schools,
    ['SCHOOL_READ'],
  ),
  organizations(
    '/organizations',
    Icons.account_tree_outlined,
    ('Organizations', 'Organisations'),
    Section.schools,
    ['ORGANIZATION_READ'],
  ),
  invitations(
    '/invitations',
    Icons.forward_to_inbox_outlined,
    ('Creation invitations', 'Invitations de création'),
    Section.schools,
    ['INVITATION_READ'],
  ),
  cases(
    '/support',
    Icons.forum_outlined,
    ('Support cases', 'Dossiers'),
    Section.care,
    ['SUPPORT_READ'],
  ),
  grants(
    '/support/access',
    Icons.lock_clock_outlined,
    ('Temporary access', 'Accès temporaires'),
    Section.care,
    ['SUPPORT_READ'],
  ),
  accounts(
    '/accounts',
    Icons.person_search_outlined,
    ('Account lookup', 'Recherche de compte'),
    Section.care,
    ['ACCOUNT_READ'],
  ),
  deliveries(
    '/deliveries',
    Icons.send_outlined,
    ('Notification deliveries', 'Envois de notifications'),
    Section.monitoring,
    ['NOTIFICATION_LOG_READ'],
  ),
  jobs(
    '/jobs',
    Icons.pending_actions_outlined,
    ('Background jobs', 'Tâches en arrière-plan'),
    Section.monitoring,
    ['OPERATIONS_READ'],
  ),
  audit(
    '/audit',
    Icons.history,
    ('Admin activity', 'Activité administrative'),
    Section.monitoring,
    ['AUDIT_READ'],
  ),
  operators(
    '/operators',
    Icons.badge_outlined,
    ('Operators', 'Opérateurs'),
    Section.platform,
    ['USER_READ'],
  ),
  integrations(
    '/integrations',
    Icons.key_outlined,
    ('Integrations', 'Intégrations'),
    Section.platform,
    ['S2S_CLIENT_READ'],
  ),
  settings(
    '/settings',
    Icons.tune,
    ('Settings', 'Paramètres'),
    Section.platform,
    ['SETTINGS_READ'],
  );

  const Destination(this.path, this.icon, this.label, this.section, this.permissions);

  final String path;
  final IconData icon;
  final Copy label;
  final Section section;
  final List<String> permissions;
}

/// Addresses the Svelte admin used, so bookmarks and links in emails keep
/// working after the switch.
String? legacyRedirect(Uri uri) {
  if (uri.path.endsWith('/') && uri.path.length > 1) {
    final normalized = uri.replace(path: uri.path.replaceFirst(RegExp(r'/+$'), ''));
    return legacyRedirect(normalized) ?? normalized.toString();
  }
  final q = uri.queryParameters;
  String to(String path, [Map<String, String?> query = const {}]) {
    final kept = {
      for (final e in {...query, 'offset': q['offset']}.entries)
        if (e.value != null && e.value!.isNotEmpty) e.key: e.value!,
    };
    return Uri(
      path: path,
      queryParameters: kept.isEmpty ? null : kept,
      fragment: uri.hasFragment ? uri.fragment : null,
    ).toString();
  }

  const period = ['from', 'to', 'until', 'schoolId'];
  Map<String, String?> pick(Iterable<String> keys) => {for (final k in keys) k: q[k]};
  return switch (uri.path) {
    '/billing' => to('/'),
    '/tenants' when q['tab'] == 'invitations' => to('/invitations', {
      'q': q['q'],
      'id': q['detail'],
    }),
    '/tenants' => to('/schools', {
      'q': q['q'],
      'access': q['access'],
      'organization': q.containsKey('organization') && q['organization']!.isEmpty
          ? 'none'
          : q['organization'],
      'id': q['detail'],
    }),
    '/users' => to('/operators', {'q': q['q'], 'id': q['operator']}),
    '/activity' => to('/audit', {
      ...pick([...period, 'actorId', 'action', 'outcome']),
      'id': q['detail'],
    }),
    '/operations' => switch (q['tab']) {
      'jobs' => to('/jobs', {
        ...pick([...period, 'status', 'retryable', 'kind', 'failureCode']),
        'id': q['detail'],
      }),
      'accounts' => to('/accounts'),
      _ => to('/deliveries', {
        ...pick([...period, 'channel', 'outcome', 'recipientKind', 'recipientId', 'eventKey']),
        'id': q['delivery'],
      }),
    },
    '/support' when q['tab'] == 'access' => to('/support/access', {'id': q['detail']}),
    '/support' when q.containsKey('detail') || q.containsKey('unresolved') || q['tab'] == 'cases' =>
      to('/support', {
        'q': q['q'],
        if (q['unresolved'] != 'true') 'view': 'all',
        'id': q['detail'] ?? q['id'],
      }),
    // These pages kept their address and renamed the open record.
    '/integrations' || '/organizations' when q.containsKey('detail') => to(uri.path, {
      ...pick(['q', 'schoolId']),
      'id': q['detail'],
    }),
    _ => null,
  };
}

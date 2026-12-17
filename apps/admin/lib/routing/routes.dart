import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../session.dart';

typedef MenuItem = (String, String, String, IconData, List<String>);
const menu = <MenuItem>[
  ('/', 'Overview', 'Vue d’ensemble', Icons.dashboard_outlined, []),
  (
    '/tenants',
    'Schools & Organizations',
    'Écoles et organisations',
    Icons.domain_outlined,
    ['SCHOOL_READ', 'ORGANIZATION_READ', 'INVITATION_READ'],
  ),
  ('/users', 'Operators', 'Opérateurs', Icons.people_outline, ['USER_READ']),
  (
    '/integrations',
    'Integrations',
    'Intégrations',
    Icons.key_outlined,
    ['S2S_CLIENT_READ'],
  ),
  (
    '/settings',
    'Settings',
    'Paramètres',
    Icons.settings_outlined,
    ['SETTINGS_READ'],
  ),
  ('/support', 'Support', 'Assistance', Icons.support_agent, ['SUPPORT_READ']),
  (
    '/operations',
    'School Activities',
    'Activités des écoles',
    Icons.monitor_heart_outlined,
    ['NOTIFICATION_LOG_READ', 'OPERATIONS_READ', 'ACCOUNT_READ'],
  ),
  (
    '/activity',
    'Admin Activity',
    'Activité administrative',
    Icons.history,
    ['AUDIT_READ'],
  ),
  ('/account', 'My account', 'Mon compte', Icons.account_circle_outlined, []),
];
bool allowed(MenuItem item, Operator user) =>
    item.$5.isEmpty || item.$5.any(user.can);

final class AdminLocation {
  const AdminLocation(this.uri, this.user);
  final Uri uri;
  final Operator user;
  bool can(String permission) => user.can(permission);
  String get path => uri.path;
  Map<String, String> get q => uri.queryParameters;
  String get tab => switch (path) {
    '/tenants' =>
      can('INVITATION_READ') &&
              (q['tab'] == 'invitations' ||
                  !can('SCHOOL_READ') && !can('ORGANIZATION_READ'))
          ? 'invitations'
          : 'schools',
    '/support' => q['tab'] == 'access' ? 'access' : 'cases',
    '/settings' => q['tab'] == 'schools' ? 'schools' : 'platform',
    '/operations' =>
      q['tab'] ??
          (can('NOTIFICATION_LOG_READ')
              ? 'notifications'
              : can('OPERATIONS_READ')
              ? 'jobs'
              : 'accounts'),
    _ => '',
  };
  int get offset => math.max(0, int.tryParse(q['offset'] ?? '') ?? 0);
  Json get paging => {
    'limit': 25,
    'offset': offset,
    if (q['q']?.trim().isNotEmpty == true) 'search': q['q']!.trim(),
  };
  String? get selection =>
      q['detail'] ??
      q['operator'] ??
      q['delivery'] ??
      (q['modal'] == 'edit-settings' ? q['modalTarget'] : null);

  static const selectionKeys = {
    'detail',
    'delivery',
    'operator',
    'modal',
    'modalTarget',
  };
  Uri get listUri => change({for (final key in selectionKeys) key: null});
  Uri change(Map<String, String?> updates, {bool clear = false}) {
    final next = clear ? <String, String>{} : {...q};
    for (final entry in updates.entries) {
      if (entry.value == null) {
        next.remove(entry.key);
      } else {
        next[entry.key] = entry.value!;
      }
    }
    return Uri(path: path, queryParameters: next.isEmpty ? null : next);
  }
}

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
DateTime? filterDate(String value) {
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) return null;
  final date = DateTime.tryParse('${value}T00:00:00Z');
  return date != null && date.toIso8601String().startsWith(value) ? date : null;
}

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
    final date = filterDate(v);
    if (date == null) continue;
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

@Tags(['integration'])
library;

import 'package:edaya_admin/core/session.dart';
import 'package:edaya_admin/demo/demo_api.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'server.dart';

/// Every field path of an answer with the types seen there.
Map<String, Set<String>> shape(Object? value, [String path = '']) {
  final out = <String, Set<String>>{};
  void walk(Object? v, String at) {
    (out[at] ??= {}).add(switch (v) {
      null => 'null',
      Map() => 'object',
      List() => 'list',
      num() => 'number',
      bool() => 'bool',
      _ => 'text',
    });
    if (v is Map) v.forEach((key, item) => walk(item, '$at.$key'));
    if (v is List) {
      for (final item in v) {
        walk(item, '$at[]');
      }
    }
  }

  walk(value, path);
  return out;
}

void main() {
  test(
    '[admin.shapes] the demo answers in the shapes of the real API',
    () async {
      final real = Seeded();
      await real.fill();
      final server = transport(real.auth);
      final demo = DemoApi(latency: Duration.zero);
      final problems = <String>[];
      Future<Object?> ask(Transport to, String method, String path, Json? body) async {
        try {
          return await to.request<dynamic>(
            method,
            '/core/$path',
            options: TransportRequestOptions(
              headers: const {'X-Actor-Kind': 'platform'},
              body: body,
            ),
          );
        } on ApiError catch (e) {
          return 'ERROR ${e.status} ${e.body}';
        }
      }

      Future<void> compare(String path, Json here, [Json? there, String method = 'POST']) async {
        final a = await ask(server, method, path, method == 'GET' ? null : here);
        final b = await ask(demo, method, path, there ?? here);
        if (a is String || b is String) {
          problems.add(
            '$path\n    real ${a is String ? a : 'ok'}\n    demo ${b is String ? b : 'ok'}',
          );
          return;
        }
        final x = shape(a), y = shape(b);
        for (final key in {...x.keys, ...y.keys}) {
          if (x[key] == null) {
            problems.add('$path $key only in demo');
          } else if (y[key] == null) {
            problems.add('$path $key only in real (${x[key]!.join('|')})');
          } else if (x[key]!.difference({'null'}).isNotEmpty &&
              y[key]!.difference({'null'}).isNotEmpty &&
              !setEquals(x[key]!.difference({'null'}), y[key]!.difference({'null'}))) {
            problems.add('$path $key real ${x[key]} demo ${y[key]}');
          }
        }
      }

      const page = {'limit': 25, 'offset': 0};
      await compare('platform/me', {}, null, 'GET');
      await compare('platform-users', {}, null, 'GET');
      await compare('authorization/permission-catalog', {}, null, 'GET');
      for (final path in [
        'schools/lookup', 'schools/list', 'schools/with-organizations', 'organizations/list', //
        'creation-invitations/list', 'support/list', 'support/grants', 'activity/list',
        'operations/list', 'notification-deliveries/list', 'integrations/list',
      ]) {
        await compare('platform/$path', page);
      }
      await compare('platform/settings/get', {});
      await compare('platform/metrics/get', {});
      await compare('platform/metrics/attention', {});
      await compare('platform/metrics/deliveries', {'days': 7});
      await compare('platform/metrics/deliveries', {'days': 30});
      await compare(
        'platform/notification-deliveries/inspect',
        {'deliveryId': 'browser-delivery', 'schoolId': 'browser-school'},
        {'deliveryId': 'delivery-0003', 'schoolId': 'school-003'},
      );
      await compare('platform/accounts/inspect', command({'email': Seeded.customer}));
      await compare('platform/accounts/inspect', command({'email': 'unknown@edaya.test'}));
      for (final action in ['school.summary', 'school.structure', 'school.onboarding']) {
        await compare(
          'platform/support/read',
          command({'grantId': real.grant, 'action': action}),
          command({'grantId': 'grant-0', 'action': action}),
        );
      }
      // A field missing on one side may only mean that no record has it.
      problems.where((p) => p.contains(' only in ')).forEach(debugPrint);
      expect(problems.where((p) => !p.contains(' only in ')), isEmpty);
    },
    skip: skipReason,
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    '[admin.filters] every filter the pages offer narrows the answer',
    () async {
      final data = Seeded();
      await data.fill();
      final to = data.admin;
      Future<List<Json>> rows(Future<Object?> list) async =>
          ((await list)! as Map)['items'].cast<Json>() as List<Json>;
      final subject = (await to.me()).subjectId;
      final school = data.school;
      final soon = DateTime.now().add(const Duration(days: 1)).toUtc().toIso8601String();
      Future<void> only(String name, Future<Object?> list, bool Function(Json) fits) async {
        final found = await rows(list);
        expect(found, isNotEmpty, reason: name);
        expect(found.where((r) => !fits(r)), isEmpty, reason: name);
      }

      await only(
        'schools',
        to.listSchools({'search': 'Lycée', 'active': true}),
        (r) => '${r['name']}'.startsWith('Lycée') && r['policy']['active'] == true,
      );
      await only(
        'schools without organization',
        to.listSchoolsWithOrganizations({'organizationId': null}),
        (r) => r['policy']['organizationId'] == null,
      );
      await only(
        'activity by person and school',
        to.listActivity({'actorId': subject, 'schoolId': school}),
        (r) => r['actorId'] == subject && r['schoolId'] == school,
      );
      await only(
        'activity by action',
        to.listActivity({'action': 'support.case.create', 'outcome': 'succeeded'}),
        (r) => r['action'] == 'support.case.create',
      );
      expect(await rows(to.listActivity({'from': soon})), isEmpty);
      expect(await rows(to.listActivity({'outcome': 'denied', 'actorId': 'nobody'})), isEmpty);
      await only(
        'integrations',
        to.listIntegrations({'schoolId': school}),
        (r) => r['schoolId'] == school,
      );
      await only(
        'open cases',
        to.listSupportCases({'unresolved': true}),
        (r) => !const ['resolved', 'closed'].contains(r['status']),
      );
      const sent = {'eventKey': 'incident.recorded', 'recipientKind': 'staff'};
      expect(await rows(to.listNotificationDeliveries({...sent})), hasLength(1));
      for (final other in const [
        {'eventKey': 'grade.published'},
        {'recipientKind': 'guardian'},
        {'recipientId': 'nobody'},
        {'schoolId': 'nowhere'},
        {'channel': 'sms'},
        {'outcome': 'failed'},
      ]) {
        expect(await rows(to.listNotificationDeliveries({...other})), isEmpty, reason: '$other');
      }
      expect(await rows(to.listNotificationDeliveries({'from': soon})), isEmpty);
      // The local server has no jobs, so this only proves the filters are accepted.
      for (final filter in const [
        {'retryable': true},
        {'status': 'dead'},
        {'kind': 'x'},
        {'failureCode': 'x'},
        {'schoolId': 'browser-school'},
      ]) {
        await to.listOperations({...filter, 'to': soon});
      }
    },
    skip: skipReason,
    timeout: const Timeout(Duration(minutes: 1)),
  );
}

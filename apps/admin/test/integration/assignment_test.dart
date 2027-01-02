@Tags(['integration'])
library;

import 'package:edaya_admin/core/scope.dart';
import 'package:edaya_admin/core/session.dart';
import 'package:edaya_api_client/edaya_api_client.dart' show ApiError, PlatformClient;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../support.dart';
import 'server.dart';

void main() {
  testWidgets(
    '[admin.assignment] cancelled, denied and replayed assignments have one effect',
    (tester) async {
      final data = Seeded();
      await tester.runAsync(data.fill);
      final admin = data.admin;
      Future<Json> school() async => (await tester.runAsync(
        () async => (await admin.listSchools({
          'limit': 100,
        })).items.singleWhere((row) => row.id == data.school),
      ))!;
      final before = await school();
      final group = await tester.runAsync(
        () async => (await admin.listOrganizations({
          'ids': [data.organization],
        })).items.single.name,
      );
      const reason = 'Review assignment';
      final reader = PlatformClient(
        transport((await tester.runAsync(() => signIn(Seeded.reader)))!),
      );
      await expectLater(
        reader.updateSchool(
          command({
            'schoolId': data.school,
            'revision': before['revision'],
            'organizationId': data.organization,
            'active': true,
            'reason': reason,
          }),
        ),
        throwsA(isA<ApiError>().having((error) => error.status, 'status', 403)),
      );
      expect(await school(), before);

      await enter(tester, client: _LoseAssignmentResponse());
      tester.element(find.byType(Scaffold).first).nav.open('/schools', {'id': data.school});
      Future<void> press(String text) async {
        await wait(tester, find.text(text));
        await tap(tester, find.text(text).last);
        await idle(tester);
      }

      Future<void> propose() async {
        await press('Change organization');
        await type(tester, 'reason', reason);
        await press('No organization');
        await press(group!);
        expect(find.text(reason), findsOneWidget);
      }

      await propose();
      await press('Cancel');
      await press('Discard');
      expect(await school(), before);
      await propose();
      await press('Save organization');
      await wait(tester, find.textContaining('server cannot be reached'));
      final committed = await school();
      expect(committed['revision'], (before['revision'] as int) + 1);
      expect(committed['policy'], containsPair('organizationId', data.organization));
      expect(committed['policy'], containsPair('active', true));
      expect(find.text(reason), findsOneWidget);
      await press('Save organization');
      await wait(tester, find.text('Organization saved'));
      expect(await school(), committed);
      final records = (await tester.runAsync(
        () => admin.listActivity({
          'action': 'platform.school.update',
          'schoolId': data.school,
          'outcome': 'succeeded',
        }),
      ))!.items;
      expect(records, hasLength(1));
      expect(records.single.resourceId, data.school);
      expect(records.single.reason, reason);
      expect(records.single.actorId, (await tester.runAsync(admin.me))!.subjectId);

      // A stale editor cannot remove the new assignment. The occupied
      // organization cannot be archived until the school has left.
      await tester.runAsync(() async {
        Future<Json> organization() async => (await admin.listOrganizations({
          'ids': [data.organization],
        })).items.single;
        Future<void> archive(Json row, bool archived) async {
          await admin.saveOrganization(
            command({
              'id': data.organization,
              'revision': row['revision'],
              'organization': {
                for (final key in ['name', 'email', 'phone', 'address']) key: row[key],
                'archived': archived,
              },
            }),
          );
        }

        final occupied = await organization();
        final conflict = throwsA(isA<ApiError>().having((e) => e.status, 'status', 409));
        await expectLater(
          admin.updateSchool(
            command({
              'schoolId': data.school,
              'revision': before['revision'],
              'organizationId': null,
              'active': true,
              'reason': 'Outdated assignment',
            }),
          ),
          conflict,
        );
        await expectLater(archive(occupied, true), conflict);
        expect(await organization(), occupied);
      });
      expect(await school(), committed);
      await press('Change organization');
      await press(group!);
      await press('No organization');
      await type(tester, 'reason', 'Leave organization');
      await press('Save organization');
      await wait(tester, find.text('Organization saved'));
      final cleared = await school();
      expect(cleared['policy']['organizationId'], isNull);
      expect(cleared['policy']['active'], isTrue);
      expect(cleared['revision'], (committed['revision'] as int) + 1);
    },
    skip: skipReason != null,
    timeout: const Timeout(Duration(minutes: 3)),
  );
}

/// Lose the first successful reply after Rust has committed the assignment.
class _LoseAssignmentResponse extends http.BaseClient {
  final _inner = http.Client();
  bool _lost = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await _inner.send(request);
    if (!_lost &&
        request.url.path == '/core/platform/schools/update' &&
        response.statusCode == 200) {
      _lost = true;
      await response.stream.drain<void>();
      throw http.ClientException('Lost response');
    }
    return response;
  }

  @override
  void close() => _inner.close();
}

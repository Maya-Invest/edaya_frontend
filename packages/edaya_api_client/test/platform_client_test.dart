import 'dart:convert';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'School lookup models preserve nested rows, pagination and nulls',
    () async {
      final client = PlatformClient(
        HttpTransport(
          baseUrl: 'https://api.example.test',
          client: MockClient((request) async {
            expect(jsonDecode(request.body), {'search': 'demo', 'offset': 5});
            return http.Response(
              jsonEncode({
                'items': [
                  {
                    'id': 'school',
                    'city': null,
                    'name': 'Demo',
                    'shortName': 'D',
                    'country': 'CI',
                  },
                ],
                'total': 9,
                'offset': 5,
              }),
              200,
            );
          }),
        ),
      );
      final result = await client.lookupSchools({
        'search': 'demo',
        'offset': 5,
      });
      expect(result.total, 9);
      expect(result.items.single.city, isNull);
      expect(result.items.single.name, 'Demo');
      expect(result.offset, 5);
    },
  );

  test(
    'Mutation failures preserve status and conflict code without replay',
    () async {
      var requests = 0;
      final client = PlatformClient(
        HttpTransport(
          baseUrl: 'https://api.example.test',
          client: MockClient((request) async {
            requests++;
            return http.Response('{"code":"ADMIN_REVISION_CONFLICT"}', 409);
          }),
        ),
      );
      await expectLater(
        client.updateSettings({'revision': 1}),
        throwsA(
          isA<ApiError>().having((e) => e.status, 'status', 409).having(
            (e) => e.body,
            'body',
            {'code': 'ADMIN_REVISION_CONFLICT'},
          ),
        ),
      );
      expect(requests, 1);
    },
  );
  test(
    'Platform requests carry bearer and actor only, and retain array responses and encoded path parameters',
    () async {
      final requests = <http.Request>[];
      final client = PlatformClient(
        HttpTransport(
          baseUrl: 'https://api.example.test',
          getActorKind: () => 'teacher',
          getActorId: () => 'profile',
          getSchoolId: () => 'school',
          getAcademicYearId: () => 'year',
          getAccessToken: ({required resource}) async => 'test-bearer',
          client: MockClient((r) async {
            requests.add(r);
            expect(r.headers['X-Actor-Kind'], 'platform');
            expect(r.headers['Authorization'], 'Bearer test-bearer');
            for (final key in [
              'Cookie',
              'X-Actor-Id',
              'X-School-Id',
              'X-Academic-Year-Id',
            ]) {
              expect(r.headers[key], isNull);
            }
            return http.Response(
              r.url.path == '/core/platform-users'
                  ? '[{"id":"example"}]'
                  : '{}',
              200,
            );
          }),
        ),
      );
      expect((await client.list()).single.id, 'example');
      await client.deactivate('one/two', {'revision': 2});
      await client.permissionCatalog();
      await client.listNotificationDeliveries({'limit': 25});
      expect(requests.map((r) => r.method), ['GET', 'POST', 'GET', 'POST']);
      expect(requests[1].url.path, '/core/platform-users/one%2Ftwo/deactivate');
      expect(jsonDecode(requests[1].body), {'revision': 2});
      expect(requests[2].url.path, '/core/authorization/permission-catalog');
      expect(
        requests[3].url.path,
        '/core/platform/notification-deliveries/list',
      );
    },
  );
}

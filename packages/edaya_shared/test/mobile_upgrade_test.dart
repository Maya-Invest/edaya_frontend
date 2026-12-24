import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/src/app/mobile_upgrade.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'installed_build.dart';

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test(
    'Guardian reports its installed Play version code without credentials before login',
    () async {
      installed(TargetPlatform.android, '1000041');
      late http.Request request;
      final required = await http.runWithClient(
        () => requiresMobileUpgrade(DemoRole.guardian),
        () => MockClient((incoming) async {
          request = incoming;
          return http.Response(
            '{}',
            200,
            headers: {'x-edaya-upgrade-minimum': '1000042'},
          );
        }),
      );
      expect(required, isTrue);
      expect(request.method, 'GET');
      expect(
        request.url.toString(),
        'https://staging.api.edayaplus.com/auth/edaya/methods',
      );
      expect(request.followRedirects, isFalse);
      expect(request.headers['X-Edaya-Client'], 'native');
      expect(request.headers['X-Edaya-App'], 'guardian');
      expect(request.headers['X-Edaya-Platform'], 'android');
      expect(request.headers['X-Edaya-Build'], '1000041');
      expect(request.headers['Authorization'], isNull);
      expect(request.headers['Cookie'], isNull);
    },
  );

  test(
    'Teacher decodes signed Apple build 2.3.4 into allocation 10304',
    () async {
      installed(TargetPlatform.iOS, '2.3.4');
      late http.Request request;
      final required = await http.runWithClient(
        () => requiresMobileUpgrade(DemoRole.teacher),
        () => MockClient((incoming) async {
          request = incoming;
          return http.Response(
            '{}',
            200,
            headers: {'x-edaya-upgrade-minimum': '10305'},
          );
        }),
      );
      expect(required, isTrue);
      expect(request.headers['X-Edaya-App'], 'teacher');
      expect(request.headers['X-Edaya-Platform'], 'ios');
      expect(request.headers['X-Edaya-Build'], '10304');
    },
  );

  test(
    'a missing, malformed or unsupported build skips version reporting',
    () async {
      final sent = <http.Request>[];
      for (final (platform, raw) in [
        (TargetPlatform.android, ''),
        (TargetPlatform.android, '0'),
        (TargetPlatform.android, '-1'),
        (TargetPlatform.android, '001'),
        (TargetPlatform.android, '2.3.4'),
        (TargetPlatform.android, '2147483648'),
        (TargetPlatform.iOS, '1.0.0'),
        (TargetPlatform.iOS, '2.100.4'),
        (TargetPlatform.linux, '1'),
      ]) {
        installed(platform, raw);
        expect(
          await http.runWithClient(
            () => requiresMobileUpgrade(DemoRole.guardian),
            () => MockClient((request) async {
              sent.add(request);
              return http.Response('{}', 200);
            }),
          ),
          isFalse,
        );
      }
      expect(sent, isEmpty);
    },
  );

  test(
    'exact, newer, unavailable and malformed decisions never block sign-in',
    () async {
      installed(TargetPlatform.android, '42');
      for (final (status, minimum) in [
        (200, '42'),
        (200, '41'),
        (200, null),
        (200, '0043'),
        (200, '43, 99'),
        (200, '0xff'),
        (200, '2147483648'),
        (302, '43'),
        (503, '43'),
      ]) {
        expect(
          await http.runWithClient(
            () => requiresMobileUpgrade(DemoRole.guardian),
            () => MockClient(
              (_) async => http.Response(
                '{}',
                status,
                headers: {'x-edaya-upgrade-minimum': ?minimum},
              ),
            ),
          ),
          isFalse,
          reason: '$status minimum $minimum',
        );
      }
      expect(
        await http.runWithClient(
          () => requiresMobileUpgrade(DemoRole.guardian),
          () => MockClient((_) async => throw http.ClientException('offline')),
        ),
        isFalse,
      );
    },
  );
}

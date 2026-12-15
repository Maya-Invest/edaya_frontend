import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Push extends Fake implements PushNotificationService {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    ApiBaseUrlConfig.configure(appDefaultUrl: ApiBaseUrlConfig.stagingUrl);
  });

  test(
    'only a production API can be selected for a production invitation',
    () async {
      ApiBaseUrlConfig.configure(appDefaultUrl: ApiBaseUrlConfig.productionUrl);
      await ApiBaseUrlConfig.load();
      await ApiBaseUrlConfig.selectInvitationBackend('1');
      await ApiBaseUrlConfig.load();
      expect(ApiBaseUrlConfig.authBaseUrl, ApiBaseUrlConfig.rustProductionUrl);
      await ApiBaseUrlConfig.selectInvitationBackend('0');
      expect(ApiBaseUrlConfig.apiBaseUrl, ApiBaseUrlConfig.productionUrl);
    },
  );

  test('a local integration build keeps using its fixture server', () async {
    ApiBaseUrlConfig.configure(appDefaultUrl: ApiBaseUrlConfig.localUrl);
    await ApiBaseUrlConfig.load();
    await ApiBaseUrlConfig.selectInvitationBackend('1');
    expect(ApiBaseUrlConfig.apiBaseUrl, ApiBaseUrlConfig.localUrl);
  });

  test(
    'switch before verification, dropping credentials only on origin changes',
    () async {
      await ApiBaseUrlConfig.load();
      final requests = <Uri>[];
      final auth = AuthClient(
        baseUrl: ApiBaseUrlConfig.baseUrl,
        baseUrlProvider: () => ApiBaseUrlConfig.authBaseUrl,
        client: MockClient((request) async {
          requests.add(request.url);
          return http.Response('{"kind":"guardian","action":"register"}', 200);
        }),
      );
      final scope = LevitTestScope();
      addTearDown(scope.close);
      final storage = AuthSessionStorage();
      final refresh = scope.put(() => EdayaRouterRefresh());
      final session = scope.put(
        () => AppSessionController(
          authClient: auth,
          sessionStorage: storage,
          pushNotifications: _Push(),
          routerRefresh: refresh,
          validateGrants: (_) => null,
          unauthorizedProfileMessage: () => '',
        ),
      );
      final pending = PendingInvitationStore()..token = 'previous';
      auth.restoreRenewalCredential('old-session');
      await storage.persist(auth);
      await session.prepareInvitation(
        Uri.parse('/invite/teacher/a?b=0'),
        pending,
      );
      expect(auth.renewalCredential, 'old-session');
      expect(pending.token, 'previous');
      await session.prepareInvitation(
        Uri.parse('/invite/guardian/b?b=1'),
        pending,
      );
      expect(auth.renewalCredential, isNull);
      expect(pending.token, isNull);
      expect(await storage.isLoggedOut(), isTrue);
      await auth.verifyInvitation('first-token');
      expect(requests.single.origin, ApiBaseUrlConfig.rustStagingUrl);
      await ApiBaseUrlConfig.load();
      expect(ApiBaseUrlConfig.apiBaseUrl, ApiBaseUrlConfig.rustStagingUrl);
      await session.prepareInvitation(
        Uri.parse('/invite/teacher/c?b=0'),
        pending,
      );
      await auth.verifyInvitation('second-token');
      expect(requests.last.origin, ApiBaseUrlConfig.stagingUrl);
      expect(ApiBaseUrlConfig.hasOverride, isFalse);
    },
  );
}

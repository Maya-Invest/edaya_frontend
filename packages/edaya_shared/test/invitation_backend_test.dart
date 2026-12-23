import 'package:edaya_auth/edaya_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'pre-cutover credentials and school selection require one fresh sign-in even on the same host',
    () async {
      const url = 'https://staging.api.edayaplus.com';
      SharedPreferences.setMockInitialValues({
        'edaya_selected_actor_id': 'old',
        'edaya_selected_school_id': 'old-school',
        'edaya_selected_actor_kind': 'teacher',
      });
      FlutterSecureStorage.setMockInitialValues({
        'edaya_auth_renewal_origin_v1': url,
        'edaya_auth_renewal_v1': 'stale',
      });
      final storage = AuthSessionStorage();
      final client = AuthClient(baseUrl: url);
      await storage.restoreInto(client);
      expect(client.renewalCredential, isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('edaya_selected_school_id'), isNull);
      expect(prefs.getString('edaya_selected_actor_id'), isNull);
      expect(prefs.getString('edaya_selected_actor_kind'), isNull);
      client.restoreRenewalCredential('fresh');
      await storage.persist(client);
      await prefs.setString('edaya_selected_actor_id', 'current');
      final next = AuthClient(baseUrl: url);
      await storage.restoreInto(next);
      expect(next.renewalCredential, 'fresh');
      expect(prefs.getString('edaya_selected_actor_id'), 'current');
      await storage.restoreInto(AuthClient(baseUrl: 'http://localhost:9999'));
      expect(prefs.getString('edaya_selected_actor_id'), isNull);
    },
  );

  test('production ignores stale choices on launch and restart', () async {
    SharedPreferences.setMockInitialValues({
      'edaya_api_base_url': 'http://localhost:9999',
      'edaya_production_invitation_backend': '1',
    });
    ApiBaseUrlConfig.configure(appDefaultUrl: ApiBaseUrlConfig.productionUrl);
    await ApiBaseUrlConfig.load();
    expect(
      await ApiBaseUrlConfig.saveOverride('https://staging.api.edayaplus.com'),
      isFalse,
    );
    await ApiBaseUrlConfig.load();
    expect(ApiBaseUrlConfig.authBaseUrl, 'https://api.edayaplus.com');
    expect(ApiBaseUrlConfig.apiBaseUrl, 'https://api.edayaplus.com');
  });
}

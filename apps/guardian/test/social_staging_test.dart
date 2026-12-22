import 'dart:convert';
import 'dart:io';
import 'package:edaya_shared/src/config/api_base_url_config.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Guardian social QA build uses the Rust staging endpoint', () async {
    final config = jsonDecode(
      File('tool/social-staging.json').readAsStringSync(),
    );
    expect(config['API_URL'], ApiBaseUrlConfig.rustStagingUrl);
    expect(config['PRODUCTION'], false);
    expect(config['PIN_SOCIAL_STAGING'], true);
    if (const bool.fromEnvironment('PIN_SOCIAL_STAGING')) {
      SharedPreferences.setMockInitialValues({
        'edaya_api_base_url': ApiBaseUrlConfig.stagingUrl,
      });
      await ApiBaseUrlConfig.load();
      expect(ApiBaseUrlConfig.authBaseUrl, ApiBaseUrlConfig.rustStagingUrl);
      expect(ApiBaseUrlConfig.invitationTarget('0'), isNull);
      expect(
        await ApiBaseUrlConfig.saveOverride(ApiBaseUrlConfig.stagingUrl),
        false,
      );
    }
  });
}

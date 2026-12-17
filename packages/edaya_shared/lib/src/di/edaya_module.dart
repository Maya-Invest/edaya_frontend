import '../demo/demo_host.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../config/api_base_url_config.dart';
import '../features/settings/app_settings_controller.dart';

/// Registers shared EDaya clients in the Levit scope.
void registerEdayaDependencies(
  LevitScope scope, {
  required CookieJar cookieJar,
  bool enableTestOtpInDebug = false,
}) {
  scope.put<AppSettingsController>(
    () => AppSettingsController(
      initial: scope.findOrNull<DemoModeController>()?.settings,
    ),
  );
  scope.put<CookieJar>(() => cookieJar);
  scope.put<AuthClient>(
    () => AuthClient(
      baseUrl: ApiBaseUrlConfig.authBaseUrl,
      baseUrlProvider: () => ApiBaseUrlConfig.authBaseUrl,
      client: createEdayaHttpClient(),
      cookieJar: cookieJar,
      enableTestOtpInDebug: enableTestOtpInDebug,
    ),
  );
}

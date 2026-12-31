import 'package:edaya_shared/web_api_settings.dart';
import 'package:flutter/foundation.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'workspace.dart';
import 'browser.dart' as browser;
import 'storage.dart';

final staffApi = WebApiTargets(
  inspecting: const bool.fromEnvironment('STAFF_INSPECT'),
  read: () => preference('environment'),
);
String get apiUrl => staffApi.origin;

/// Test builds only. The page starts again against the chosen server.
void switchStaffApi(String name) {
  if (!staffApi.targets.containsKey(name)) return;
  remember('environment', name == 'configured' ? null : name);
  browser.reload();
}

String rustOrigin(String value) {
  final uri = Uri.parse(value);
  if (uri.hasAuthority &&
      uri.userInfo.isEmpty &&
      uri.origin == value &&
      (const ['https://api.edayaplus.com', 'https://staging.api.edayaplus.com'].contains(value) ||
          (!kReleaseMode &&
              uri.scheme == 'http' &&
              const ['127.0.0.1', 'localhost'].contains(uri.host)))) {
    return value;
  }
  throw ArgumentError('Expected an EDAYA Rust API origin');
}

SchoolClient schoolClient(AuthClient auth, [Membership? member, String? year]) => SchoolClient(
  HttpTransport(
    baseUrl: auth.baseUrl,
    client: auth.businessHttpClient,
    getAccessToken: auth.getAccessToken,
    invalidateAccessToken: auth.invalidateAccessToken,
    getSchoolId: () => member?.school,
    getAcademicYearId: () => year,
    getActorId: () => member?.actor,
    getActorKind: () => member == null ? null : 'staff',
  ),
);

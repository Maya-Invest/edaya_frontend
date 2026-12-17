import 'package:edaya_shared/web_api_settings.dart';
import 'package:flutter/foundation.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'preferences.dart';

final staffApi = WebApiTargets(
  inspecting: const bool.fromEnvironment('STAFF_INSPECT'),
  read: () => preference('api-target'),
);
String get apiUrl => staffApi.origin;

String rustOrigin(String value) {
  final uri = Uri.parse(value);
  if (uri.hasAuthority &&
      uri.userInfo.isEmpty &&
      uri.origin == value &&
      ((value == apiUrl &&
              const [
                'https://api.edayaplus.com',
                'https://staging.api.edayaplus.com',
              ].contains(value)) ||
          const [
            'https://api-rs.edayaplus.com',
            'https://staging.api-rs.edayaplus.com',
          ].contains(value) ||
          (!kReleaseMode &&
              uri.scheme == 'http' &&
              const ['127.0.0.1', 'localhost'].contains(uri.host)))) {
    return value;
  }
  throw ArgumentError('Expected an EDAYA Rust API origin');
}

SchoolClient schoolClient(
  AuthClient auth, [
  Membership? member,
  String? year,
]) => SchoolClient(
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

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

import '../config/api_base_url_config.dart';
import '../demo/demo_store.dart';

/// Public discovery is independent of the account, cookies and API tokens.
Future<bool> requiresMobileUpgrade(DemoRole role) async {
  final platform = defaultTargetPlatform;
  if (kIsWeb ||
      (platform != TargetPlatform.android && platform != TargetPlatform.iOS)) {
    return false;
  }
  final client = http.Client();
  try {
    return await _discover(
      client,
      role,
      platform,
    ).timeout(const Duration(seconds: 4));
  } on Exception {
    return false;
  } finally {
    client.close();
  }
}

Future<bool> _discover(
  http.Client client,
  DemoRole role,
  TargetPlatform platform,
) async {
  final info = await PackageInfo.fromPlatform();
  final build = _installedBuild(platform, info.buildNumber);
  if (build == null) return false;
  final origin = Uri.parse(ApiBaseUrlConfig.authBaseUrl);
  final request = http.Request('GET', origin.resolve('/auth/edaya/methods'))
    ..followRedirects = false
    ..headers.addAll({
      'X-Edaya-Client': 'native',
      'X-Edaya-App': role.name,
      'X-Edaya-Platform': platform.name.toLowerCase(),
      'X-Edaya-Build': build.toString(),
    });
  final response = await client.send(request);
  await response.stream.drain<void>();
  final minimum = _decimal(response.headers['x-edaya-upgrade-minimum']);
  return response.statusCode == 200 && minimum != null && build < minimum;
}

// Reverse the CFBundleVersion encoding in tooling/apple/release.rb.
// Direct Flutter builds and Android versionCode use single decimal numbers.
int? _installedBuild(TargetPlatform platform, String raw) {
  if (platform == TargetPlatform.iOS && raw.contains('.')) {
    final match = RegExp(
      r'^([1-9][0-9]{0,3})\.([0-9]{1,2})\.([0-9]{1,2})$',
    ).firstMatch(raw);
    if (match == null) return null;
    final allocation =
        (int.parse(match[1]!) - 1) * 10000 +
        int.parse(match[2]!) * 100 +
        int.parse(match[3]!);
    return allocation > 0 ? allocation : null;
  }
  return _decimal(raw);
}

int? _decimal(String? value) {
  if (value == null || !RegExp(r'^[1-9][0-9]{0,9}$').hasMatch(value)) {
    return null;
  }
  final parsed = int.parse(value);
  return parsed <= 2147483647 ? parsed : null;
}

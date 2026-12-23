import 'dart:io';

import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/src/app/mobile_upgrade.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'installed_build.dart';

void main() {
  final origin = Platform.environment['EDAYA_UPGRADE_TEST_ORIGIN'];
  test(
    'Rust enables only Guardian Android below build 42',
    () async {
      final endpoint = Uri.parse(origin!);
      expect(endpoint.scheme, 'http');
      expect(endpoint.host, '127.0.0.1');
      expect(endpoint.origin, origin);
      SharedPreferences.setMockInitialValues({
        'edaya_api_base_url': 'https://staging.api-rs.edayaplus.com',
      });
      ApiBaseUrlConfig.configure(appDefaultUrl: origin);
      await ApiBaseUrlConfig.load();
      expect(ApiBaseUrlConfig.baseUrl, origin);
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      for (final (role, platform, build, required) in [
        (DemoRole.guardian, TargetPlatform.android, '41', true),
        (DemoRole.guardian, TargetPlatform.android, '42', false),
        (DemoRole.guardian, TargetPlatform.android, '43', false),
        (DemoRole.guardian, TargetPlatform.iOS, '1.0.41', false),
        (DemoRole.teacher, TargetPlatform.android, '41', false),
        (DemoRole.teacher, TargetPlatform.iOS, '1.0.41', false),
      ]) {
        installed(platform, build);
        expect(
          await requiresMobileUpgrade(role),
          required,
          reason: '$role $platform $build',
        );
      }
    },
    skip: origin == null
        ? 'Requires isolated Rust mobile policy fixture'
        : false,
  );
}

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

void installed(TargetPlatform platform, String build) {
  debugDefaultTargetPlatformOverride = platform;
  PackageInfo.setMockInitialValues(
    appName: 'EDaya',
    packageName: 'ca.mayainvest.edaya.guardian',
    version: '1.0.0',
    buildNumber: build,
    buildSignature: '',
  );
}

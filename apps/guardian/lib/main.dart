import 'package:timezone/data/latest.dart' as tzdata;
import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'app/prototype_app_root.dart';
import 'demo/demo_school_week.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'firebase_options.dart';

@pragma('vm:entry-point')
Future<void> guardianFcmBackgroundHandler(RemoteMessage message) {
  return handleEdayaFcmBackgroundMessage(
    message,
    firebaseOptions: DefaultFirebaseOptions.currentPlatform,
    notificationConfig: PushNotificationConfigs.guardian,
  );
}

//

Future<void> main() => launch();

Future<void> launch({
  DemoStore? inspectedDemo,
  Future<void> Function()? stopInspection,
}) async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  // Phones ask for semantics when needed. A browser cannot, so its assistive
  // tools and tests would find an empty page.
  if (kIsWeb) binding.ensureSemantics();
  tzdata.initializeTimeZones();
  DemoStore.extendSeed = withSchoolWeek;
  final demo = inspectedDemo ?? await DemoStore.resume(DemoRole.guardian);
  Future<void> prepareLive() async {
    configureEdayaFcm(
      firebaseOptions: DefaultFirebaseOptions.currentPlatform,
      notificationConfig: PushNotificationConfigs.guardian,
    );
    FirebaseMessaging.onBackgroundMessage(guardianFcmBackgroundHandler);
    if (Firebase.apps.isEmpty)
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
  }

  if (demo == null) await prepareLive();
  ApiBaseUrlConfig.configure(appDefaultUrl: ApiBaseUrlConfig.stagingUrl);
  await ApiBaseUrlConfig.load();
  final settings = await AppSettingsController.preload(
    prefix: demo?.prefix ?? '',
  );
  LevitFlutter.ensureInitialized();
  await initializeDateFormatting();
  runApp(
    DemoHost(
      role: DemoRole.guardian,
      initial: demo,
      stopInspection: stopInspection,
      settings: settings,
      prepareLive: prepareLive,
      builder: (local) => PrototypeAppRoot(demo: local),
    ),
  );
}

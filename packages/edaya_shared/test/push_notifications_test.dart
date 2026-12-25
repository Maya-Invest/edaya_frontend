import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('iOS push registration', () {
    late _Messaging messaging;
    late _SchoolClient school;
    late FcmPushNotificationService service;

    setUp(() {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      SharedPreferences.setMockInitialValues({});
      messaging = _Messaging();
      school = _SchoolClient();
      service = FcmPushNotificationService(
        schoolClientFactory: () => school,
        config: PushNotificationConfigs.guardian,
        messaging: messaging,
        localNotificationsPlugin: _LocalNotifications(),
      );
    });
    tearDown(() async {
      await service.dispose();
      await messaging.refreshes.close();
      debugDefaultTargetPlatformOverride = null;
    });

    test('waits for APNs and retries a failed school registration', () async {
      school.failures = 1;
      await service.registerForAuthenticatedUser();
      expect(messaging.tokenRequests, 0);
      expect(messaging.isAutoInitEnabled, false);
      expect(school.tokens, isEmpty);

      messaging.apnsToken = 'apns';
      await school.registered.future.timeout(const Duration(seconds: 5));
      expect(school.tokens, ['fcm', 'fcm']);
    });

    test(
      'denied permission does not request a token or register a device',
      () async {
        messaging.apnsToken = 'apns';
        messaging.permission = AuthorizationStatus.denied;
        await service.registerForAuthenticatedUser();
        expect(messaging.tokenRequests, 0);
        expect(messaging.isAutoInitEnabled, isFalse);
        expect(school.tokens, isEmpty);
      },
    );

    test(
      'serializes token changes and removes the same installation on logout',
      () async {
        messaging.apnsToken = 'apns';
        await service.registerForAuthenticatedUser();
        messaging.refreshes
          ..add('fcm')
          ..add('rotated')
          ..add('rotated');
        await school.rotated.future.timeout(const Duration(seconds: 5));
        await service.unregister();
        messaging.refreshes.add('after-sign-out');
        await Future<void>.delayed(Duration.zero);
        expect(school.tokens, ['fcm', 'rotated']);
        expect(school.installations.toSet(), hasLength(1));
        expect(school.removed, [school.installations.first]);
        expect(messaging.deleted, isTrue);
        expect(messaging.isAutoInitEnabled, isFalse);
      },
    );

    test('sign-out cancels registration while APNs is pending', () async {
      await service.registerForAuthenticatedUser();
      await service.unregister();
      messaging.apnsToken = 'apns';
      await Future<void>.delayed(const Duration(milliseconds: 350));

      expect(messaging.tokenRequests, 0);
      expect(messaging.isAutoInitEnabled, false);
      expect(school.tokens, isEmpty);
    });
  });

  group('Android background messages', () {
    const channel = MethodChannel('dexterous.com/flutter/local_notifications');
    late List<String?> shown;

    setUp(() async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      SharedPreferences.setMockInitialValues({});
      setupFirebaseCoreMocks();
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      shown = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'show') {
              shown.add((call.arguments as Map)['title'] as String?);
            }
            return call.method == 'initialize' ? true : null;
          });
    });
    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      debugDefaultTargetPlatformOverride = null;
    });

    Future<void> receive(RemoteMessage message) =>
        handleEdayaFcmBackgroundMessage(
          message,
          firebaseOptions: const FirebaseOptions(
            apiKey: 'key',
            appId: 'app',
            messagingSenderId: 'sender',
            projectId: 'project',
          ),
          notificationConfig: PushNotificationConfigs.teacher,
        );

    test('leaves a notification that Android already displayed', () async {
      await receive(
        const RemoteMessage(
          notification: RemoteNotification(title: 'Trip', body: 'At nine'),
          data: {'deliveryId': 'delivery'},
        ),
      );
      expect(shown, isEmpty);
    });

    test('displays a data-only message once', () async {
      await receive(
        const RemoteMessage(data: {'title': 'Trip', 'body': 'At nine'}),
      );
      expect(shown, ['Trip']);
    });
  });

  test('resolveNotificationDisplayContent prefers notification payload', () {
    final content = resolveNotificationDisplayContent(
      const RemoteMessage(
        notification: RemoteNotification(title: 'Hello', body: 'World'),
      ),
    );

    expect(content?.title, 'Hello');
    expect(content?.body, 'World');
  });

  test('resolveNotificationDisplayContent falls back to data payload', () {
    final content = resolveNotificationDisplayContent(
      const RemoteMessage(
        data: {'title': 'Announcement', 'body': 'School is closed tomorrow'},
      ),
    );

    expect(content?.title, 'Announcement');
    expect(content?.body, 'School is closed tomorrow');
  });

  test('resolveNotificationDisplayContent decodes nested payload json', () {
    final content = resolveNotificationDisplayContent(
      const RemoteMessage(
        data: {'payload': '{"title":"Nested","body":"From Novu"}'},
      ),
    );

    expect(content?.title, 'Nested');
    expect(content?.body, 'From Novu');
  });
}

class _SchoolClient extends Fake implements SchoolClient {
  final registered = Completer<void>();
  final tokens = <String>[];
  final rotated = Completer<void>();
  final installations = <String>[];
  final removed = <String>[];
  int failures = 0;

  @override
  Future<Map<String, dynamic>> runCommand(
    String publicName,
    Map<String, dynamic> payload,
  ) async {
    if (publicName == 'unregister-push-device') {
      removed.add(payload['installationId'] as String);
      return {};
    }
    expect(publicName, 'register-push-device');
    installations.add(payload['installationId'] as String);
    tokens.add(payload['token'] as String);
    if (failures > 0) {
      failures--;
      throw StateError('Registration temporarily unavailable');
    }
    if (!registered.isCompleted) registered.complete();
    if (tokens.last == 'rotated' && !rotated.isCompleted) rotated.complete();
    return {};
  }
}

class _Messaging extends Fake implements FirebaseMessaging {
  String? apnsToken;
  int tokenRequests = 0;

  @override
  bool isAutoInitEnabled = false;

  @override
  Future<void> setAutoInitEnabled(bool enabled) async {
    isAutoInitEnabled = enabled;
  }

  @override
  Future<String?> getAPNSToken() async => apnsToken;

  @override
  Future<String?> getToken({
    String? vapidKey,
    String? serviceWorkerScriptPath,
  }) async {
    tokenRequests++;
    expect(apnsToken, isNotNull);
    return 'fcm';
  }

  @override
  Stream<String> get onTokenRefresh => refreshes.stream;

  final refreshes = StreamController<String>.broadcast(sync: true);
  AuthorizationStatus permission = AuthorizationStatus.authorized;
  bool deleted = false;

  @override
  Future<void> deleteToken() async {
    deleted = true;
  }

  @override
  Future<RemoteMessage?> getInitialMessage() async => null;

  @override
  Future<NotificationSettings> requestPermission({
    bool alert = true,
    bool announcement = false,
    bool badge = true,
    bool carPlay = false,
    bool criticalAlert = false,
    bool provisional = false,
    bool sound = true,
    bool providesAppNotificationSettings = false,
  }) async => NotificationSettings(
    alert: AppleNotificationSetting.enabled,
    announcement: AppleNotificationSetting.disabled,
    authorizationStatus: permission,
    badge: AppleNotificationSetting.enabled,
    carPlay: AppleNotificationSetting.disabled,
    criticalAlert: AppleNotificationSetting.disabled,
    lockScreen: AppleNotificationSetting.enabled,
    notificationCenter: AppleNotificationSetting.enabled,
    providesAppNotificationSettings: AppleNotificationSetting.disabled,
    showPreviews: AppleShowPreviewSetting.always,
    sound: AppleNotificationSetting.enabled,
    timeSensitive: AppleNotificationSetting.disabled,
  );

  @override
  Future<void> setForegroundNotificationPresentationOptions({
    bool alert = false,
    bool badge = false,
    bool sound = false,
  }) async {}
}

class _LocalNotifications extends Fake
    implements FlutterLocalNotificationsPlugin {
  @override
  Future<bool?> initialize({
    required InitializationSettings settings,
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback?
    onDidReceiveBackgroundNotificationResponse,
  }) async => true;
}

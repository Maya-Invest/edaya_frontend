import 'dart:async';
import '../../demo/demo_store.dart';

import 'package:edaya_auth/edaya_auth.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../push/push_notifications.dart';
import 'app_session_controller.dart';
import 'auth_session_storage.dart';

/// Restores persisted renewal credentials and validates the session on startup.
class AppBootstrapController extends LevitController with LevitTasksMixin {
  AppBootstrapController({
    required AuthClient authClient,
    required AuthSessionStorage sessionStorage,
    required AppSessionController session,
    required PushNotificationService pushNotifications,
    required Future<void> Function() initializeAuthenticatedContext,
    Future<void> Function()? beforeRestore,
    this.skipAnonymousNativeRestore = false,
  }) : _authClient = authClient,
       _sessionStorage = sessionStorage,
       _session = session,
       _pushNotifications = pushNotifications,
       _initializeAuthenticatedContext = initializeAuthenticatedContext,
       _beforeRestore = beforeRestore;

  final bool skipAnonymousNativeRestore;
  final AuthClient _authClient;
  final AuthSessionStorage _sessionStorage;
  final AppSessionController _session;
  final PushNotificationService _pushNotifications;
  final Future<void> Function() _initializeAuthenticatedContext;
  final Future<void> Function()? _beforeRestore;

  final _isReady = LxVar(false);
  late final isReady = _isReady.asReadable;

  @override
  void onInit() {
    super.onInit();

    unawaited(runLatestOrNull<void>('bootstrap', (_) => _bootstrap()));
  }

  Future<void> _bootstrap() async {
    try {
      if (_pushNotifications is! FcmPushNotificationService)
        await _pushNotifications.initialize();
      await _beforeRestore?.call();
      if (isClosed || scope?.isClosing == true) return;
      if (_authClient is! DemoAuthClient)
        await _sessionStorage.restoreInto(_authClient);
      if (isClosed || scope?.isClosing == true) return;
      if (skipAnonymousNativeRestore &&
          !edayaHttpUsesBrowserCredentials &&
          _authClient.renewalCredential == null)
        return;
      await _session.restoreSession();
      if (isClosed || scope?.isClosing == true) return;
      if (_session.isAuthenticated) {
        await _initializeAuthenticatedContext();
        if (isClosed || scope?.isClosing == true) return;
        await _pushNotifications.consumePendingNavigation();
      }
    } finally {
      _isReady.value = true;
    }
  }
}

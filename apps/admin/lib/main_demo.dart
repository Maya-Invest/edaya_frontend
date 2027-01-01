import 'dart:async';

import 'package:edaya_auth/edaya_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'app/app.dart';
import 'core/scope.dart';
import 'core/session.dart';
import 'demo/demo_api.dart';
import 'demo/demo_auth.dart';

/// The whole product over invented data. Nothing leaves the browser.
///
/// `?as=support` opens it with a support agent's permissions.
Future<void> main() async {
  LevitFlutter.ensureInitialized();
  setUrlStrategy(PathUrlStrategy(BrowserPlatformLocation(), true));
  WidgetsFlutterBinding.ensureInitialized().ensureSemantics();
  await Future.wait([initializeDateFormatting('fr'), initializeDateFormatting('en')]);
  final limited = Uri.base.queryParameters['as'] == 'support';
  final signedOut = Uri.base.path.endsWith('/login');
  runApp(
    LScope(
      name: 'admin-demo',
      configure: (scope) => configureServices(scope, () {
        final session = Session(
          AuthClient(
            baseUrl: 'http://demo.localhost',
            client: demoAuthClient(signedIn: !signedOut),
          ),
          transport: DemoApi(
            permissions: limited
                ? const {
                    'PLATFORM_SUPPORT_READ', 'PLATFORM_SUPPORT_MANAGE', //
                    'PLATFORM_SCHOOL_READ',
                  }
                : null,
          ),
        );
        unawaited(session.restore());
        return session;
      }),
      child: const AdminApp(banner: 'DEMO'),
    ),
  );
}

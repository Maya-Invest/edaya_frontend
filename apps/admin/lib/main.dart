import 'dart:async';

import 'package:edaya_auth/edaya_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'app/app.dart';
import 'core/api_target.dart';
import 'core/scope.dart';
import 'core/session.dart';

Future<void> main() async {
  LevitFlutter.ensureInitialized();
  setUrlStrategy(PathUrlStrategy(BrowserPlatformLocation(), true));
  WidgetsFlutterBinding.ensureInitialized().ensureSemantics();
  await Future.wait([initializeDateFormatting('fr'), initializeDateFormatting('en')]);
  runApp(
    LScope(
      name: 'admin',
      configure: (scope) => configureServices(scope, () {
        final session = Session(
          AuthClient(baseUrl: ApiTarget.origin, client: createEdayaHttpClient()),
        );
        unawaited(session.restore());
        return session;
      }),
      child: const AdminApp(),
    ),
  );
}

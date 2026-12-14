import 'dart:async';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'app/admin_app.dart';
import 'session.dart';
import 'stub.dart' if (dart.library.js_interop) 'browser.dart' as browser;

export 'app/admin_app.dart' show AdminApp;
export 'app/workspace.dart' show Workspace;
export 'routing/routes.dart' show menu, filters;
export 'shared/editors/editor.dart' show Editor;
export 'shared/localization/labels.dart' show permissionLabels;
export 'features/settings/settings.dart' show settingsSections, mergeSettings;

void main() {
  LevitFlutter.ensureInitialized();
  usePathUrlStrategy();
  WidgetsFlutterBinding.ensureInitialized().ensureSemantics();

  runApp(
    LScope(
      name: 'admin',
      configure: (scope) {
        final session = scope.put<AdminSession>(
          () => AdminSession(
            AuthClient(
              baseUrl: targets[target]!,
              client: createEdayaHttpClient(),
            ),
          ),
        );
        browser.language(session.locale);
        unawaited(session.restore());
      },
      child: const AdminApp(),
    ),
  );
}

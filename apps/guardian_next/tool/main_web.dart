import 'package:edaya_guardian_next/main.dart' as app;
import 'package:flutter_web_plugins/url_strategy.dart';

// The shared entry Worker hands off invitations as paths, including on refresh.
Future<void> main() {
  setUrlStrategy(PathUrlStrategy(BrowserPlatformLocation(), true));
  return app.main();
}

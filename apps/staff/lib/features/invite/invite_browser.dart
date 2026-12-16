import 'package:web/web.dart' as web;

void openStore(String url) {
  web.window.open(url, '_blank', 'noopener,noreferrer');
}

void reopen() => web.window.location.reload();

/// Replace just the browser address while recovery codes are visible. The
/// active route must retain its scope until the user has saved the codes.
void clearAddress() {
  web.window.history.replaceState(null, '', '/invite');
}

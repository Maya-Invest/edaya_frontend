import 'browser.dart' as browser;

/// Choices that follow the browser. Keys match the current Staff app, so
/// people keep their school, year and language when they move between the two.
String? preference(String key) {
  try {
    return browser.read('edaya-staff-$key');
  } catch (_) {
    return null;
  }
}

void remember(String key, String? value) {
  try {
    value == null ? browser.remove('edaya-staff-$key') : browser.write('edaya-staff-$key', value);
  } catch (_) {
    // Storage may be disabled. The choice still applies to this page.
  }
}

/// Values that belong to one tab, such as a half-typed form.
String? tabValue(String key) {
  try {
    return browser.readSession('edaya-staff-$key');
  } catch (_) {
    return null;
  }
}

void rememberInTab(String key, String? value) {
  try {
    browser.writeSession('edaya-staff-$key', value);
  } catch (_) {
    // Session storage may be disabled in a private window.
  }
}

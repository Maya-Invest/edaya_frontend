import 'stub.dart' if (dart.library.js_interop) 'browser.dart' as browser;

String? preference(String key) {
  try {
    return browser.read('edaya-staff-$key');
  } catch (_) {
    return null;
  }
}

void remember(String key, String value) {
  try {
    browser.write('edaya-staff-$key', value);
  } catch (_) {
    /* Storage may be disabled. */
  }
}

void setDocumentLanguage(String code) => browser.language(code);

void discardLegacyTarget() => browser.remove('edaya-staff-api-target');

void switchStaffApi(String? value) {
  const key = 'edaya-staff-environment';
  if (value == null) {
    browser.remove(key);
  } else {
    browser.write(key, value);
  }
  browser.reload();
}

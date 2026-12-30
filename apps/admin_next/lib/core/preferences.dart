import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'browser.dart' as browser;

/// Language and color mode. Keys match the Svelte admin, so a browser keeps
/// its choices when people move between the two.
class Preferences extends LevitController {
  late final _locale = own(_read('edaya-admin-locale', const ['fr', 'en'], 'fr').lx);
  late final _mode = own(
    _read('edaya-admin-theme', const ['system', 'light', 'dark'], 'system').lx,
  );
  late final _rail = own((_read('edaya-admin-rail', const ['on', 'off'], 'off') == 'on').lx);

  String get locale => _locale();
  String get mode => _mode();
  bool get rail => _rail();
  ThemeMode get themeMode => ThemeMode.values.byName(mode);

  String t(String en, String fr) => _locale.value == 'en' ? en : fr;

  set locale(String value) {
    _locale.value = value;
    browser.setDocumentLanguage(value);
    _write('edaya-admin-locale', value);
  }

  set mode(String value) {
    _mode.value = value;
    _write('edaya-admin-theme', value);
  }

  set rail(bool value) {
    _rail.value = value;
    _write('edaya-admin-rail', value ? 'on' : 'off');
  }

  @override
  void onInit() {
    super.onInit();
    browser.setDocumentLanguage(_locale.value);
  }

  static String _read(String key, List<String> options, String fallback) {
    try {
      final value = browser.readPreference(key);
      if (value != null && options.contains(value)) return value;
    } catch (_) {
      // Storage is optional.
    }
    return fallback;
  }

  static void _write(String key, String value) {
    try {
      browser.writePreference(key, value);
    } catch (_) {
      // The choice still applies to this page.
    }
  }
}

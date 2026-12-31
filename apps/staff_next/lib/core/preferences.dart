import 'package:edaya_shared/passwordless.dart' show AppSettingsStorage, LanguagePreference;
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'browser.dart' as browser;
import 'storage.dart';

class Preferences extends LevitController {
  late final _locale = own(_read('language', const ['fr', 'en'], 'fr').lx);
  late final _mode = own(_read('appearance', const ['system', 'light', 'dark'], 'system').lx);
  late final _rail = own((_read('rail', const ['on', 'off'], 'off') == 'on').lx);

  String get locale => _locale();
  String get mode => _mode();
  bool get rail => _rail();
  ThemeMode get themeMode => ThemeMode.values.byName(mode);

  String t(String en, String fr) => _locale.value == 'en' ? en : fr;

  set locale(String value) {
    _locale.value = value;
    remember('language', value);
    _publish(value);
  }

  set mode(String value) {
    _mode.value = value;
    remember('appearance', value);
  }

  set rail(bool value) {
    _rail.value = value;
    remember('rail', value ? 'on' : 'off');
  }

  @override
  void onInit() {
    super.onInit();
    _publish(_locale.value);
  }

  void _publish(String code) {
    // Shared sign-in code asks the server for messages in this language.
    AppSettingsStorage.publishLanguage(LanguagePreference.values.byName(code));
    browser.language(code);
  }

  static String _read(String key, List<String> options, String fallback) {
    final value = preference(key);
    return options.contains(value) ? value! : fallback;
  }
}

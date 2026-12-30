import 'package:flutter/foundation.dart';

import 'browser.dart' as browser;

/// The API origin for this page load. Release builds always use production.
/// Mirrors the rules in edaya_shared, which this app cannot depend on yet
/// because that package resolves Levit 0.2.
abstract final class ApiTarget {
  static const production = bool.fromEnvironment('PRODUCTION', defaultValue: kReleaseMode);
  static const staging = 'https://staging.api.edayaplus.com';
  static const local = 'http://localhost:9999';
  static const _key = 'edaya:environment';
  static const _development = kDebugMode && !production;
  static const _configured = String.fromEnvironment(
    'API_URL',
    defaultValue: _development ? local : staging,
  );

  static final String _default = production
      ? 'https://api.edayaplus.com'
      : _isLocal(_configured)
      ? _configured.replaceFirst(RegExp(r'/+$'), '')
      : staging;

  /// Named presets only; a stored value can never introduce another origin.
  static final Map<String, String> choices = {
    'configured': _default,
    if (!production && !const bool.fromEnvironment('PIN_WEB_API')) ...{
      if (_default != staging) 'staging': staging,
      if (_development && _default != local) 'local': local,
    },
  };

  static final String selected = () {
    try {
      final saved = browser.readPreference(_key);
      if (saved != null && choices.containsKey(saved)) return saved;
    } catch (_) {
      // Storage is optional.
    }
    return 'configured';
  }();

  static String get origin => choices[selected]!;

  static void choose(String name) {
    if (!choices.containsKey(name)) return;
    browser.writePreference(_key, name == 'configured' ? null : name);
    browser.reload();
  }

  static bool _isLocal(String value) {
    final uri = Uri.tryParse(value);
    return uri != null &&
        uri.scheme == 'http' &&
        const {'localhost', '127.0.0.1'}.contains(uri.host) &&
        uri.origin == value.replaceFirst(RegExp(r'/+$'), '');
  }
}

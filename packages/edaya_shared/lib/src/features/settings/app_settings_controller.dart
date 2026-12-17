import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../l10n/l10n_lookup.dart';
import 'app_settings_models.dart';
import 'app_settings_storage.dart';

class AppSettingsController extends LevitController with LevitTasksMixin {
  AppSettingsController({this.prefix = '', AppSettingsSnapshot? initial})
    : _snapshot = initial ?? AppSettingsStorage.initial(prefix);
  AppSettingsSnapshot _snapshot;
  final String prefix;

  final _theme = LxVar(ThemePreference.system);
  late final theme = _theme.asReadable;
  final _language = LxVar(LanguagePreference.system);
  late final language = _language.asReadable;
  final _timezone = LxVar(AppTimezone.device);
  late final timezone = _timezone.asReadable;
  final _dateFormat = LxVar(DateFormatPreference.system);
  late final dateFormat = _dateFormat.asReadable;
  final _timeFormat = LxVar(TimeFormatPreference.system);
  late final timeFormat = _timeFormat.asReadable;

  static TimeFormatPreference get preferredTimeFormat =>
      Levit.currentScope
          .findOrNull<AppSettingsController>()
          ?.timeFormat
          .value ??
      AppSettingsStorage.initial('').timeFormat;

  static var _timezonesInitialized = false;

  static Future<void> ensureInitialized() async {
    if (_timezonesInitialized) {
      return;
    }
    tz_data.initializeTimeZones();
    _timezonesInitialized = true;
  }

  static Future<AppSettingsSnapshot> preload({String prefix = ''}) async {
    await ensureInitialized();
    final settings = await AppSettingsStorage.load(prefix: prefix);
    AppSettingsStorage.publishLanguage(settings.language);
    return settings;
  }

  @override
  void onInit() {
    super.onInit();

    _applySnapshot(_snapshot);
  }

  ThemeMode get themeMode => theme.value.themeMode;

  Locale? get locale => language.value.locale;

  Locale? resolveLocale(
    Locale? deviceLocale,
    Iterable<Locale> supportedLocales,
  ) {
    return supportedAppLocale(locale ?? deviceLocale, supportedLocales);
  }

  Future<void> setTheme(ThemePreference value) =>
      _update(() => _snapshot.copyWith(theme: value));

  Future<void> setLanguage(LanguagePreference value) =>
      _update(() => _snapshot.copyWith(language: value));

  Future<void> setTimezone(AppTimezone value) =>
      _update(() => _snapshot.copyWith(timezone: value));

  Future<void> setDateFormat(DateFormatPreference value) =>
      _update(() => _snapshot.copyWith(dateFormat: value));

  Future<void> setTimeFormat(TimeFormatPreference value) =>
      _update(() => _snapshot.copyWith(timeFormat: value));

  DateTime toDisplayTime(DateTime dateTime) {
    final local = dateTime.toLocal();
    final locationName = timezone.value.locationName;
    if (locationName == null) {
      return local;
    }

    final location = tz.getLocation(locationName);
    return tz.TZDateTime.from(local.toUtc(), location);
  }

  Future<void> _update(AppSettingsSnapshot Function() change) =>
      runQueued('preferences', (task) async {
        final saved = await AppSettingsStorage.save(change(), prefix: prefix);
        task.throwIfCancelled();
        Levit.batch(() => _applySnapshot(saved));
      });

  void _applySnapshot(AppSettingsSnapshot snapshot) {
    _snapshot = snapshot;
    AppSettingsStorage.publishLanguage(snapshot.language);
    _theme.value = snapshot.theme;
    _language.value = snapshot.language;
    _timezone.value = snapshot.timezone;
    _dateFormat.value = snapshot.dateFormat;
    _timeFormat.value = snapshot.timeFormat;
  }
}

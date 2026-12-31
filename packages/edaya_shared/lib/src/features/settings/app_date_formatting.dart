import 'package:intl/intl.dart';

import 'app_settings_controller.dart';
import 'app_settings_models.dart';

abstract final class AppDateFormatting {
  static String shortDate(
    DateTime dateTime, {
    required AppSettingsController settings,
    required String localeTag,
  }) {
    final display = settings.toDisplayTime(dateTime);
    return _dateFormat(settings.dateFormat.value, localeTag).format(display);
  }

  static String timeOfDay(
    DateTime dateTime, {
    required AppSettingsController settings,
    required String localeTag,
  }) {
    final display = settings.toDisplayTime(dateTime);
    return clockFormat(settings.timeFormat.value, localeTag).format(display);
  }

  static DateFormat _dateFormat(
    DateFormatPreference preference,
    String locale,
  ) {
    return switch (preference) {
      DateFormatPreference.system => DateFormat.yMMMd(locale),
      DateFormatPreference.short => DateFormat.yMd(locale),
      DateFormatPreference.medium => DateFormat.yMMMd(locale),
      DateFormatPreference.long => DateFormat.yMMMEd(locale),
    };
  }

  static DateFormat clockFormat(
    TimeFormatPreference preference,
    String locale,
  ) {
    return switch (preference) {
      TimeFormatPreference.system => DateFormat.jm(locale),
      TimeFormatPreference.hour24 => DateFormat.Hm(locale),
      TimeFormatPreference.hour12 => DateFormat('h:mm a', locale),
    };
  }
}

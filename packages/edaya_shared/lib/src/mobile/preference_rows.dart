import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../features/settings/app_settings_controller.dart';
import '../features/settings/app_settings_models.dart';
import '../l10n/l10n_extension.dart';
import 'mobile_components.dart';
import 'sheet_body.dart';

/// Every preference with its current value; a tap opens the choices.
class PreferenceRows extends StatelessWidget {
  const PreferenceRows({super.key});

  @override
  Widget build(BuildContext context) => LWatch(() {
    final settings = context.levit.find<AppSettingsController>();
    final tr = context.tr;
    return MobileRows(
      children: [
        _row(
          context,
          icon: Icons.language,
          title: tr.settingsLanguage,
          value: settings.language.value,
          onChanged: settings.setLanguage,
          options: {
            LanguagePreference.system: tr.settingsLanguageSystem,
            LanguagePreference.fr: tr.settingsLanguageFrench,
            LanguagePreference.en: tr.settingsLanguageEnglish,
          },
        ),
        _row(
          context,
          icon: Icons.contrast,
          title: tr.settingsTheme,
          value: settings.theme.value,
          onChanged: settings.setTheme,
          options: {
            ThemePreference.system: tr.settingsThemeSystem,
            ThemePreference.light: tr.settingsThemeLight,
            ThemePreference.dark: tr.settingsThemeDark,
          },
        ),
        _row(
          context,
          icon: Icons.calendar_today_outlined,
          title: tr.settingsDateFormat,
          value: settings.dateFormat.value,
          onChanged: settings.setDateFormat,
          options: {
            DateFormatPreference.system: tr.settingsDateFormatSystem,
            DateFormatPreference.short: tr.settingsDateFormatShort,
            DateFormatPreference.medium: tr.settingsDateFormatMedium,
            DateFormatPreference.long: tr.settingsDateFormatLong,
          },
        ),
        _row(
          context,
          icon: Icons.schedule,
          title: tr.settingsTimeFormat,
          value: settings.timeFormat.value,
          onChanged: settings.setTimeFormat,
          options: {
            TimeFormatPreference.system: tr.settingsTimeFormatSystem,
            TimeFormatPreference.hour24: tr.settingsTimeFormat24h,
            TimeFormatPreference.hour12: tr.settingsTimeFormat12h,
          },
        ),
        _row(
          context,
          icon: Icons.public,
          title: tr.settingsTimezone,
          value: settings.timezone.value,
          onChanged: settings.setTimezone,
          options: {
            AppTimezone.device: tr.settingsTimezoneDevice,
            AppTimezone.utc: tr.settingsTimezoneUtc,
            AppTimezone.europeParis: tr.settingsTimezoneParis,
            AppTimezone.africaAbidjan: tr.settingsTimezoneAbidjan,
            AppTimezone.africaLagos: tr.settingsTimezoneLagos,
            AppTimezone.americaNewYork: tr.settingsTimezoneNewYork,
          },
        ),
      ],
    );
  });

  Widget _row<T extends Object>(
    BuildContext context, {
    required IconData icon,
    required String title,
    required T value,
    required Map<T, String> options,
    required void Function(T) onChanged,
  }) => MobileRow(
    icon: icon,
    title: title,
    subtitle: options[value],
    onTap: () async {
      final chosen = await showLevitModalBottomSheet<T>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        constraints: const BoxConstraints(maxWidth: 640),
        builder: (context) => SheetBody(
          children: [
            Semantics(
              header: true,
              child: Text(title, style: Theme.of(context).textTheme.titleLarge),
            ),
            const SizedBox(height: 12),
            MobileRows(
              children: [
                for (final MapEntry(:key, value: label) in options.entries)
                  MobileRow(
                    title: label,
                    selected: key == value,
                    chevron: false,
                    trailing: key == value
                        ? Icon(
                            Icons.check,
                            color: Theme.of(context).colorScheme.primary,
                          )
                        : null,
                    onTap: () => Navigator.of(context).pop(key),
                  ),
              ],
            ),
          ],
        ),
      );
      if (chosen != null && chosen != value) onChanged(chosen);
    },
  );
}

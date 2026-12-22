import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/services/settings_controller.dart';
import 'package:edaya_shared/web_api_settings.dart';
import 'package:edaya_staff/services/preferences.dart';
import 'package:edaya_staff/services/rust_api.dart';

class StaffApiSettings extends StatelessWidget {
  const StaffApiSettings({super.key, this.enabled = true});
  final bool enabled;

  @override
  Widget build(BuildContext context) => WebApiSettings(
    enabled: enabled,
    api: staffApi,
    translate: (en, fr) => context.t(fr, en),
    apply: switchStaffApi,
  );
}

class Preferences extends LView<SettingsController> {
  const Preferences({super.key});
  @override
  Widget buildView(BuildContext context, SettingsController controller) {
    final t = context.t;
    final themes = {
      'system': t('Système', 'System'),
      'light': t('Clair', 'Light'),
      'dark': t('Sombre', 'Dark'),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PopupMenuButton<String>(
          tooltip: t('Langue', 'Language'),
          onSelected: controller.selectLanguage,
          itemBuilder: (_) => [
            for (final lang in ['fr', 'en'])
              CheckedPopupMenuItem(
                value: lang,
                checked: lang == controller.language,
                child: Text(lang == 'fr' ? 'Français' : 'English'),
              ),
          ],
          child: SizedBox.square(
            dimension: Desk.target,
            child: Center(
              child: MediaQuery.textScalerOf(context).scale(14) > 16
                  ? const Icon(Icons.language, size: Desk.icon)
                  : Text(
                      controller.language.toUpperCase(),
                      style: context.type.labelLarge,
                    ),
            ),
          ),
        ),
        PopupMenuButton<String>(
          tooltip: t('Apparence', 'Appearance'),
          onSelected: controller.setAppearance,
          icon: Icon(switch (controller.appearance) {
            'dark' => Icons.dark_mode_outlined,
            'light' => Icons.light_mode_outlined,
            _ => Icons.contrast,
          }),
          itemBuilder: (_) => [
            for (final entry in themes.entries)
              CheckedPopupMenuItem(
                value: entry.key,
                checked: entry.key == controller.appearance,
                child: Text(entry.value),
              ),
          ],
        ),
      ],
    );
  }
}

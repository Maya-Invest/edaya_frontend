import 'package:edaya_shared/web_api_settings.dart';
import 'package:flutter/material.dart';
import '../session.dart';
import '../design/edaya.dart';
import '../stub.dart' if (dart.library.js_interop) '../browser.dart' as browser;

List<Widget> preferences(AdminSession s, {bool labeled = false}) {
  final t = s.t;
  Widget picker(
    String key,
    String title,
    Widget icon,
    String value,
    Map<String, String> choices,
  ) {
    final button = PopupMenuButton<String>(
      tooltip: title,
      icon: icon,
      initialValue: value,
      onSelected: (v) => s.select(key, v),
      itemBuilder: (_) => [
        for (final e in choices.entries)
          CheckedPopupMenuItem(
            value: e.key,
            checked: value == e.key,
            child: Text(e.value),
          ),
      ],
    );
    if (!labeled) return button;
    return Row(
      children: [
        Expanded(child: Text(title)),
        const SizedBox(width: Desk.related),
        Expanded(
          child: Text(
            choices[value] ?? value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(width: Desk.related),
        SizedBox(width: Desk.target, child: button),
      ],
    );
  }

  return [
    picker(
      'locale',
      t('Language', 'Langue'),
      labeled ? const Icon(Icons.language) : Text(s.locale.toUpperCase()),
      s.locale,
      {'fr': 'Français', 'en': 'English'},
    ),
    picker(
      'palette',
      t('Theme', 'Thème'),
      const Icon(Icons.palette_outlined),
      s.palette,
      {'edaya': 'EDaya', 'default': t('Default', 'Par défaut')},
    ),
    picker(
      'theme',
      t('Color mode', 'Mode de couleur'),
      Icon(
        s.mode == 'dark'
            ? Icons.dark_mode_outlined
            : s.mode == 'light'
            ? Icons.light_mode_outlined
            : Icons.brightness_auto_outlined,
      ),
      s.mode,
      {
        'system': t('System', 'Système'),
        'light': t('Light', 'Clair'),
        'dark': t('Dark', 'Sombre'),
      },
    ),
  ];
}

class ApiSettings extends StatelessWidget {
  const ApiSettings(this.s, {super.key, this.enabled = true});
  final bool enabled;
  final AdminSession s;

  @override
  Widget build(BuildContext context) => WebApiSettings(
    api: adminApi,
    enabled: enabled,
    translate: s.t,
    apply: (value) {
      browser.writePreference(targetKey, value);
      s.auth.clearCredentials();
      browser.reload();
    },
  );
}

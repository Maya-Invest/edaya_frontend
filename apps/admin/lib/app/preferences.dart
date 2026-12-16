import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../session.dart';
import '../design/edaya.dart';
import '../shared/widgets/components.dart';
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
  const ApiSettings(this.s, {super.key});
  final AdminSession s;
  @override
  Widget build(BuildContext context) {
    if (production || inspecting || targets.length < 2) {
      return const SizedBox.shrink();
    }
    final t = s.t;
    return TextButton.icon(
      icon: const Icon(Icons.dns_outlined),
      label: Text(t('API settings', 'Paramètres API')),
      onPressed: () {
        showLevitDialog<void>(
          context: context,
          builder: (_) => const ApiPicker(),
        );
      },
    );
  }
}

class ApiSelection extends LevitController {
  final _selected = LxVar(target);
  final _failed = LxVar(false);
  String get selected => _selected.value;
  bool get failed => _failed.value;
  void select(String value) => _selected.value = value;
  void apply(AdminSession session) {
    try {
      browser.writePreference(
        targetKey,
        selected == 'configured' ? null : selected,
      );
    } catch (_) {
      _failed.value = true;
      return;
    }
    session.auth.clearCredentials();
    browser.reload();
  }
}

class ApiPicker extends LScopedView<ApiSelection> {
  const ApiPicker({super.key});
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<ApiSelection>(ApiSelection.new);
  }

  @override
  Widget buildView(BuildContext context, ApiSelection controller) {
    final s = context.levit.find<AdminSession>();
    final t = s.t;
    return AlertDialog(
      title: Text(t('API server', 'Serveur API')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          choice(
            t('Server', 'Serveur'),
            controller.selected,
            targets,
            controller.select,
          ),
          if (controller.failed)
            Text(
              t(
                'Could not save your choice',
                'Impossible d’enregistrer votre choix',
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t('Cancel', 'Annuler')),
        ),
        FilledButton(
          onPressed: () => controller.apply(s),
          child: Text(t('Switch API', 'Changer d’API')),
        ),
      ],
    );
  }
}

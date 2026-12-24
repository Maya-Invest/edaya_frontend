import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

/// Only preset identifiers are read from browser storage. Resolve once per boot.
class WebApiTargets {
  WebApiTargets({
    required bool inspecting,
    required String? Function() read,
    void Function()? discardLegacyTarget,
  }) {
    try {
      discardLegacyTarget?.call();
    } catch (_) {
      // A blocked storage API cannot affect the pinned origin.
    }
    if (production || inspecting || const bool.fromEnvironment('PIN_WEB_API')) {
      return;
    }
    for (final entry in presets.entries) {
      if (entry.value != defaultUrl) targets[entry.key] = entry.value;
    }
    try {
      final saved = read();
      if (saved != null && targets.containsKey(saved)) selected = saved;
    } catch (_) {
      // Browser storage is optional.
    }
  }

  static const production = bool.fromEnvironment(
    'PRODUCTION',
    defaultValue: kReleaseMode,
  );
  static const development = kDebugMode && !production;
  static const staging = 'https://staging.api.edayaplus.com';
  static const local = 'http://localhost:9999';
  static const presets = {'staging': staging, if (development) 'local': local};
  static const configured = String.fromEnvironment(
    'API_URL',
    defaultValue: development ? local : staging,
  );
  static final defaultUrl = production
      ? 'https://api.edayaplus.com'
      : _isLocalOrigin(configured)
      ? configured.replaceFirst(RegExp(r'/+$'), '')
      : staging;
  static bool _isLocalOrigin(String value) {
    final uri = Uri.tryParse(value);
    return uri != null &&
        uri.scheme == 'http' &&
        const {'localhost', '127.0.0.1'}.contains(uri.host) &&
        uri.origin == value.replaceFirst(RegExp(r'/+$'), '');
  }

  final targets = {'configured': defaultUrl};
  String selected = 'configured';
  String get origin => targets[selected]!;
}

class WebApiSettings extends StatelessWidget {
  const WebApiSettings({
    super.key,
    required this.api,
    required this.translate,
    required this.apply,
    this.enabled = true,
  });
  final bool enabled;
  final WebApiTargets api;
  final String Function(String en, String fr) translate;
  final ValueChanged<String?> apply;
  @override
  Widget build(BuildContext context) {
    if (api.targets.length < 2) {
      return const SizedBox.shrink();
    }
    final t = translate;
    return TextButton.icon(
      icon: const Icon(Icons.dns_outlined),
      label: Text(t('API settings', 'Paramètres API')),
      onPressed: !enabled
          ? null
          : () {
              showLevitDialog<void>(
                context: context,
                builder: (_) => _ApiPicker(this),
              );
            },
    );
  }
}

class _ApiSelection extends LevitController {
  _ApiSelection(String initial) : _selected = LxVar(initial);
  final LxVar<String> _selected;
  final _failed = LxVar(false);
  String get selected => _selected.value;
  bool get failed => _failed.value;
  void select(String value) => _selected.value = value;
  void apply(ValueChanged<String?> save) {
    try {
      save(selected == 'configured' ? null : selected);
    } catch (_) {
      _failed.value = true;
    }
  }
}

class _ApiPicker extends LScopedView<_ApiSelection> {
  const _ApiPicker(this.settings);
  final WebApiSettings settings;
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<_ApiSelection>(() => _ApiSelection(settings.api.selected));
  }

  @override
  Widget buildView(BuildContext context, _ApiSelection controller) {
    final t = settings.translate;
    return AlertDialog(
      scrollable: true,
      title: Text(t('API server', 'Serveur API')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _choice(
            t('Server', 'Serveur'),
            controller.selected,
            settings.api.targets,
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
          onPressed: () => controller.apply(settings.apply),
          child: Text(t('Switch API', 'Changer d’API')),
        ),
      ],
    );
  }
}

Widget _choice(
  String title,
  String value,
  Map<String, String> items,
  ValueChanged<String> changed,
) => DropdownButtonFormField<String>(
  key: ValueKey((title, value)),
  initialValue: items.containsKey(value) ? value : null,
  isExpanded: true,
  isDense: false,
  itemHeight: null,
  decoration: InputDecoration(
    isDense: false,
    labelText: title,
    floatingLabelBehavior: FloatingLabelBehavior.always,
  ),
  items: [
    for (final e in items.entries)
      DropdownMenuItem(
        value: e.key,
        child: Tooltip(
          message: e.value,
          excludeFromSemantics: true,
          child: Text(e.value),
        ),
      ),
  ],
  onChanged: (v) {
    if (v != null) changed(v);
  },
);

import '../../design/edaya.dart';
import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:flutter/material.dart';
import '../../session.dart';
import '../localization/labels.dart';

typedef Panel = DeskPanel;

Widget problem(BuildContext ctx, String text) => Semantics(
  liveRegion: true,
  child: Text(text, style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
);
String message(AdminSession s, Object e) {
  if (e is api.ApiError) {
    final code = e.body is Map ? (e.body as Map)['code'] : null;
    if (e.status == 409 && code == 'ADMIN_REVISION_CONFLICT') {
      return s.t(
        'Settings changed since you opened this page. Your changes have been kept. Close and reload before editing again.',
        'Les paramètres ont changé. Vos modifications sont conservées. Fermez et rechargez avant de modifier.',
      );
    }
    if (e.status == 409) {
      return s.t(
        'The record has changed. Your draft is still here. Reload the latest version before saving.',
        'La fiche a changé. Votre brouillon est conservé. Actualisez la fiche avant d’enregistrer.',
      );
    }
    if (code is String && RegExp(r'^[a-zA-Z_0-9]+$').hasMatch(code)) {
      return code;
    }
  }
  if (e is FormatException) return e.message;
  return s.t(
    'Request failed. Please retry.',
    'Échec de la demande. Réessayez.',
  );
}

Widget choice(
  String title,
  String value,
  Map<String, String> items,
  ValueChanged<String> changed,
) => DropdownButtonFormField<String>(
  key: ValueKey((title, value)),
  initialValue: items.containsKey(value) ? value : null,
  isExpanded: true,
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
          child: Text(e.value, overflow: TextOverflow.ellipsis),
        ),
      ),
  ],
  onChanged: (v) {
    if (v != null) changed(v);
  },
);

Widget facts(AdminSession s, Json data) {
  String format(dynamic value) {
    if (value == null) return '—';
    if (value is String && RegExp(r'^\d{4}-\d\d-\d\dT').hasMatch(value)) {
      return timestamp(value);
    }
    if (value is List) return value.map(format).join('\n');
    if (value is Map) {
      return value.entries
          .map((e) => '${label(s, e.key)} · ${format(e.value)}')
          .join('\n');
    }
    return label(s, value);
  }

  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Desk.inset,
    children: [
      for (final entry in data.entries)
        if (!['apiKey', 'token', 'secret'].contains(entry.key))
          recordFact(label(s, entry.key), SelectableText(format(entry.value))),
    ],
  );
}

/// Size facts against the actual dialog or list, independent of navigation.
Widget recordFact(String title, Widget value) => LayoutBuilder(
  builder: (context, box) {
    final theme = Theme.of(context);
    final label = Text(title, style: theme.textTheme.bodySmall);
    if (box.maxWidth < 480 || MediaQuery.textScalerOf(context).scale(14) > 16) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Desk.micro,
        children: [label, value],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 2, child: label),
        const SizedBox(width: Desk.group),
        Expanded(flex: 3, child: value),
      ],
    );
  },
);

/// Gives the record trigger a stable focus target across URL updates.
class RecordButton extends StatefulWidget {
  const RecordButton({required this.text, required this.select, super.key});
  final String text;
  final VoidCallback select;
  @override
  State<RecordButton> createState() => _RecordButtonState();
}

class _RecordButtonState extends State<RecordButton> {
  final focus = FocusNode();
  @override
  void dispose() {
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextButton(
    focusNode: focus,
    style: TextButton.styleFrom(
      alignment: Alignment.centerLeft,
      padding: const EdgeInsetsDirectional.only(end: Desk.related),
    ),
    onPressed: () {
      focus.requestFocus();
      widget.select();
    },
    child: Text(widget.text),
  );
}

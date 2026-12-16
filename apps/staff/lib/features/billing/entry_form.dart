import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'finance_editor.dart';

Widget entryForm<T extends Object>(
  BuildContext context,
  FinanceEditor<T> c, {
  required String title,
  required String summary,
  required String submit,
  required List<Widget> Function(T) fields,
  bool destructive = false,
}) {
  final t = context.t;
  final issue = switch (c.issue) {
    EntryIssue.denied => t(
      'Vous n’avez pas l’autorisation nécessaire.',
      'You do not have permission for this action.',
    ),
    EntryIssue.conflict => t(
      'Conflit de données. Vérifiez le compte et la référence.',
      'Check the account and reference for conflicting entries.',
    ),
    EntryIssue.invalid => t(
      'Vérifiez les informations saisies.',
      'Check the details you entered.',
    ),
    EntryIssue.uncertain => t(
      'Enregistrement non confirmé. Réessayez avec la même demande.',
      'The result is unconfirmed. Retry the same request.',
    ),
    null => null,
  };
  return CallbackShortcuts(
    bindings: {const SingleActivator(LogicalKeyboardKey.escape): c.cancel},
    child: StaffScrollPage(
      child: DeskPage(
        title: title,
        reading: true,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Desk.inset,
          children: [
            Text(summary, style: context.type.titleMedium),
            result(
              context,
              c,
              (data) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: Desk.inset,
                children: fields(data),
              ),
            ),
            if (issue != null)
              Semantics(
                liveRegion: true,
                child: Text(
                  issue,
                  style: TextStyle(color: context.colors.error),
                ),
              ),
            if (c.busy) const LinearProgressIndicator(),
            const Divider(height: 1),
            DeskGroup([
              TextButton(
                onPressed: c.busy ? null : c.cancel,
                child: Text(t('Retour', 'Back')),
              ),
              if (c.data != null)
                FilledButton(
                  onPressed: c.ready ? c.submit : null,
                  style: destructive
                      ? FilledButton.styleFrom(
                          backgroundColor: context.colors.error,
                          foregroundColor: context.colors.onError,
                        )
                      : null,
                  child: Text(
                    c.issue == EntryIssue.uncertain
                        ? t('Réessayer', 'Retry')
                        : submit,
                  ),
                ),
            ]),
          ],
        ),
      ),
    ),
  );
}

Widget entryField(
  FinanceEditor c,
  String key,
  String label, {
  String? error,
  String? hint,
  bool amount = false,
  bool long = false,
  bool focus = false,
}) => TextField(
  controller: c.field(key),
  readOnly: c.locked,
  autofocus: focus,
  maxLines: long ? 3 : 1,
  keyboardType: amount
      ? const TextInputType.numberWithOptions(decimal: true)
      : long
      ? TextInputType.multiline
      : TextInputType.text,
  decoration: InputDecoration(
    labelText: label,
    errorText: error,
    errorMaxLines: 4,
    helperText: hint,
    helperMaxLines: 4,
  ),
  onChanged: (v) => c.change(key, v),
);

Widget entrySelect(
  FinanceEditor c,
  String key,
  String label,
  Map<String, String> options, {
  String? selection,
}) => DropdownButtonFormField<String>(
  key: ValueKey((key, selection ?? c.value(key))),
  initialValue: selection ?? c.value(key),
  isExpanded: true,
  decoration: InputDecoration(labelText: label),
  items: [
    for (final entry in options.entries)
      DropdownMenuItem(
        value: entry.key,
        child: Text(entry.value, overflow: TextOverflow.ellipsis),
      ),
  ],
  onChanged: c.locked
      ? null
      : (v) {
          if (v != null) c.change(key, v);
        },
);

Widget entryLine(
  BuildContext context,
  String label,
  String value, {
  bool prominent = false,
}) => Row(
  crossAxisAlignment: CrossAxisAlignment.start,
  spacing: Desk.inset,
  children: [
    Expanded(
      child: Text(label, style: prominent ? context.type.titleSmall : null),
    ),
    Expanded(
      child: Text(
        value,
        textAlign: TextAlign.end,
        style: (prominent ? context.type.titleMedium : context.type.bodyMedium)
            ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
      ),
    ),
  ],
);

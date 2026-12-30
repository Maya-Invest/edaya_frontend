import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'controls.dart';
import 'lang.dart';
import 'theme.dart';

/// Tracks unsaved work so navigation can ask before losing it.
class Drafts {
  final _dirty = <Object>{};
  bool _saving = false;

  bool get dirty => _dirty.isNotEmpty;
  bool get saving => _saving;

  void mark(Object owner, bool value) => value ? _dirty.add(owner) : _dirty.remove(owner);
  void hold(bool value) => _saving = value;
  void clear() => _dirty.clear();

  Future<bool> confirmLeave(BuildContext context) async {
    if (_saving) return false;
    if (!dirty) return true;
    final discard = await showLevitDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.t('Discard your changes?', 'Abandonner vos modifications ?')),
        content: Text(
          context.t(
            'What you entered in this form has not been saved.',
            'Votre saisie dans ce formulaire n’est pas enregistrée.',
          ),
        ),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.t('Keep editing', 'Continuer la saisie')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.t('Discard', 'Abandonner')),
          ),
        ],
      ),
    );
    if (discard ?? false) clear();
    return discard ?? false;
  }
}

typedef FormValues = Map<String, Object?>;

sealed class FormItem {
  const FormItem({this.when});

  /// Shows the item only while this holds. Hidden items are not validated.
  final bool Function(FormValues values)? when;
}

final class NoteItem extends FormItem {
  const NoteItem(this.text, {this.tone = Tone.info, super.when});
  final String text;
  final Tone tone;
}

sealed class ValueItem extends FormItem {
  const ValueItem(this.name, this.label, {this.initial, this.help, super.when});
  final String name, label;
  final Object? initial;
  final String? help;
}

final class TextItem extends ValueItem {
  const TextItem(
    super.name,
    super.label, {
    String super.initial = '',
    super.help,
    super.when,
    this.required = true,
    this.min = 0,
    this.max,
    this.lines = 1,
    this.kind = TextInputType.text,
    this.check,
    this.readOnly = false,
    this.hint,
  });

  /// The reason every audited change asks for.
  const TextItem.reason(String label, {String? help})
    : this('reason', label, min: 3, max: 1000, lines: 3, help: help);

  final bool required, readOnly;
  final int min, lines;
  final int? max;
  final String? hint;
  final TextInputType kind;
  final String? Function(String value)? check;
}

final class ToggleItem extends ValueItem {
  const ToggleItem(super.name, super.label, {bool super.initial = false, super.help, super.when});
}

final class ChoiceItem extends ValueItem {
  const ChoiceItem(
    super.name,
    super.label, {
    required this.options,
    super.initial,
    super.help,
    super.when,
  });
  final Map<Object?, String> options;
}

/// Any other editor: a school lookup, a permission checklist, a date.
final class CustomItem extends ValueItem {
  const CustomItem(
    super.name,
    super.label, {
    required this.builder,
    super.initial,
    super.help,
    super.when,
    this.check,
  });
  final Widget Function(
    BuildContext context,
    Object? value,
    ValueChanged<Object?> onChanged,
    FormValues values,
  )
  builder;
  final String? Function(Object? value)? check;
}

/// The one form in the product. It validates on submit, keeps what was typed
/// when the server refuses, and guards unsaved work.
class PanelForm extends StatefulWidget {
  const PanelForm({
    super.key,
    required this.items,
    required this.submit,
    required this.onSubmit,
    required this.onDone,
    required this.onCancel,
    this.danger = false,
    this.allowUnchanged = true,
  });

  final List<FormItem> items;
  final String submit;

  /// Returns a message to show when the change was refused, null on success.
  final Future<String?> Function(FormValues values) onSubmit;

  /// Runs once the draft no longer guards navigation.
  final VoidCallback onDone;
  final VoidCallback onCancel;
  final bool danger, allowUnchanged;

  @override
  State<PanelForm> createState() => _PanelFormState();
}

class _PanelFormState extends State<PanelForm> with LevitStateMixin {
  late final _initial = <String, Object?>{
    for (final item in widget.items.whereType<ValueItem>()) item.name: item.initial,
  };
  late final _values = own(FormValuesVar({..._initial}, isSensitive: true));
  late final _errors = own(<String, String>{}.lx);
  late final _failure = own(''.lx);
  late final _busy = own(false.lx);
  final _fields = <String, TextEditingController>{};
  final _nodes = <String, FocusNode>{};
  Drafts? _drafts;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _drafts ??= context.levit.findOrNull<Drafts>();
  }

  @override
  void dispose() {
    _drafts?.mark(this, false);
    if (_busy.value) _drafts?.hold(false);
    for (final field in _fields.values) {
      field.dispose();
    }
    for (final node in _nodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  bool _changed(FormValues values) => values.entries.any((e) {
    final before = _initial[e.key];
    final now = e.value;
    if (before is Iterable && now is Iterable) {
      return !setEquals(before.toSet(), now.toSet());
    }
    return before != now;
  });

  void _set(String name, Object? value) {
    if (_values.value[name] == value) return;
    final next = {..._values.value, name: value};
    _values.value = next;
    if (_errors.value.containsKey(name)) {
      _errors.value = {..._errors.value}..remove(name);
    }
    _drafts?.mark(this, _changed(next));
  }

  String? _check(ValueItem item, Object? value) {
    switch (item) {
      case TextItem():
        final text = '$value'.trim();
        if (text.isEmpty) {
          return item.required ? context.t('Fill in this field.', 'Renseignez ce champ.') : null;
        }
        if (text.length < item.min) {
          return context.t(
            'Use at least ${item.min} characters.',
            'Saisissez au moins ${item.min} caractères.',
          );
        }
        if (item.kind == TextInputType.emailAddress &&
            !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(text)) {
          return context.t(
            'Enter an email address like name@school.org.',
            'Saisissez une adresse comme nom@ecole.org.',
          );
        }
        return item.check?.call(text);
      case CustomItem():
        return item.check?.call(value);
      case ToggleItem() || ChoiceItem():
        return null;
    }
  }

  Iterable<FormItem> _visible(FormValues values) =>
      widget.items.where((item) => item.when?.call(values) ?? true);

  Future<void> _submit() async {
    if (_busy.value) return;
    final values = _values.value;
    final errors = <String, String>{
      for (final item in _visible(values).whereType<ValueItem>())
        item.name: ?_check(item, values[item.name]),
    };
    _errors.value = errors;
    if (errors.isNotEmpty) {
      _nodes[errors.keys.first]?.requestFocus();
      return;
    }
    _failure.value = '';
    _busy.value = true;
    _drafts?.hold(true);
    final failure = await widget.onSubmit({
      for (final e in values.entries)
        e.key: e.value is String ? (e.value! as String).trim() : e.value,
    });
    _drafts?.hold(false);
    if (!mounted) return;
    _busy.value = false;
    _failure.value = failure ?? '';
    if (failure != null) return;
    _drafts?.mark(this, false);
    widget.onDone();
  }

  Future<void> _cancel() async {
    if (_busy.value) return;
    final leave = await (_drafts?.confirmLeave(context) ?? Future.value(true));
    if (leave && mounted) widget.onCancel();
  }

  Widget _item(
    FormItem item,
    FormValues values,
    Map<String, String> errors,
    bool enabled,
    bool first,
  ) {
    final type = context.type;
    if (item is NoteItem) return Notice(item.text, tone: item.tone);
    item as ValueItem;
    final error = errors[item.name];
    Widget labelled(Widget child, {bool showError = false}) => Semantics(
      container: true,
      label: item.label,
      explicitChildNodes: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(child: Text(item.label, style: type.labelMedium)),
          const SizedBox(height: 6),
          child,
          if (item.help != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(item.help!, style: type.bodySmall),
            ),
          if (showError && error != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  error,
                  style: type.bodySmall!.copyWith(
                    color: context.ed.danger,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    switch (item) {
      case TextItem():
        final field = _fields.putIfAbsent(
          item.name,
          () => TextEditingController(text: '${item.initial}'),
        );
        return labelled(
          TextField(
            key: ValueKey('field-${item.name}'),
            controller: field,
            focusNode: _nodes.putIfAbsent(item.name, FocusNode.new),
            autofocus: first && !item.readOnly,
            enabled: enabled,
            readOnly: item.readOnly,
            keyboardType: item.lines > 1 ? TextInputType.multiline : item.kind,
            minLines: item.lines,
            maxLines: item.lines == 1 ? 1 : item.lines + 4,
            maxLength: item.max,
            buildCounter: (_, {required currentLength, required isFocused, maxLength}) =>
                maxLength != null && currentLength > maxLength * .8
                ? Text('$currentLength / $maxLength', style: type.labelSmall)
                : null,
            inputFormatters: [
              if (item.kind == TextInputType.number) FilteringTextInputFormatter.digitsOnly,
            ],
            onChanged: (value) => _set(item.name, value),
            onSubmitted: item.lines == 1 ? (_) => _submit() : null,
            decoration: InputDecoration(
              hintText: item.hint,
              errorText: error,
              fillColor: item.readOnly ? context.ed.fill : null,
            ),
          ),
        );
      case ToggleItem():
        final on = values[item.name] == true;
        return MergeSemantics(
          child: InkWell(
            borderRadius: BorderRadius.circular(Corner.control),
            onTap: enabled ? () => _set(item.name, !on) : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.label, style: type.titleSmall),
                        if (item.help != null) Text(item.help!, style: type.bodySmall),
                      ],
                    ),
                  ),
                  const SizedBox(width: Gap.md),
                  Switch(
                    key: ValueKey('field-${item.name}'),
                    value: on,
                    onChanged: enabled ? (value) => _set(item.name, value) : null,
                  ),
                ],
              ),
            ),
          ),
        );
      case ChoiceItem():
        final value = values[item.name];
        return labelled(
          item.options.length <= 3
              ? Segmented<Object?>(
                  value: value,
                  options: item.options,
                  expand: true,
                  onChanged: enabled ? (v) => _set(item.name, v) : null,
                )
              : DropdownButtonFormField<Object?>(
                  key: ValueKey('field-${item.name}'),
                  initialValue: value,
                  isExpanded: true,
                  style: type.bodyMedium,
                  dropdownColor: context.ed.surface,
                  items: [
                    for (final e in item.options.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: enabled ? (v) => _set(item.name, v) : null,
                ),
        );
      case CustomItem():
        return labelled(
          AbsorbPointer(
            absorbing: !enabled,
            child: item.builder(context, values[item.name], (v) => _set(item.name, v), values),
          ),
          showError: true,
        );
    }
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.enter, meta: true): _submit,
      const SingleActivator(LogicalKeyboardKey.enter, control: true): _submit,
      const SingleActivator(LogicalKeyboardKey.escape): _cancel,
    },
    child: LWatch(() {
      final values = _values();
      final errors = _errors();
      final busy = _busy();
      final failure = _failure();
      final items = _visible(values).toList();
      final firstText = items.whereType<TextItem>().where((i) => !i.readOnly).firstOrNull;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
              child: FocusTraversalGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, item) in items.indexed) ...[
                      if (i > 0) const SizedBox(height: 18),
                      _item(item, values, errors, !busy, identical(item, firstText)),
                    ],
                  ],
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: context.ed.line)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (failure.isNotEmpty) ...[
                  Notice(failure, tone: Tone.danger, live: true),
                  const SizedBox(height: Gap.md),
                ],
                Wrap(
                  spacing: Gap.sm,
                  runSpacing: Gap.sm,
                  children: [
                    BusyButton(
                      label: widget.submit,
                      busy: busy,
                      danger: widget.danger,
                      onPressed: widget.allowUnchanged || _changed(values) ? _submit : null,
                    ),
                    TextButton(
                      onPressed: busy ? null : _cancel,
                      child: Text(context.t('Cancel', 'Annuler')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
    }),
  );
}

typedef FormValuesVar = LxVar<FormValues>;

/// A checklist with a count and select-all, grouped when groups are given.
class Checklist extends StatelessWidget {
  const Checklist({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.groupOf,
  });

  final Map<String, String> options;
  final Set<String> value;
  final ValueChanged<Set<String>> onChanged;
  final String Function(String option)? groupOf;

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    final groups = <String, List<String>>{};
    for (final key in options.keys) {
      groups.putIfAbsent(groupOf?.call(key) ?? '', () => []).add(key);
    }
    final all = options.keys.every(value.contains);
    Widget tile(String key) => MergeSemantics(
      child: InkWell(
        onTap: () => onChanged(value.contains(key) ? ({...value}..remove(key)) : {...value, key}),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.xs),
          child: Row(
            children: [
              Checkbox(
                value: value.contains(key),
                visualDensity: VisualDensity.compact,
                onChanged: (on) => onChanged(on! ? {...value, key} : ({...value}..remove(key))),
              ),
              const SizedBox(width: Gap.xs),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Text(options[key]!, style: context.type.bodyMedium),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: c.line),
        borderRadius: BorderRadius.circular(Corner.control),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: c.wash,
            padding: const EdgeInsetsDirectional.only(start: Gap.md, end: Gap.xs),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    context.t(
                      '${value.length} of ${options.length} selected',
                      '${value.length} sur ${options.length}',
                    ),
                    style: context.type.labelSmall,
                  ),
                ),
                TextButton(
                  onPressed: options.isEmpty
                      ? null
                      : () => onChanged(all ? {} : options.keys.toSet()),
                  child: Text(
                    all
                        ? context.t('Clear all', 'Tout retirer')
                        : context.t('Select all', 'Tout sélectionner'),
                  ),
                ),
              ],
            ),
          ),
          for (final group in groups.entries) ...[
            if (group.key.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(Gap.md, 10, Gap.md, 2),
                child: Text(
                  group.key,
                  style: context.type.labelSmall!.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            for (final key in group.value) tile(key),
          ],
          const SizedBox(height: Gap.xs),
        ],
      ),
    );
  }
}

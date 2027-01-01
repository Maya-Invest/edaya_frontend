import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'controls.dart';
import 'fields.dart';
import 'lang.dart';
import 'theme.dart';

/// Where half-typed forms wait while a tab reloads. The app decides whose
/// drafts these are and how long they live.
abstract interface class DraftStore {
  Map<String, Object?>? read(String key);
  void write(String key, Map<String, Object?>? values);
}

/// Tracks unsaved work so navigation can ask before losing it.
class Drafts {
  Drafts({this.store});

  final DraftStore? store;
  final _dirty = <Object, String?>{};
  final _saving = <Object>{};

  bool get dirty => _dirty.isNotEmpty;
  bool get saving => _saving.isNotEmpty;
  bool shouldWarnOnUnload() => dirty || saving;

  /// Unregistering a form (including on disposal) leaves its draft recoverable.
  void mark(Object owner, bool value, {String? draft}) {
    if (value) {
      _dirty[owner] = draft;
    } else {
      _dirty.remove(owner);
    }
  }

  /// A completed or disposed form can release only its own save.
  void hold(bool value, {Object? owner}) =>
      value ? _saving.add(owner ?? this) : _saving.remove(owner ?? this);

  void clear() => _dirty.clear();

  Future<bool> confirmLeave(BuildContext context) async {
    if (!dirty) return !saving;
    if (!await _allowDiscard(context)) return false;
    // Forget only the forms being left, while the old workspace still owns them.
    for (final key in _dirty.values.nonNulls) {
      store?.write(key, null);
    }
    clear();
    return true;
  }

  Future<bool> _allowDiscard(BuildContext context, {Object? owner}) async {
    if (saving) return false;
    if (owner != null && !_dirty.containsKey(owner)) return true;
    final pending = Map.of(_dirty);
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
    return discard == true && !saving && mapEquals(pending, _dirty);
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

/// Names the group of fields below it.
final class HeadItem extends FormItem {
  const HeadItem(this.text, {super.when});
  final String text;
}

/// Anything to read inside a form: a preview, a total, a consequence.
final class ViewItem extends FormItem {
  const ViewItem(this.builder, {super.when});
  final Widget Function(BuildContext context, FormValues values) builder;
}

/// Two short fields on one line, such as a start and an end.
final class PairItem extends FormItem {
  const PairItem(this.first, this.second, {super.when});
  final ValueItem first, second;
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

/// A day, as `2026-09-14`.
final class DateItem extends ValueItem {
  const DateItem(
    super.name,
    super.label, {
    String super.initial = '',
    super.help,
    super.when,
    this.required = true,
    this.first,
    this.last,
    this.check,
  });
  final bool required;
  final String? first, last;
  final String? Function(String value)? check;
}

/// A time of day, as `08:15`.
final class TimeItem extends ValueItem {
  const TimeItem(
    super.name,
    super.label, {
    String super.initial = '',
    super.help,
    super.when,
    this.required = true,
  });
  final bool required;
}

/// One record found by typing part of its name. The value is its id.
final class PickItem extends ValueItem {
  const PickItem(
    super.name,
    super.label, {
    required this.search,
    String super.initial = '',
    this.initialLabel,
    super.help,
    super.when,
    this.required = true,
    this.placeholder,
  });

  /// The same over a list that is already loaded.
  PickItem.of(
    String name,
    String label, {
    required Iterable<Pick> options,
    String initial = '',
    String? help,
    bool Function(FormValues values)? when,
    bool required = true,
    String? placeholder,
  }) : this(
         name,
         label,
         search: searchIn(options),
         initial: initial,
         initialLabel: options.where((o) => o.id == initial).firstOrNull?.label,
         help: help,
         when: when,
         required: required,
         placeholder: placeholder,
       );

  final Future<List<Pick>> Function(String text) search;
  final String? initialLabel, placeholder;
  final bool required;
}

/// Several records found by name. The value maps ids to labels.
final class ManyItem extends ValueItem {
  const ManyItem(
    super.name,
    super.label, {
    required this.search,
    Map<String, String> super.initial = const {},
    super.help,
    super.when,
    this.min = 0,
  });
  final Future<List<Pick>> Function(String text) search;
  final int min;
}

String _plain(String value) {
  const from = 'àâäçéèêëîïôöùûüœ’';
  const to = "aaaceeeeiioouuuo'";
  return value.toLowerCase().split('').map((char) {
    final at = from.indexOf(char);
    return at < 0 ? char : to[at];
  }).join();
}

/// Filters [options] by every word typed, ignoring case and accents.
Future<List<Pick>> Function(String text) searchIn(Iterable<Pick> options) => (text) async {
  final words = _plain(text).split(' ').where((word) => word.isNotEmpty);
  return [
    for (final option in options)
      if (words.every(_plain('${option.label} ${option.detail ?? ''}').contains)) option,
  ];
};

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
    this.draft,
  });

  final List<FormItem> items;
  final String submit;

  /// Returns a message to show when the change was refused, null on success.
  final Future<String?> Function(FormValues values) onSubmit;

  /// Runs once the draft no longer guards navigation.
  final VoidCallback onDone;
  final VoidCallback onCancel;
  final bool danger, allowUnchanged;

  /// Names this form so its entries survive a reload. Leave it out when the
  /// form asks for anything secret.
  final String? draft;

  /// The value that identifies one opening of the form. A record created with
  /// it is created once, however many times the form is sent.
  static const identity = r'$id';

  @override
  State<PanelForm> createState() => _PanelFormState();
}

class _PanelFormState extends State<PanelForm> with LevitStateMixin {
  late final _initial = <String, Object?>{
    for (final item in _fieldsOf(widget.items)) item.name: item.initial,
    for (final item in _fieldsOf(widget.items).whereType<PickItem>())
      '${item.name}#': item.initialLabel,
  };
  var _id = _newId();
  late final _restored = own(false.lx);

  static Iterable<ValueItem> _fieldsOf(Iterable<FormItem> items) sync* {
    for (final item in items) {
      switch (item) {
        case ValueItem():
          yield item;
        case PairItem():
          yield item.first;
          yield item.second;
        case NoteItem() || HeadItem() || ViewItem():
          break;
      }
    }
  }

  static String _newId() {
    final random = Random.secure();
    final b = List.generate(16, (_) => random.nextInt(256));
    b[6] = (b[6] & 15) | 64;
    b[8] = (b[8] & 63) | 128;
    final hex = b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}'
        '-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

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
    if (_drafts != null) return;
    _drafts = context.levit.findOrNull<Drafts>();
    _restore();
  }

  /// Brings back what a reload interrupted. Only values of the type the field
  /// expects come back, so an older draft can never break a newer form.
  void _restore() {
    final key = widget.draft;
    final saved = key == null ? null : _drafts?.store?.read(key);
    if (saved == null) return;
    final next = {..._initial};
    for (final e in _initial.entries) {
      final now = saved[e.key];
      if (now == null) continue;
      next[e.key] = switch (e.value) {
        Set() when now is List => {for (final v in now) '$v'},
        Map() when now is Map => {for (final v in now.entries) '${v.key}': '${v.value}'},
        String() when now is String => now,
        bool() when now is bool => now,
        null when now is String || now is bool || now is num => now,
        final before => before,
      };
    }
    // A successful change can make the old draft match the new defaults.
    // Retain its identity even when there is no unsaved edit to flag.
    if (saved[PanelForm.identity] case final String id) _id = id;
    if (!_changed(next)) return;
    _values.value = next;
    _drafts?.mark(this, true, draft: widget.draft);
    _restored.value = true;
  }

  void _keep(FormValues? values) {
    final key = widget.draft;
    if (key == null) return;
    _drafts?.store?.write(
      key,
      values == null
          ? null
          : {
              PanelForm.identity: _id,
              for (final e in values.entries)
                if (e.value case final value?) e.key: value is Set ? value.toList() : value,
            },
    );
  }

  void _startOver() {
    _keep(null);
    _id = _newId();
    for (final e in _fields.entries) {
      e.value.text = '${_initial[e.key]}';
    }
    Levit.batch(() {
      _restored.value = false;
      _errors.value = {};
      _values.value = {..._initial};
    });
    _drafts?.mark(this, false);
  }

  @override
  void dispose() {
    _drafts?.mark(this, false);
    if (_busy.value) _drafts?.hold(false, owner: this);
    for (final field in _fields.values) {
      field.dispose();
    }
    for (final node in _nodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  bool _changed(FormValues values) => values.entries.any((e) {
    if (e.key.endsWith('#')) return false;
    final before = _initial[e.key];
    final now = e.value;
    if (before is Iterable && now is Iterable) {
      return !setEquals(before.toSet(), now.toSet());
    }
    if (before is Map && now is Map) return !mapEquals(before, now);
    return before != now;
  });

  void _set(String name, Object? value, [String? label]) {
    if (_values.value[name] == value) return;
    final next = {..._values.value, name: value, '$name#': ?label};
    _values.value = next;
    if (_errors.value.containsKey(name)) {
      _errors.value = {..._errors.value}..remove(name);
    }
    final changed = _changed(next);
    _drafts?.mark(this, changed, draft: widget.draft);
    _keep(changed ? next : null);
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
      case DateItem():
        final day = '$value';
        if (day.isEmpty) {
          return item.required ? context.t('Choose a date.', 'Choisissez une date.') : null;
        }
        if (!isDay(day)) {
          return context.t('This is not a date.', 'Cette date n’existe pas.');
        }
        final lang = context.lang.code;
        if (item.first != null && day.compareTo(item.first!) < 0) {
          return context.t(
            'Choose ${shownDay(item.first!, lang)} or later.',
            'Choisissez le ${shownDay(item.first!, lang)} ou après.',
          );
        }
        if (item.last != null && day.compareTo(item.last!) > 0) {
          return context.t(
            'Choose ${shownDay(item.last!, lang)} or earlier.',
            'Choisissez le ${shownDay(item.last!, lang)} ou avant.',
          );
        }
        return item.check?.call(day);
      case TimeItem():
        if ('$value'.isEmpty && !item.required) return null;
        return isTime('$value')
            ? null
            : context.t('Enter a time such as 08:15.', 'Saisissez une heure comme 08:15.');
      case PickItem():
        return item.required && '$value'.isEmpty
            ? context.t('Choose from the list.', 'Choisissez dans la liste.')
            : null;
      case ManyItem():
        return (value! as Map).length < item.min
            ? context.t('Choose at least ${item.min}.', 'Choisissez-en au moins ${item.min}.')
            : null;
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
      for (final item in _fieldsOf(_visible(values)))
        if (item.when?.call(values) ?? true) item.name: ?_check(item, values[item.name]),
    };
    _errors.value = errors;
    if (errors.isNotEmpty) {
      _nodes[errors.keys.first]?.requestFocus();
      return;
    }
    _failure.value = '';
    _busy.value = true;
    _drafts?.hold(true, owner: this);
    // A form can be submitted with its defaults and no prior edit.
    _keep(values);
    final failure = await widget.onSubmit({
      PanelForm.identity: _id,
      for (final e in values.entries)
        e.key: e.value is String ? (e.value! as String).trim() : e.value,
    });
    _drafts?.hold(false, owner: this);
    if (!mounted) return;
    _busy.value = false;
    _failure.value = failure ?? '';
    if (failure != null) return;
    _keep(null);
    _drafts?.mark(this, false);
    widget.onDone();
  }

  Future<void> _cancel() async {
    if (_busy.value) return;
    final drafts = _drafts;
    if (drafts != null && !await drafts._allowDiscard(context, owner: this)) return;
    if (!mounted) return;
    _keep(null);
    drafts?.mark(this, false);
    widget.onCancel();
  }

  Widget _item(
    FormItem item,
    FormValues values,
    Map<String, String> errors,
    bool enabled,
    bool first,
  ) {
    final type = context.type;
    switch (item) {
      case NoteItem():
        return Notice(item.text, tone: item.tone);
      case HeadItem():
        return Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Semantics(header: true, child: Text(item.text, style: type.titleMedium)),
        );
      case ViewItem():
        return item.builder(context, values);
      case PairItem():
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _item(item.first, values, errors, enabled, first)),
            const SizedBox(width: Gap.md),
            Expanded(child: _item(item.second, values, errors, enabled, false)),
          ],
        );
      case ValueItem():
        break;
    }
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
          () => TextEditingController(text: '${values[item.name]}'),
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
      case DateItem():
        return labelled(
          DateField(
            key: ValueKey('field-${item.name}'),
            value: '${values[item.name]}',
            first: item.first,
            last: item.last,
            enabled: enabled,
            error: error,
            onChanged: (value) => _set(item.name, value),
          ),
        );
      case TimeItem():
        return labelled(
          TimeField(
            key: ValueKey('field-${item.name}'),
            value: '${values[item.name]}',
            enabled: enabled,
            error: error,
            onChanged: (value) => _set(item.name, value),
          ),
        );
      case PickItem():
        return labelled(
          PickField(
            key: ValueKey('field-${item.name}'),
            search: item.search,
            value: '${values[item.name]}',
            label: values['${item.name}#'] as String?,
            placeholder: item.placeholder,
            enabled: enabled,
            onChanged: (pick) => _set(item.name, pick?.id ?? '', pick?.label ?? ''),
          ),
          showError: true,
        );
      case ManyItem():
        return labelled(
          ManyField(
            key: ValueKey('field-${item.name}'),
            search: item.search,
            value: Map<String, String>.from(values[item.name]! as Map),
            enabled: enabled,
            onChanged: (value) => _set(item.name, value),
          ),
          showError: true,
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
      final restored = _restored();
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
                    if (restored) ...[
                      Notice(
                        context.t(
                          'We kept what you had typed before the page closed.',
                          'Votre saisie d’avant la fermeture de la page a été conservée.',
                        ),
                        action: TextButton(
                          onPressed: busy ? null : _startOver,
                          child: Text(context.t('Start over', 'Recommencer')),
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],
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

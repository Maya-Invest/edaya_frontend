import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'controls.dart';
import 'crest.dart';
import 'lang.dart';
import 'theme.dart';

/// Reads what people type or paste as a day: 14/09/2026, 2026-09-14, 14-9-2026.
/// Anything else comes back unchanged so the field can say it is wrong.
String isoDay(String raw, String language) {
  final value = raw.trim();
  final iso = RegExp(r'^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})(?:[T\s].*)?$').firstMatch(value);
  final local = RegExp(r'^(\d{1,2})[-/.\s](\d{1,2})[-/.\s](\d{4})$').firstMatch(value);
  if (iso == null && local == null) return value;
  final dayFirst = local != null && (language == 'fr' || int.parse(local[1]!) > 12);
  final year = iso?[1] ?? local![3]!;
  final month = iso?[2] ?? local![dayFirst ? 2 : 1]!;
  final day = iso?[3] ?? local![dayFirst ? 1 : 2]!;
  final result = '$year-${month.padLeft(2, '0')}-${day.padLeft(2, '0')}';
  return isDay(result) ? result : value;
}

bool isDay(String value) {
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) return false;
  final parsed = DateTime.tryParse('${value}T00:00:00Z');
  return parsed != null && parsed.toIso8601String().substring(0, 10) == value;
}

String shownDay(String iso, String language) =>
    !isDay(iso) ? iso : (language == 'fr' ? iso.split('-').reversed.join('/') : iso);

/// Reads 8:15, 08h15, 8h, 0815 as 08:15.
String isoTime(String raw) {
  final value = raw.trim().toLowerCase();
  final match =
      RegExp(r'^(\d{1,2})\s*[:h.]\s*(\d{2})?(?::\d{2}.*)?$').firstMatch(value) ??
      RegExp(r'^(\d{2})(\d{2})$').firstMatch(value);
  if (match == null) return raw.trim();
  final hour = int.parse(match[1]!), minute = int.parse(match[2] ?? '0');
  if (hour > 23 || minute > 59) return raw.trim();
  return '${'$hour'.padLeft(2, '0')}:${'$minute'.padLeft(2, '0')}';
}

bool isTime(String value) => RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(value);

/// A field whose text and value differ, such as a day shown as 14/09/2026.
class _ParsedField extends StatefulWidget {
  const _ParsedField({
    required this.value,
    required this.onChanged,
    required this.show,
    required this.parse,
    required this.hint,
    this.suffix,
    this.enabled = true,
    this.error,
  });

  final String value, hint;
  final ValueChanged<String> onChanged;
  final String Function(String value) show, parse;
  final Widget? suffix;
  final bool enabled;
  final String? error;

  @override
  State<_ParsedField> createState() => _ParsedFieldState();
}

class _ParsedFieldState extends State<_ParsedField> with LevitStateMixin {
  late final _text = own(TextEditingController(text: widget.show(widget.value)));
  late final _focus = own(FocusNode());

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus && mounted) _text.text = widget.show(widget.value);
    });
  }

  @override
  void didUpdateWidget(_ParsedField old) {
    super.didUpdateWidget(old);
    if (widget.value != old.value && widget.parse(_text.text) != widget.value) {
      _text.text = widget.show(widget.value);
    }
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _text,
    focusNode: _focus,
    enabled: widget.enabled,
    keyboardType: TextInputType.datetime,
    onChanged: (raw) => widget.onChanged(widget.parse(raw)),
    decoration: InputDecoration(
      hintText: widget.hint,
      errorText: widget.error,
      suffixIcon: widget.suffix,
      suffixIconConstraints: const BoxConstraints(minWidth: 38, minHeight: 36),
    ),
  );
}

/// A day, typed or picked. Its value is `2026-09-14`, or the raw text while
/// it is not a day yet.
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.value,
    required this.onChanged,
    this.first,
    this.last,
    this.enabled = true,
    this.error,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final String? first, last, error;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final language = context.lang.code;
    DateTime? day(String? iso) => iso != null && isDay(iso) ? DateTime.parse(iso) : null;
    return _ParsedField(
      value: value,
      enabled: enabled,
      error: error,
      onChanged: onChanged,
      show: (value) => shownDay(value, language),
      parse: (raw) => isoDay(raw, language),
      hint: language == 'fr' ? 'jj/mm/aaaa' : 'yyyy-mm-dd',
      suffix: IconButton(
        tooltip: context.t('Open the calendar', 'Ouvrir le calendrier'),
        icon: const Icon(Icons.calendar_today_outlined, size: 18),
        onPressed: !enabled
            ? null
            : () async {
                final from = day(first) ?? DateTime(1930);
                final to = day(last) ?? DateTime(DateTime.now().year + 10, 12, 31);
                var start = day(value) ?? DateTime.now();
                if (start.isBefore(from)) start = from;
                if (start.isAfter(to)) start = to;
                final picked = await showDatePicker(
                  context: context,
                  initialDate: start,
                  firstDate: from,
                  lastDate: to,
                );
                if (picked != null) {
                  onChanged(
                    '${picked.year}-${'${picked.month}'.padLeft(2, '0')}'
                    '-${'${picked.day}'.padLeft(2, '0')}',
                  );
                }
              },
      ),
    );
  }
}

/// A time of day such as `08:15`.
class TimeField extends StatelessWidget {
  const TimeField({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    this.error,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final bool enabled;
  final String? error;

  @override
  Widget build(BuildContext context) => _ParsedField(
    value: value,
    enabled: enabled,
    error: error,
    onChanged: onChanged,
    show: (value) => value,
    parse: isoTime,
    hint: '08:15',
  );
}

/// One thing that can be picked.
class Pick {
  const Pick(this.id, this.label, [this.detail]);
  final String id, label;
  final String? detail;
}

/// Picks one or several records from a list too long to show, by typing part
/// of a name. [search] gets an empty text when the list first opens.
class PickField extends StatelessWidget {
  const PickField({
    super.key,
    required this.search,
    required this.onChanged,
    this.value,
    this.label,
    this.placeholder,
    this.enabled = true,
    this.clearable = true,
  });

  final Future<List<Pick>> Function(String text) search;
  final String? value, label, placeholder;
  final ValueChanged<Pick?> onChanged;
  final bool enabled, clearable;

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    final chosen = value != null && value!.isNotEmpty;
    return Popover(
      width: 340,
      anchor: (context, toggle, open) => Semantics(
        button: true,
        expanded: open,
        child: InkWell(
          onTap: enabled ? toggle : null,
          borderRadius: BorderRadius.circular(Corner.control),
          child: InputDecorator(
            isFocused: open,
            isEmpty: false,
            decoration: InputDecoration(
              enabled: enabled,
              suffixIconConstraints: const BoxConstraints(minWidth: 34, minHeight: 36),
              suffixIcon: chosen && clearable && enabled
                  ? IconButton(
                      tooltip: context.t('Clear', 'Effacer'),
                      icon: const Icon(Icons.close, size: 17),
                      onPressed: () => onChanged(null),
                    )
                  : Icon(Icons.expand_more, size: 19, color: c.muted),
            ),
            child: Text(
              chosen ? label ?? value! : placeholder ?? context.t('Choose', 'Choisir'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.bodyMedium!.copyWith(color: chosen ? null : c.muted),
            ),
          ),
        ),
      ),
      content: (context, close) => PickList(
        search: search,
        selected: {if (chosen) value!},
        onPick: (pick) {
          close();
          onChanged(pick);
        },
      ),
    );
  }
}

/// The searchable list inside a picker.
class PickList extends StatefulWidget {
  const PickList({super.key, required this.search, required this.onPick, this.selected = const {}});

  final Future<List<Pick>> Function(String text) search;
  final ValueChanged<Pick> onPick;
  final Set<String> selected;

  @override
  State<PickList> createState() => _PickListState();
}

class _PickListState extends State<PickList> with LevitStateMixin {
  late final _query = own(LxVar('', isSensitive: true));
  late final _cursor = own(0.lx);
  late final _found = own(
    lxAsyncComputed(() => widget.search(_query()), emitWaitingOnRecompute: true, isSensitive: true),
  );
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _move(int delta) {
    final count = _found.value.lastValue?.length ?? 0;
    if (count > 0) _cursor.value = (_cursor.value + delta) % count;
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.arrowDown): () => _move(1),
      const SingleActivator(LogicalKeyboardKey.arrowUp): () => _move(-1),
    },
    child: LWatch(() {
      final status = _found();
      final picks = status.lastValue ?? const <Pick>[];
      final cursor = _cursor();
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(Gap.sm),
            child: TextField(
              autofocus: true,
              onChanged: (value) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 200), () {
                  if (!mounted) return;
                  Levit.batch(() {
                    _query.value = value.trim();
                    _cursor.value = 0;
                  });
                });
              },
              onSubmitted: (_) {
                if (cursor < picks.length) widget.onPick(picks[cursor]);
              },
              decoration: InputDecoration(
                hintText: context.t('Search', 'Rechercher'),
                prefixIcon: Icon(Icons.search, size: 18, color: context.ed.muted),
                suffixIcon: status.isWaiting
                    ? const Center(widthFactor: 1.6, child: Loader(size: 16))
                    : null,
              ),
            ),
          ),
          if (status is LxError)
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.md, 0, Gap.md, Gap.md),
              child: Notice(
                context.t('The list could not be loaded.', 'La liste n’a pas pu être chargée.'),
                tone: Tone.danger,
                action: TextButton(
                  onPressed: _found.refresh,
                  child: Text(context.t('Try again', 'Réessayer')),
                ),
              ),
            )
          else if (picks.isEmpty && !status.isWaiting)
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.md, Gap.xs, Gap.md, Gap.lg),
              child: Text(
                context.t('Nothing matches.', 'Aucun résultat.'),
                style: context.type.bodySmall,
              ),
            )
          else
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.only(bottom: 6),
                itemCount: picks.length,
                itemBuilder: (context, i) => ColoredBox(
                  color: i == cursor ? context.ed.wash : Colors.transparent,
                  child: PopoverOption(
                    label: picks[i].label,
                    detail: picks[i].detail,
                    selected: widget.selected.contains(picks[i].id),
                    onTap: () => widget.onPick(picks[i]),
                  ),
                ),
              ),
            ),
        ],
      );
    }),
  );
}

/// Several picked records as removable chips, and a picker to add more.
class ManyField extends StatelessWidget {
  const ManyField({
    super.key,
    required this.search,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final Future<List<Pick>> Function(String text) search;

  /// Labels by id, in the order they were picked.
  final Map<String, String> value;
  final ValueChanged<Map<String, String>> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (value.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: Gap.sm),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final e in value.entries)
                InputChip(
                  label: Text(e.value),
                  backgroundColor: context.ed.tint,
                  side: BorderSide.none,
                  deleteButtonTooltipMessage: context.t('Remove', 'Retirer'),
                  onDeleted: enabled ? () => onChanged({...value}..remove(e.key)) : null,
                ),
            ],
          ),
        ),
      PickField(
        search: search,
        enabled: enabled,
        placeholder: context.t('Add', 'Ajouter'),
        onChanged: (pick) {
          if (pick != null) onChanged({...value, pick.id: pick.label});
        },
      ),
    ],
  );
}

/// The sections of one record. They scroll sideways rather than wrap.
class TabStrip extends StatelessWidget {
  const TabStrip({
    super.key,
    required this.value,
    required this.tabs,
    required this.onChanged,
    this.closed = const {},
  });

  final String value;
  final Map<String, String> tabs;

  /// Tabs that are announced but cannot be opened yet.
  final Set<String> closed;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final tab in tabs.entries)
            Semantics(
              button: true,
              enabled: !closed.contains(tab.key),
              selected: tab.key == value,
              child: InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: closed.contains(tab.key) ? null : () => onChanged(tab.key),
                child: Container(
                  height: isCompact(context) ? 44 : 38,
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        width: 2.5,
                        color: tab.key == value ? c.primary : Colors.transparent,
                      ),
                    ),
                  ),
                  child: Text(
                    tab.value,
                    style: context.type.labelMedium!.copyWith(
                      color: closed.contains(tab.key)
                          ? c.muted.withValues(alpha: .6)
                          : tab.key == value
                          ? c.ink
                          : c.muted,
                      fontWeight: tab.key == value ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Asks before something that cannot be undone from the same place.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String detail,
  required String action,
  bool danger = false,
}) async =>
    await showLevitDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Text(detail),
        ),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.t('Cancel', 'Annuler')),
          ),
          BusyButton(
            label: action,
            busy: false,
            danger: danger,
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    ) ??
    false;

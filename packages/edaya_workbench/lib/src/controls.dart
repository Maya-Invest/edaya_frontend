import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'crest.dart';
import 'lang.dart';
import 'theme.dart';

enum Tone { neutral, primary, ok, warn, danger, info }

extension ToneColors on Tone {
  Color ink(Ed c) => switch (this) {
    Tone.neutral => c.muted,
    Tone.primary => c.onTint,
    Tone.ok => c.ok,
    Tone.warn => c.warn,
    Tone.danger => c.danger,
    Tone.info => c.info,
  };
  Color soft(Ed c) => switch (this) {
    Tone.neutral => c.fill,
    Tone.primary => c.tint,
    Tone.ok => c.okSoft,
    Tone.warn => c.warnSoft,
    Tone.danger => c.dangerSoft,
    Tone.info => c.infoSoft,
  };
  IconData get icon => switch (this) {
    Tone.neutral => Icons.circle_outlined,
    Tone.primary => Icons.radio_button_checked,
    Tone.ok => Icons.check_circle_outline,
    Tone.warn => Icons.error_outline,
    Tone.danger => Icons.highlight_off,
    Tone.info => Icons.info_outline,
  };
}

/// A state. The shape of the icon repeats what the color says.
class StatusPill extends StatelessWidget {
  const StatusPill(this.label, {super.key, this.tone = Tone.neutral, this.icon});

  final String label;
  final Tone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 3, 9, 3),
      decoration: BoxDecoration(color: tone.soft(c), borderRadius: BorderRadius.circular(99)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon ?? tone.icon, size: 14, color: tone.ink(c)),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.labelSmall!.copyWith(
                color: tone.ink(c),
                fontWeight: FontWeight.w600,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Whether the reader enlarged text so much that things side by side should
/// stand under each other.
bool largeText(BuildContext context) => MediaQuery.textScalerOf(context).scale(10) > 13;

/// A message that belongs to the surface it sits on.
class Notice extends StatelessWidget {
  const Notice(this.text, {super.key, this.tone = Tone.info, this.action, this.live = false});

  final String text;
  final Tone tone;
  final Widget? action;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    final below = action != null && largeText(context);
    return Semantics(
      liveRegion: live,
      child: Container(
        padding: const EdgeInsets.all(Gap.md),
        decoration: BoxDecoration(
          color: tone.soft(c),
          borderRadius: BorderRadius.circular(Corner.control),
        ),
        child: Row(
          crossAxisAlignment: action == null ? CrossAxisAlignment.start : CrossAxisAlignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(tone.icon, size: 18, color: tone.ink(c)),
            ),
            const SizedBox(width: Gap.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    text,
                    style: context.type.bodyMedium!.copyWith(
                      color: tone == Tone.neutral ? c.ink : tone.ink(c),
                    ),
                  ),
                  if (below) action!,
                ],
              ),
            ),
            if (action != null && !below) ...[const SizedBox(width: Gap.sm), action!],
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    this.detail,
    this.icon = Icons.inbox_outlined,
    this.action,
  });

  final String title;
  final String? detail;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Gap.xxl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Semantics(
            liveRegion: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 32, color: c.outline),
                const SizedBox(height: Gap.md),
                Text(title, textAlign: TextAlign.center, style: context.type.titleMedium),
                if (detail != null) ...[
                  const SizedBox(height: Gap.xs),
                  Text(detail!, textAlign: TextAlign.center, style: context.type.bodySmall),
                ],
                if (action != null) ...[const SizedBox(height: Gap.lg), action!],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class FailedState extends StatelessWidget {
  const FailedState({super.key, required this.message, required this.retry});

  final String message;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: Icons.cloud_off_outlined,
    title: context.t('This could not be loaded', 'Chargement impossible'),
    detail: message,
    action: OutlinedButton(onPressed: retry, child: Text(context.t('Retry', 'Réessayer'))),
  );
}

class LoadingState extends StatelessWidget {
  const LoadingState({super.key, this.label});
  final String? label;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(Gap.xxl),
      child: Semantics(
        liveRegion: true,
        label: label ?? context.t('Loading', 'Chargement'),
        child: const Loader(),
      ),
    ),
  );
}

/// A definition list. Labels and values share one baseline grid.
class Facts extends StatelessWidget {
  const Facts(this.rows, {super.key, this.labelWidth = 148});

  final List<(String, Object?)> rows;
  final double labelWidth;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (label, value) in rows)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: MergeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: labelWidth,
                  child: Text(label, style: context.type.bodySmall!.copyWith(height: 1.55)),
                ),
                const SizedBox(width: Gap.md),
                Expanded(
                  child: value is Widget
                      ? Align(alignment: AlignmentDirectional.centerStart, child: value)
                      : Text('${value ?? '—'}', style: context.type.bodyMedium),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

/// An identifier that can be copied. Shown in full: people paste these.
class CopyableId extends StatelessWidget {
  const CopyableId(this.value, {super.key, this.style});

  final String value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Flexible(child: Text(value, style: style ?? context.type.bodySmall!.copyWith(height: 1.55))),
      const SizedBox(width: Gap.xs),
      Semantics(
        button: true,
        label: context.t('Copy', 'Copier'),
        child: Tooltip(
          message: context.t('Copy', 'Copier'),
          excludeFromSemantics: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(4),
            onTap: () async {
              final message = context.t('Copied', 'Copié');
              final messenger = ScaffoldMessenger.of(context);
              await Clipboard.setData(ClipboardData(text: value));
              showToast(messenger, message);
            },
            child: Padding(
              padding: const EdgeInsets.all(3),
              child: Icon(Icons.copy_outlined, size: 14, color: context.ed.muted),
            ),
          ),
        ),
      ),
    ],
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  Widget _title(BuildContext context) =>
      Semantics(header: true, child: Text(text, style: context.type.titleSmall));

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Gap.xl, bottom: Gap.sm),
    child: largeText(context)
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [_title(context), ?trailing],
          )
        : Row(
            children: [
              Expanded(child: _title(context)),
              ?trailing,
            ],
          ),
  );
}

void showToast(ScaffoldMessengerState messenger, String message, {Tone tone = Tone.ok}) {
  final width = MediaQuery.sizeOf(messenger.context).width;
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        // Above the buttons at the foot of a panel, which stay in reach.
        margin: EdgeInsets.only(
          left: width < 480 ? Gap.lg : (width - 400) / 2,
          right: width < 480 ? Gap.lg : (width - 400) / 2,
          bottom: 84,
        ),
        duration: const Duration(seconds: 4),
        content: Row(
          children: [
            Icon(tone.icon, size: 20, color: tone == Tone.ok ? const Color(0xFF86EFAC) : Ed.amber),
            const SizedBox(width: Gap.sm),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
}

/// A filled button that shows its own progress and cannot be pressed twice.
class BusyButton extends StatelessWidget {
  const BusyButton({
    super.key,
    required this.label,
    required this.busy,
    required this.onPressed,
    this.danger = false,
    this.icon,
  });

  final String label;
  final bool busy;
  final bool danger;
  final IconData? icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    return FilledButton(
      style: !danger
          ? null
          : ButtonStyle(
              foregroundColor: WidgetStatePropertyAll(c.onDanger),
              backgroundColor: WidgetStateProperty.resolveWith(
                (s) => s.contains(WidgetState.hovered) ? c.dangerHover : c.danger,
              ),
            ),
      onPressed: busy ? () {} : onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (busy) ...[
            Loader(size: 16, color: danger ? c.onDanger : c.onPrimary),
            const SizedBox(width: Gap.sm),
          ] else if (icon != null) ...[
            Icon(icon, size: 18),
            const SizedBox(width: Gap.sm),
          ],
          Flexible(child: Text(label)),
        ],
      ),
    );
  }
}

/// Two to four exclusive options, all visible.
class Segmented<T> extends StatelessWidget {
  const Segmented({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.label,
    this.expand = false,
  });

  final T value;
  final Map<T, String> options;
  final ValueChanged<T>? onChanged;
  final String? label;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    Widget option(MapEntry<T, String> entry) {
      final selected = entry.key == value;
      return Semantics(
        inMutuallyExclusiveGroup: true,
        checked: selected,
        button: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onChanged == null ? null : () => onChanged!(entry.key),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            constraints: const BoxConstraints(minHeight: 32),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: expand ? Alignment.center : null,
            decoration: BoxDecoration(
              color: selected ? c.surface : c.surface.withValues(alpha: 0),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: selected ? c.outline.withValues(alpha: .45) : Colors.transparent,
              ),
            ),
            child: Center(
              widthFactor: 1,
              child: Text(
                entry.value,
                textAlign: TextAlign.center,
                style: context.type.labelMedium!.copyWith(
                  color: selected ? c.ink : c.muted,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      );
    }

    final bar = Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: c.fill,
        borderRadius: BorderRadius.circular(Corner.control + 1),
      ),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        children: [
          for (final entry in options.entries)
            expand ? Expanded(child: option(entry)) : option(entry),
        ],
      ),
    );
    return Semantics(
      container: true,
      label: label,
      // Long words or large text on a narrow screen scroll instead of spilling.
      child: expand ? bar : SingleChildScrollView(scrollDirection: Axis.horizontal, child: bar),
    );
  }
}

/// Anchors [content] below [anchor]. Closes on Escape or an outside press.
class Popover extends StatefulWidget {
  const Popover({super.key, required this.anchor, required this.content, this.width = 280});

  final Widget Function(BuildContext context, VoidCallback toggle, bool open) anchor;
  final Widget Function(BuildContext context, VoidCallback close) content;
  final double width;

  @override
  State<Popover> createState() => _PopoverState();
}

class _PopoverState extends State<Popover> with LevitStateMixin {
  final _portal = OverlayPortalController();
  final _link = LayerLink();
  final _anchorKey = GlobalKey();
  late final _open = own(false.lx);
  var _alignEnd = false;
  var _above = false;

  void _toggle() {
    if (_open.value) return _close();
    final box = _anchorKey.currentContext!.findRenderObject()! as RenderBox;
    final screen = MediaQuery.sizeOf(context);
    final origin = box.localToGlobal(Offset.zero);
    _alignEnd = origin.dx + widget.width > screen.width - Gap.lg;
    _above = origin.dy + box.size.height > screen.height * .62;
    _open.value = true;
    _portal.show();
  }

  void _close() {
    if (!_open.value) return;
    _portal.hide();
    _open.value = false;
  }

  @override
  Widget build(BuildContext context) => CompositedTransformTarget(
    link: _link,
    child: TapRegion(
      groupId: this,
      onTapOutside: (_) => _close(),
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (_) => LScope.capture(
          context,
          child: Align(
            alignment: Alignment.topLeft,
            child: CompositedTransformFollower(
              link: _link,
              showWhenUnlinked: false,
              targetAnchor: switch ((_above, _alignEnd)) {
                (false, false) => Alignment.bottomLeft,
                (false, true) => Alignment.bottomRight,
                (true, false) => Alignment.topLeft,
                (true, true) => Alignment.topRight,
              },
              followerAnchor: switch ((_above, _alignEnd)) {
                (false, false) => Alignment.topLeft,
                (false, true) => Alignment.topRight,
                (true, false) => Alignment.bottomLeft,
                (true, true) => Alignment.bottomRight,
              },
              offset: Offset(0, _above ? -6 : 6),
              child: TapRegion(
                groupId: this,
                child: CallbackShortcuts(
                  bindings: {const SingleActivator(LogicalKeyboardKey.escape): _close},
                  child: FocusScope(
                    autofocus: true,
                    child: Container(
                      width: widget.width,
                      constraints: const BoxConstraints(maxHeight: 380),
                      decoration: BoxDecoration(
                        color: context.ed.surface,
                        borderRadius: BorderRadius.circular(Corner.surface),
                        border: Border.all(color: context.ed.line),
                        boxShadow: const [
                          BoxShadow(color: Color(0x290F172A), blurRadius: 24, offset: Offset(0, 8)),
                        ],
                      ),
                      child: Material(
                        type: MaterialType.transparency,
                        clipBehavior: Clip.antiAlias,
                        borderRadius: BorderRadius.circular(Corner.surface),
                        child: widget.content(context, _close),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        child: KeyedSubtree(
          key: _anchorKey,
          child: LWatch(() => widget.anchor(context, _toggle, _open())),
        ),
      ),
    ),
  );
}

/// One choice inside a [Popover].
class PopoverOption extends StatelessWidget {
  const PopoverOption({
    super.key,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.detail,
    this.leading,
    this.autofocus = false,
  });

  final String label;
  final String? detail;
  final Widget? leading;
  final bool selected, autofocus;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: InkWell(
      autofocus: autofocus,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: 9),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: Gap.sm)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: context.type.labelMedium),
                  if (detail != null && detail!.isNotEmpty)
                    Text(detail!, style: context.type.labelSmall),
                ],
              ),
            ),
            if (selected) Icon(Icons.check, size: 18, color: context.ed.primary),
          ],
        ),
      ),
    ),
  );
}

/// The pressed face of a filter: quiet when unset, tinted with its value and a
/// clear control once it narrows the list.
class FilterFace extends StatelessWidget {
  const FilterFace({
    super.key,
    required this.label,
    required this.onTap,
    this.value,
    this.onClear,
    this.open = false,
  });

  final String label;
  final String? value;
  final bool open;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    final active = value != null;
    final ink = active ? c.onTint : c.ink;
    return Material(
      color: active ? c.tint : c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Corner.control),
        side: BorderSide(
          color: open
              ? c.primary
              : active
              ? c.primary.withValues(alpha: .5)
              : c.outline.withValues(alpha: .55),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            button: true,
            expanded: open,
            child: InkWell(
              onTap: onTap,
              child: Container(
                constraints: const BoxConstraints(minHeight: 36, maxWidth: 260),
                padding: EdgeInsetsDirectional.only(start: 11, end: active ? 6 : 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text.rich(
                        TextSpan(
                          text: active ? '$label  ' : label,
                          style: TextStyle(color: active ? ink.withValues(alpha: .8) : ink),
                          children: [
                            if (active)
                              TextSpan(
                                text: value,
                                style: TextStyle(fontWeight: FontWeight.w600, color: ink),
                              ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.labelMedium,
                      ),
                    ),
                    if (!active) ...[
                      const SizedBox(width: 2),
                      Icon(Icons.expand_more, size: 18, color: c.muted),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (active && onClear != null)
            Semantics(
              button: true,
              label: context.t('Clear $label', 'Effacer $label'),
              child: InkWell(
                onTap: onClear,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 10, 9, 10),
                  child: Icon(Icons.close, size: 16, color: ink),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A filter over a short, fixed list.
class ChoiceFilter<T extends Object> extends StatelessWidget {
  const ChoiceFilter({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final T? value;
  final Map<T, String> options;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) => Popover(
    width: 232,
    anchor: (context, toggle, open) => FilterFace(
      label: label,
      open: open,
      value: value == null ? null : options[value] ?? '$value',
      onTap: toggle,
      onClear: () => onChanged(null),
    ),
    content: (context, close) => ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.symmetric(vertical: 6),
      children: [
        for (final (index, entry) in options.entries.indexed)
          PopoverOption(
            label: entry.value,
            selected: entry.key == value,
            autofocus: value == null ? index == 0 : entry.key == value,
            onTap: () {
              close();
              onChanged(entry.key == value ? null : entry.key);
            },
          ),
      ],
    ),
  );
}

/// A free-text filter for exact values such as an event key.
class TextFilter extends StatelessWidget {
  const TextFilter({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.hint,
  });

  final String label;
  final String? value, hint;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => Popover(
    anchor: (context, toggle, open) => FilterFace(
      label: label,
      open: open,
      value: value,
      onTap: toggle,
      onClear: () => onChanged(null),
    ),
    content: (context, close) => LLocalState<TextEditingController>(
      create: () => TextEditingController(text: value),
      builder: (context, field) {
        void apply() {
          close();
          final text = field.text.trim();
          onChanged(text.isEmpty ? null : text);
        }

        return Padding(
          padding: const EdgeInsets.all(Gap.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              TextField(
                controller: field,
                autofocus: true,
                onSubmitted: (_) => apply(),
                decoration: InputDecoration(hintText: hint ?? label),
              ),
              const SizedBox(height: Gap.sm),
              FilledButton(onPressed: apply, child: Text(context.t('Apply', 'Appliquer'))),
            ],
          ),
        );
      },
    ),
  );
}

/// A UTC day range with the ranges people ask for first.
class PeriodFilter extends StatelessWidget {
  const PeriodFilter({super.key, required this.from, required this.to, required this.onChanged});

  final String? from, to;
  final void Function(String? from, String? to) onChanged;

  static String day(DateTime value) => value.toUtc().toIso8601String().substring(0, 10);

  @override
  Widget build(BuildContext context) {
    final lang = context.lang;
    final active = from != null || to != null;
    final value = !active
        ? null
        : from == to
        ? lang.date(from, utc: true)
        : from == null
        ? '→ ${lang.date(to, utc: true)}'
        : to == null
        ? '${lang.date(from, utc: true)} →'
        : '${lang.day(from)} – ${lang.day(to)}';
    final now = DateTime.now().toUtc();
    final presets = {
      context.t('Today', 'Aujourd’hui'): 0,
      context.t('Last 7 days', '7 derniers jours'): 6,
      context.t('Last 30 days', '30 derniers jours'): 29,
    };
    return Popover(
      width: 264,
      anchor: (context, toggle, open) => FilterFace(
        label: context.t('Period', 'Période'),
        open: open,
        value: value,
        onTap: toggle,
        onClear: () => onChanged(null, null),
      ),
      content: (context, close) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 6),
          for (final (index, entry) in presets.entries.indexed)
            PopoverOption(
              label: entry.key,
              autofocus: index == 0,
              selected: to == day(now) && from == day(now.subtract(Duration(days: entry.value))),
              onTap: () {
                close();
                onChanged(day(now.subtract(Duration(days: entry.value))), day(now));
              },
            ),
          const Divider(height: 12),
          PopoverOption(
            label: context.t('Choose dates…', 'Choisir les dates…'),
            leading: const Icon(Icons.date_range_outlined, size: 18),
            onTap: () async {
              close();
              final range = await showDateRangePicker(
                context: context,
                firstDate: DateTime(2020),
                lastDate: DateTime(now.year, now.month, now.day),
                initialDateRange: from != null && to != null
                    ? DateTimeRange(start: DateTime.parse(from!), end: DateTime.parse(to!))
                    : null,
                builder: (context, child) => Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420, maxHeight: 560),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(Corner.surface),
                      child: child,
                    ),
                  ),
                ),
              );
              if (range == null) return;
              // The picker works in calendar days; the API filters UTC days.
              String plain(DateTime d) => day(DateTime.utc(d.year, d.month, d.day));
              onChanged(plain(range.start), plain(range.end));
            },
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.md, 2, Gap.md, Gap.md),
            child: Text(
              context.t('Days are counted in UTC.', 'Les jours sont comptés en UTC.'),
              style: context.type.labelSmall,
            ),
          ),
        ],
      ),
    );
  }
}

/// Search that applies as you type. Press / anywhere on the page to focus it.
class SearchField extends StatefulWidget {
  const SearchField({
    super.key,
    required this.value,
    required this.onChanged,
    required this.hint,
    this.width = 264,
  });

  final String value, hint;
  final double width;
  final ValueChanged<String> onChanged;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> with LevitStateMixin {
  late final _text = own(TextEditingController(text: widget.value));
  late final _focus = own(FocusNode(debugLabel: 'page search'));
  late final _filled = own(widget.value.isNotEmpty.lx);
  Timer? _debounce;
  late String _sent = widget.value;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_slash);
  }

  bool _slash(KeyEvent event) {
    if (event is! KeyDownEvent || event.character != '/' || !mounted) return false;
    if (!TickerMode.valuesOf(context).enabled || ModalRoute.of(context)?.isCurrent == false) {
      return false;
    }
    final focused = FocusManager.instance.primaryFocus?.context?.widget;
    if (focused is EditableText) return false;
    _focus.requestFocus();
    return true;
  }

  @override
  void didUpdateWidget(SearchField old) {
    super.didUpdateWidget(old);
    // Follow the URL, but never overwrite what is being typed.
    if (widget.value != old.value && widget.value != _sent) {
      _sent = widget.value;
      _text.text = widget.value;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _filled.value = widget.value.isNotEmpty;
      });
    }
  }

  void _send() {
    _debounce?.cancel();
    final value = _text.text.trim();
    if (value == _sent) return;
    _sent = value;
    widget.onChanged(value);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_slash);
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: widget.width,
    child: LWatch(
      () => TextField(
        controller: _text,
        focusNode: _focus,
        textInputAction: TextInputAction.search,
        style: context.type.bodyMedium,
        onChanged: (value) {
          _filled.value = value.isNotEmpty;
          _debounce?.cancel();
          _debounce = Timer(const Duration(milliseconds: 300), _send);
        },
        onSubmitted: (_) => _send(),
        decoration: InputDecoration(
          hintText: widget.hint,
          contentPadding: const EdgeInsets.symmetric(vertical: 9),
          prefixIcon: Icon(Icons.search, size: 19, color: context.ed.muted),
          prefixIconConstraints: const BoxConstraints(minWidth: 38, minHeight: 36),
          suffixIconConstraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          suffixIcon: _filled()
              ? IconButton(
                  tooltip: context.t('Clear search', 'Effacer la recherche'),
                  icon: const Icon(Icons.close, size: 17),
                  onPressed: () {
                    _text.clear();
                    _filled.value = false;
                    _send();
                  },
                )
              : isCompact(context)
              ? null
              : ExcludeSemantics(
                  child: Center(widthFactor: 1, child: Text('/', style: context.type.labelSmall)),
                ),
        ),
      ),
    ),
  );
}

/// Previous / next with the range in view.
class Pager extends StatelessWidget {
  const Pager({
    super.key,
    required this.offset,
    required this.count,
    required this.onPrevious,
    required this.onNext,
    this.total,
  });

  final int offset, count;
  final int? total;
  final VoidCallback? onPrevious, onNext;

  @override
  Widget build(BuildContext context) {
    final lang = context.lang;
    return Row(
      children: [
        Expanded(
          child: Text(
            count == 0
                ? ''
                : '${lang.number(offset + 1)}–${lang.number(offset + count)}'
                      '${total == null ? '' : context.t(' of ', ' sur ') + lang.number(total!)}',
            style: context.type.bodySmall!.copyWith(fontFeatures: tabular),
          ),
        ),
        IconButton(
          tooltip: context.t('Previous page', 'Page précédente'),
          onPressed: onPrevious,
          icon: const Icon(Icons.chevron_left),
        ),
        IconButton(
          tooltip: context.t('Next page', 'Page suivante'),
          onPressed: onNext,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }
}

/// A secondary button that runs something and waits for it. It cannot be
/// pressed twice meanwhile.
class AsyncButton extends StatefulWidget {
  const AsyncButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.primary = false,
  });

  final String label;
  final IconData? icon;
  final bool primary;
  final Future<void> Function()? onPressed;

  @override
  State<AsyncButton> createState() => _AsyncButtonState();
}

class _AsyncButtonState extends State<AsyncButton> with LevitStateMixin {
  late final _busy = own(false.lx);

  Future<void> _run() async {
    _busy.value = true;
    try {
      await widget.onPressed!();
    } finally {
      if (mounted) _busy.value = false;
    }
  }

  @override
  Widget build(BuildContext context) => LWatch(() {
    final busy = _busy();
    final press = busy || widget.onPressed == null ? null : _run;
    final icon = busy
        ? const Loader(size: 15)
        : widget.icon == null
        ? null
        : Icon(widget.icon, size: 17);
    final label = Text(widget.label);
    return widget.primary
        ? FilledButton.icon(onPressed: press, icon: icon, label: label)
        : OutlinedButton.icon(onPressed: press, icon: icon, label: label);
  });
}

import 'package:flutter/material.dart';
import 'foundations.dart';

/// The caller owns scroll position, route state, permission checks and copy.
class DeskPage extends StatelessWidget {
  const DeskPage({
    super.key,
    this.title,
    required this.body,
    this.refresh,
    this.primary,
    this.reading = false,
  });
  final String? title;
  final Widget body;
  final Widget? refresh, primary;
  final bool reading;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Padding(
      padding: EdgeInsets.all(Desk.gutter(width)),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: reading ? Desk.maxReading : Desk.maxPage,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.group,
            children: [
              if (title != null || primary != null || refresh != null)
                LayoutBuilder(
                  builder: (context, box) {
                    final stacked =
                        box.maxWidth < Desk.phone ||
                        MediaQuery.textScalerOf(context).scale(14) > 16;
                    final identity = Row(
                      children: [
                        if (title != null)
                          Flexible(
                            child: Semantics(
                              header: true,
                              child: Text(
                                title!,
                                style: Theme.of(
                                  context,
                                ).textTheme.headlineLarge,
                              ),
                            ),
                          ),
                        if (refresh != null) ...[
                          const SizedBox(width: Desk.micro),
                          refresh!,
                        ],
                      ],
                    );
                    if (stacked || primary == null) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: Desk.related,
                        children: [
                          if (title != null || refresh != null) identity,
                          ?primary,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: identity),
                        const SizedBox(width: Desk.inset),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: box.maxWidth * .45,
                          ),
                          child: primary,
                        ),
                      ],
                    );
                  },
                ),
              body,
            ],
          ),
        ),
      ),
    );
  }
}

/// A wrapping group preserves reading order when local space runs out.
class DeskGroup extends StatelessWidget {
  const DeskGroup(this.children, {super.key});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: Desk.related,
    runSpacing: Desk.related,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: children,
  );
}

class DeskStatus extends StatelessWidget {
  const DeskStatus(this.label, {super.key, required this.tone});
  final String label;
  final DeskTone tone;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.tone(tone);
    return Align(
      alignment: Alignment.centerLeft,
      widthFactor: 1,
      heightFactor: 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color.fill,
          borderRadius: BorderRadius.circular(Desk.tagRadius),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Desk.related,
            vertical: Desk.micro,
          ),
          child: Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: color.ink,
              height: 1.3,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class DeskEmpty extends StatelessWidget {
  const DeskEmpty(
    this.title, {
    super.key,
    this.action,
    this.icon = Icons.manage_search,
  });
  final String title;
  final Widget? action;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      vertical: Desk.generous,
      horizontal: Desk.group,
    ),
    child: Column(
      spacing: Desk.inset,
      children: [
        Icon(
          icon,
          size: Desk.generous,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        Text(
          title,
          style: Theme.of(context).textTheme.titleMedium,
          textAlign: TextAlign.center,
        ),
        ?action,
      ],
    ),
  );
}

class DeskTabs extends StatelessWidget {
  const DeskTabs({
    super.key,
    required this.values,
    required this.selected,
    required this.onSelected,
  });
  final Map<String, String> values;
  final String selected;
  final ValueChanged<String> onSelected;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.outlineVariant)),
      ),
      child: Wrap(
        spacing: Desk.group,
        children: [
          for (final e in values.entries)
            Semantics(
              selected: selected == e.key,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      width: 2,
                      color: selected == e.key ? c.primary : Colors.transparent,
                    ),
                  ),
                ),
                child: TextButton(
                  style: TextButton.styleFrom(
                    alignment: Alignment.centerLeft,
                    foregroundColor: selected == e.key
                        ? c.primary
                        : c.onSurfaceVariant,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 0,
                      vertical: Desk.related,
                    ),
                  ),
                  onPressed: () => onSelected(e.key),
                  child: Text(e.value),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class DeskSearch extends StatefulWidget {
  const DeskSearch({
    super.key,
    required this.initial,
    required this.label,
    required this.submit,
    this.caption,
    this.onChanged,
  });
  final String initial;
  final String label;
  final ValueChanged<String> submit;

  /// Immediate searches leave debounce and cancellation with the caller.
  final ValueChanged<String>? onChanged;
  final String? caption;
  @override
  State<DeskSearch> createState() => _DeskSearchState();
}

class _DeskSearchState extends State<DeskSearch> {
  late final field = TextEditingController(text: widget.initial);
  @override
  void didUpdateWidget(DeskSearch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onChanged != null &&
        oldWidget.initial != widget.initial &&
        field.text.trim() != widget.initial) {
      field.value = TextEditingValue(
        text: widget.initial,
        selection: TextSelection.collapsed(offset: widget.initial.length),
      );
    }
  }

  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DeskSearchField(
    field: field,
    label: widget.label,
    caption: widget.caption,
    submit: widget.submit,
    showSubmit: widget.onChanged == null,
    onChanged: widget.onChanged,
  );
}

/// Use when the feature owns the editing controller and synchronizes its
/// draft with a browser location. DeskSearch uses the same field internally.
class DeskSearchField extends StatelessWidget {
  const DeskSearchField({
    super.key,
    required this.field,
    required this.label,
    required this.submit,
    this.caption,
    this.onChanged,
    this.showSubmit = false,
  });

  final bool showSubmit;
  final TextEditingController field;
  final String label;
  final String? caption;
  final ValueChanged<String> submit;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final enlarged = MediaQuery.textScalerOf(context).scale(14) > 16;
    return TextField(
      controller: field,
      style: Theme.of(context).textTheme.bodyMedium,
      textInputAction: TextInputAction.search,
      onSubmitted: submit,
      onChanged: onChanged,
      decoration: InputDecoration(
        isDense: !showSubmit,
        labelText: caption ?? label,
        hintText: caption == null || enlarged ? null : label,
        floatingLabelBehavior: caption == null && !enlarged
            ? FloatingLabelBehavior.auto
            : FloatingLabelBehavior.always,
        suffixIconConstraints: const BoxConstraints(
          minWidth: Desk.field,
          minHeight: Desk.field,
        ),
        prefixIcon: enlarged ? null : const Icon(Icons.search, size: Desk.icon),
        suffixIcon: !showSubmit
            ? null
            : IconButton(
                tooltip: label,
                onPressed: () => submit(field.text),
                icon: const Icon(Icons.arrow_forward, size: Desk.icon),
              ),
      ),
    );
  }
}

/// Opt in at the scroll viewport so the canvas also fills short pages.
class DeskWorkspace extends StatelessWidget {
  const DeskWorkspace({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    return Material(
      color: Color.alphaBlend(
        (dark ? colors.shadow : colors.onSurface).withValues(
          alpha: dark ? .24 : .045,
        ),
        colors.surface,
      ),
      child: child,
    );
  }
}

enum DeskPanelVariant { standard, summary, emphasis, inset, flat }

class DeskPanel extends StatelessWidget {
  const DeskPanel({
    super.key,
    required this.children,
    this.variant = DeskPanelVariant.standard,
  });
  final List<Widget> children;
  final DeskPanelVariant variant;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: children,
    );
    if (variant == DeskPanelVariant.flat) return content;
    final emphasis = variant == DeskPanelVariant.emphasis;
    final fill = switch (variant) {
      DeskPanelVariant.summary => Color.alphaBlend(
        colors.primary.withValues(alpha: dark ? .12 : .055),
        colors.surface,
      ),
      DeskPanelVariant.inset => colors.surfaceContainerLow,
      _ => colors.surface,
    };
    return Material(
      color: fill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Desk.panelRadius),
        side: BorderSide(
          color: emphasis
              ? colors.primary.withValues(alpha: .48)
              : colors.outlineVariant,
        ),
      ),
      child: Padding(padding: const EdgeInsets.all(Desk.group), child: content),
    );
  }
}

/// A heading may lead to a destination independently of its section's rows.
class DeskSection extends StatelessWidget {
  const DeskSection({
    super.key,
    required this.title,
    required this.children,
    this.onOpen,
    this.variant = DeskPanelVariant.standard,
  });
  final String title;
  final List<Widget> children;
  final VoidCallback? onOpen;
  final DeskPanelVariant variant;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final heading = Semantics(
      header: true,
      child: Text(
        title,
        style: theme.textTheme.titleLarge?.copyWith(
          color: variant == DeskPanelVariant.emphasis
              ? theme.colorScheme.primary
              : null,
        ),
      ),
    );
    return DeskPanel(
      variant: variant,
      children: [
        if (onOpen == null)
          heading
        else
          InkWell(
            onTap: onOpen,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: Desk.controlHeight),
              child: Row(
                children: [
                  Expanded(child: heading),
                  const Icon(Icons.chevron_right, size: Desk.icon),
                ],
              ),
            ),
          ),
        ...children,
      ],
    );
  }
}

/// Optional tools are aligned to the first 48px line, even when filters wrap.
class DeskToolbar extends StatelessWidget {
  const DeskToolbar({
    super.key,
    required this.controls,
    required this.trailing,
  });
  final Widget controls, trailing;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: controls),
      const SizedBox(width: Desk.related),
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Desk.target),
        child: trailing,
      ),
    ],
  );
}

/// Keep the active scope legible when optional setup is folded away.
class DeskDisclosure extends StatelessWidget {
  const DeskDisclosure({
    super.key,
    required this.title,
    required this.summary,
    required this.children,
    this.expanded = false,
  });
  final String title, summary;
  final bool expanded;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final edge = Border(bottom: BorderSide(color: c.outlineVariant));
    return ExpansionTile(
      initiallyExpanded: expanded,
      tilePadding: EdgeInsets.zero,
      shape: edge,
      collapsedShape: edge,
      minTileHeight: Desk.target,
      expansionAnimationStyle: AnimationStyle(
        duration: Desk.motion(context, Desk.standard),
        curve: Curves.easeOutCubic,
      ),
      title: DeskGroup([
        Text(title, style: theme.textTheme.titleSmall),
        Text(
          summary,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: c.onSurfaceVariant,
          ),
        ),
      ]),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      childrenPadding: const EdgeInsets.only(bottom: Desk.inset),
      children: children,
    );
  }
}

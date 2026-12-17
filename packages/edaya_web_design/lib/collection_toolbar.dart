import 'package:flutter/material.dart';

import 'components.dart';
import 'foundations.dart';

/// One collection, one toolbar. The shell owns the page title.
class DeskCollectionToolbar extends StatelessWidget {
  const DeskCollectionToolbar({
    super.key,
    this.heading,
    this.onToggle,
    this.expanded,
    this.search,
    this.filter,
    this.reset,
    this.resetLabel,
    this.summary,
    this.primary,
    this.menu,
  }) : assert(reset == null || resetLabel != null),
       assert((onToggle == null) == (expanded == null)),
       assert(onToggle == null || heading != null);

  final Widget? search, filter, primary, menu;
  final VoidCallback? reset;

  /// Identifies a related list when the enclosing tab or page does not.
  final String? heading;

  /// Optional disclosure for a history or another collapsible section.
  final VoidCallback? onToggle;
  final bool? expanded;
  final String? resetLabel, summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final right = [
      if (summary case final text?)
        Semantics(
          liveRegion: true,
          child: Text(
            text,
            style: theme.textTheme.bodyMedium!.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      if (primary != null || menu != null)
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: Desk.related,
          children: [
            if (primary != null) Flexible(child: primary!),
            ?menu,
          ],
        ),
    ];
    final actions = Wrap(
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: Desk.related,
      runSpacing: Desk.micro,
      children: right,
    );
    if (heading case final label?) {
      final text = Text(label, style: theme.textTheme.titleMedium);
      final title = Semantics(
        header: true,
        expanded: expanded,
        child: onToggle == null
            ? text
            : Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: onToggle,
                  icon: Icon(
                    expanded! ? Icons.expand_less : Icons.expand_more,
                    size: Desk.icon,
                  ),
                  label: text,
                ),
              ),
      );
      if (search != null || filter != null) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Desk.related,
          children: [title, _controls(actions, right.isNotEmpty)],
        );
      }
      return LayoutBuilder(
        builder: (context, box) {
          if (right.isEmpty) return title;
          if ((primary != null && box.maxWidth < Desk.phone) ||
              box.maxWidth < Desk.search ||
              MediaQuery.textScalerOf(context).scale(14) > 18) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Desk.micro,
              children: [title, actions],
            );
          }
          return Row(
            spacing: Desk.related,
            children: [
              Expanded(child: title),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: box.maxWidth * (primary == null ? 0.45 : 0.60),
                ),
                child: actions,
              ),
            ],
          );
        },
      );
    }
    if (search == null && filter == null) {
      return Align(alignment: AlignmentDirectional.centerEnd, child: actions);
    }
    return _controls(actions, right.isNotEmpty);
  }

  Widget _controls(Widget actions, bool hasActions) => LayoutBuilder(
    builder: (context, box) {
      final enlarged = MediaQuery.textScalerOf(context).scale(14) > 16;
      final stacked =
          box.maxWidth < (primary == null ? Desk.phone : 760) || enlarged;
      final facet = filter == null && reset == null
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (filter != null) Flexible(child: filter!),
                if (reset != null)
                  IconButton(
                    tooltip: resetLabel,
                    icon: const Icon(Icons.filter_alt_off_outlined),
                    onPressed: reset,
                  ),
              ],
            );
      // A short Filter trigger leaves enough room for the query on phones.
      // Longer selectors and large text can wrap independently.
      final inline =
          stacked &&
          !enlarged &&
          box.maxWidth >= Desk.facet + Desk.actions + Desk.related &&
          search != null &&
          (filter is DeskFilterMenu || filter == null && reset != null);
      final controls = inline
          ? Row(
              spacing: Desk.related,
              children: [
                Expanded(child: search!),
                ?facet,
              ],
            )
          : DeskGroup([
              if (search != null)
                SizedBox(
                  width: stacked ? box.maxWidth : Desk.search,
                  child: search,
                ),
              ?facet,
            ]);
      if (!hasActions) return controls;
      if (stacked) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Desk.related,
          children: [controls, actions],
        );
      }
      return Row(
        spacing: Desk.inset,
        children: [
          Expanded(child: controls),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: box.maxWidth * .47),
            child: actions,
          ),
        ],
      );
    },
  );
}

/// One press applies or removes a criterion. The caller owns the selection.
class DeskQuickFilter extends StatelessWidget {
  const DeskQuickFilter({
    super.key,
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, Desk.controlHeight),
          padding: const EdgeInsets.symmetric(horizontal: Desk.inset),
          backgroundColor: selected ? colors.selectionFill : null,
          foregroundColor: selected ? colors.selectionInk : colors.onSurface,
          side: BorderSide(
            color: selected ? colors.primary : colors.outline,
            width: selected ? 2 : 1,
          ),
        ),
        child: Text(label, textAlign: TextAlign.center),
      ),
    );
  }
}

/// Anchored choice menu or bounded panel for a collection with several criteria.
class DeskFilterMenu extends StatelessWidget {
  const DeskFilterMenu({
    super.key,
    required this.label,
    required this.children,
    required this.active,
    this.controller,
    this.focusNode,
    this.onOpen,
  });
  final String label;
  final List<Widget> children;
  final int active;
  final MenuController? controller;
  final FocusNode? focusNode;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) => MenuAnchor(
    controller: controller,
    childFocusNode: focusNode,
    onOpen: onOpen,
    menuChildren: children,
    builder: (_, menu, _) => OutlinedButton.icon(
      focusNode: focusNode,
      icon: const Icon(Icons.filter_list, size: Desk.icon),
      label: Text(active == 0 ? label : '$label ($active)'),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, Desk.controlHeight),
        foregroundColor: Theme.of(context).colorScheme.onSurface,
      ),
      onPressed: menu.isOpen ? menu.close : menu.open,
    ),
  );
}

/// Keep date editors and compound criteria bounded inside the anchored menu.
class DeskFilterPanel extends StatelessWidget {
  const DeskFilterPanel({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: (MediaQuery.sizeOf(context).width - 2 * Desk.group).clamp(
      0.0,
      448.0,
    ),
    child: Padding(padding: const EdgeInsets.all(Desk.group), child: child),
  );
}

/// A named set of alternatives inside the Filter popup.
class DeskFilterChoice extends StatelessWidget {
  const DeskFilterChoice({
    super.key,
    required this.label,
    required this.values,
    required this.value,
    required this.onChanged,
    this.focusNode,
  });
  final String label;
  final Map<String, String> values;
  final String value;
  final ValueChanged<String> onChanged;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) => SubmenuButton(
    focusNode: focusNode,
    menuChildren: [
      for (final option in values.entries)
        MenuItemButton(
          leadingIcon: Icon(
            value == option.key ? Icons.check : null,
            size: Desk.icon,
          ),
          onPressed: () => onChanged(option.key),
          child: Semantics(
            selected: option.key == value,
            child: Text(option.value),
          ),
        ),
    ],
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label),
        if (values[value] case final current?)
          Text(current, style: Theme.of(context).textTheme.bodySmall),
      ],
    ),
  );
}

/// Commands that apply to the current result set. Individual records keep
/// their own actions. Filters stay on the opposite side of the toolbar.
class DeskCollectionMenu extends StatelessWidget {
  const DeskCollectionMenu({
    super.key,
    required this.label,
    required this.commands,
    this.focusNode,
  });
  final String label;
  final FocusNode? focusNode;
  final Map<String, VoidCallback?> commands;

  @override
  Widget build(BuildContext context) {
    if (commands.isEmpty) return const SizedBox.shrink();
    return MenuAnchor(
      childFocusNode: focusNode,
      menuChildren: [
        for (final item in commands.entries)
          MenuItemButton(onPressed: item.value, child: Text(item.key)),
      ],
      builder: (_, menu, _) => IconButton(
        focusNode: focusNode,
        tooltip: label,
        icon: const Icon(Icons.more_horiz),
        onPressed: menu.isOpen ? menu.close : menu.open,
      ),
    );
  }
}

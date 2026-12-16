import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'foundations.dart';

/// Inline, local filtering. The workspace owns the query and the shortcut.
class DeskMenuSearch extends StatelessWidget {
  const DeskMenuSearch({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hint,
    required this.clearLabel,
    required this.onChanged,
    required this.onSubmitted,
    required this.onClear,
    this.shortcut,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint, clearLabel;
  final String? shortcut;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmitted;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodyMedium!;
    final large = MediaQuery.textScalerOf(context).scale(style.fontSize!) > 16;
    void submit() {
      if (controller.value.composing.isCollapsed) onSubmitted();
    }

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): ?onClear,
        const SingleActivator(LogicalKeyboardKey.enter): submit,
        const SingleActivator(LogicalKeyboardKey.numpadEnter): submit,
      },
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        style: style,
        textInputAction: TextInputAction.search,
        autocorrect: false,
        enableSuggestions: false,
        onChanged: onChanged,
        onSubmitted: (_) => submit(),
        decoration: InputDecoration(
          constraints: const BoxConstraints(minHeight: Desk.target),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 38,
            minHeight: Desk.target,
          ),
          suffixIconConstraints: const BoxConstraints(minHeight: Desk.target),
          hintText: hint,
          hintStyle: style.copyWith(color: theme.colorScheme.onSurfaceVariant),
          prefixIcon: large ? null : const Icon(Icons.search, size: Desk.icon),
          suffixIcon: onClear != null
              ? IconButton(
                  onPressed: onClear,
                  icon: Icon(
                    Icons.close,
                    size: Desk.icon,
                    semanticLabel: clearLabel,
                  ),
                )
              : shortcut == null || large
              ? const SizedBox(width: 0, height: Desk.target)
              : ExcludeSemantics(
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(end: Desk.inset),
                    child: Center(
                      widthFactor: 1,
                      heightFactor: 1,
                      child: Text(
                        shortcut!,
                        style: theme.textTheme.labelMedium!.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// A controlled section heading. During filtering the section becomes a
/// static heading, leaving keyboard traversal to the matching destinations.
class DeskMenuHeading extends StatelessWidget {
  const DeskMenuHeading({
    super.key,
    required this.title,
    required this.expanded,
    required this.onToggle,
    this.activeLabel,
    this.compact = false,
  });
  final String title;
  final bool expanded, compact;
  final String? activeLabel;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final active = expanded ? null : activeLabel;
    final color = active == null
        ? colors.onSurfaceVariant
        : colors.selectionInk;
    final radius = BorderRadius.circular(Desk.controlRadius);
    final heading = Container(
      constraints: BoxConstraints(minHeight: compact ? 40 : Desk.target),
      padding: const EdgeInsets.symmetric(
        horizontal: Desk.inset,
        vertical: Desk.related,
      ),
      child: Row(
        spacing: Desk.related,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.labelMedium!.copyWith(
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (active != null)
                  Text(
                    active,
                    style: theme.textTheme.bodyMedium!.copyWith(
                      color: color,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
          if (onToggle != null)
            AnimatedRotation(
              turns: expanded ? .25 : 0,
              duration: Desk.motion(context, Desk.quick),
              curve: Curves.easeOutCubic,
              child: Icon(Icons.chevron_right, size: Desk.icon, color: color),
            ),
        ],
      ),
    );
    if (onToggle == null) return Semantics(header: true, child: heading);
    return Semantics(
      button: true,
      expanded: expanded,
      child: Material(
        borderRadius: radius,
        color: active == null ? Colors.transparent : colors.selectionFill,
        child: InkWell(borderRadius: radius, onTap: onToggle, child: heading),
      ),
    );
  }
}

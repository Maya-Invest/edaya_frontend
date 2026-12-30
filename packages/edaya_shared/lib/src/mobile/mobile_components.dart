import 'package:flutter/material.dart';

import '../app/edaya_tokens.g.dart';
import 'mobile_frame.dart';
import 'mobile_theme.dart';

/// Text is large enough that side-by-side content must stack.
bool mobileLargeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(14) > 20;

/// Display text is already large: it follows the reader's setting up to a
/// size at which whole words still fit a phone.
class MobileDisplay extends StatelessWidget {
  const MobileDisplay({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      MediaQuery.withClampedTextScaling(maxScaleFactor: 1.4, child: child);
}

/// A bordered surface. Tappable cards expose one button to assistive tech.
class MobileCard extends StatelessWidget {
  const MobileCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(EdayaTokens.spaceLg),
    this.onTap,
    this.color,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color, borderColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final content = Padding(padding: padding, child: child);
    return Semantics(
      container: true,
      explicitChildNodes: onTap == null,
      onTap: onTap,
      button: onTap == null ? null : true,
      child: Material(
        color: color ?? scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MobileCorner.surface),
          side: BorderSide(color: borderColor ?? scheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: onTap == null
            ? content
            : InkWell(onTap: onTap, excludeFromSemantics: true, child: content),
      ),
    );
  }
}

/// Related rows in one card, separated by fine lines.
class MobileRows extends StatelessWidget {
  const MobileRows({super.key, required this.children});

  final List<Widget> children;

  /// Rows inside a group leave the card to the group.
  static bool within(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_RowsScope>() != null;

  @override
  Widget build(BuildContext context) => _RowsScope(
    child: MobileCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, child) in children.indexed) ...[
            if (index > 0)
              const Divider(height: 1, indent: EdayaTokens.spaceLg),
            child,
          ],
        ],
      ),
    ),
  );
}

class _RowsScope extends InheritedWidget {
  const _RowsScope({required super.child});
  @override
  bool updateShouldNotify(_RowsScope oldWidget) => false;
}

/// One line of a list: icon, name, detail, then a value or a status.
class MobileRow extends StatelessWidget {
  const MobileRow({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.iconColor,
    this.leading,
    this.trailing,
    this.below,
    this.onTap,
    this.unread = false,
    this.selected = false,
    this.chevron = true,
    this.maxSubtitleLines,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Color? iconColor;
  final Widget? leading, trailing;

  /// Full-width content under the text, such as a progress bar.
  final Widget? below;
  final VoidCallback? onTap;
  final bool unread, selected, chevron;
  final int? maxSubtitleLines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final stacked = trailing != null && mobileLargeText(context);
    final content = Container(
      color: selected ? scheme.primaryContainer.withValues(alpha: .45) : null,
      constraints: const BoxConstraints(minHeight: 60),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 12, 12),
      child: Row(
        children: [
          if (leading != null || icon != null) ...[
            leading ??
                Icon(
                  icon,
                  size: 22,
                  color: iconColor ?? scheme.onSurfaceVariant,
                ),
            const SizedBox(width: EdayaTokens.spaceMd),
          ],
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (unread)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: Icon(
                          Icons.circle,
                          size: 8,
                          color: scheme.primary,
                        ),
                      ),
                    Expanded(
                      child: Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontSize: MobileText.row,
                          fontWeight: unread ? FontWeight.w700 : null,
                        ),
                      ),
                    ),
                  ],
                ),
                if (subtitle?.isNotEmpty ?? false) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: maxSubtitleLines,
                    overflow: maxSubtitleLines == null
                        ? null
                        : TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontSize: MobileText.detail,
                      height: 1.4,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (stacked) ...[
                  const SizedBox(height: EdayaTokens.spaceSm),
                  trailing!,
                ],
                if (below != null) ...[
                  const SizedBox(height: EdayaTokens.spaceSm),
                  below!,
                ],
              ],
            ),
          ),
          if (trailing != null && !stacked) ...[
            const SizedBox(width: EdayaTokens.spaceMd),
            trailing!,
          ],
          if (onTap != null && chevron) ...[
            const SizedBox(width: 4),
            Icon(Icons.chevron_right, size: 20, color: scheme.onSurfaceVariant),
          ],
        ],
      ),
    );
    if (onTap == null) return content;
    return Semantics(
      container: true,
      button: true,
      selected: selected ? true : null,
      onTap: onTap,
      child: InkWell(onTap: onTap, excludeFromSemantics: true, child: content),
    );
  }
}

/// A heading and what belongs to it.
class MobileSection extends StatelessWidget {
  const MobileSection({
    super.key,
    required this.title,
    required this.child,
    this.action,
    this.onAction,
  });

  final String title;
  final Widget child;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      MobileSectionTitle(title: title, action: action, onAction: onAction),
      child,
    ],
  );
}

class MobileSectionTitle extends StatelessWidget {
  const MobileSectionTitle({
    super.key,
    required this.title,
    this.action,
    this.onAction,
  });

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final heading = Semantics(
      header: true,
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleLarge?.copyWith(
          fontSize: EdayaTokens.typeFeatureTitle,
        ),
      ),
    );
    final button = action == null
        ? null
        : TextButton(onPressed: onAction, child: Text(action!));
    if (button != null && mobileLargeText(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [heading, button],
      );
    }
    return Padding(
      padding: EdgeInsets.only(bottom: button == null ? 10 : 2),
      child: Row(
        children: [
          Expanded(child: heading),
          ?button,
        ],
      ),
    );
  }
}

/// A state in words, with a matching icon and color.
class MobileStatus extends StatelessWidget {
  const MobileStatus({
    super.key,
    required this.label,
    this.tone = MobileTone.neutral,
    this.icon,
  });

  final String label;
  final MobileTone tone;
  final IconData? icon;

  static IconData iconFor(MobileTone tone) => switch (tone) {
    MobileTone.neutral => Icons.remove_circle_outline,
    MobileTone.info => Icons.info_outline,
    MobileTone.success => Icons.check_circle_outline,
    MobileTone.warning => Icons.schedule,
    MobileTone.error => Icons.error_outline,
  };

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = tone.of(MobileColors.of(context));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(MobileCorner.tag),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon ?? iconFor(tone), size: 14, color: foreground),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A quiet sentence inside the page: nothing to show, or a failed read.
class MobileNote extends StatelessWidget {
  const MobileNote({
    super.key,
    required this.text,
    this.icon,
    this.tone = MobileTone.neutral,
    this.action,
    this.onAction,
  });

  final String text;
  final IconData? icon;
  final MobileTone tone;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final color = tone.of(MobileColors.of(context)).$2;
    return MobileCard(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 8, 6),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            Icon(icon ?? MobileStatus.iconFor(tone), size: 20, color: color),
            const SizedBox(width: EdayaTokens.spaceMd),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      text,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                  if (action != null && mobileLargeText(context))
                    TextButton(onPressed: onAction, child: Text(action!)),
                ],
              ),
            ),
            if (action != null && !mobileLargeText(context))
              TextButton(onPressed: onAction, child: Text(action!)),
          ],
        ),
      ),
    );
  }
}

/// Continues the navy frame behind a [TabBar]. Outside [MobileTheme] the bar
/// is returned as is.
class MobileTabs extends StatelessWidget {
  const MobileTabs({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = MobileColors.maybeOf(context);
    if (colors == null) return child;
    return Material(
      color: colors.frame,
      child: MobileWidth(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.frameFill,
              borderRadius: BorderRadius.circular(MobileCorner.control),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// A short set of choices on the navy frame, one tap each.
class MobileChoices<T> extends StatelessWidget {
  const MobileChoices({
    super.key,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
  });

  final List<T> values;
  final T? selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = MobileColors.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        spacing: 8,
        children: [
          for (final value in values)
            Semantics(
              container: true,
              button: true,
              inMutuallyExclusiveGroup: true,
              selected: value == selected,
              child: InkWell(
                borderRadius: BorderRadius.circular(MobileCorner.control),
                onTap: value == selected ? null : () => onSelected(value),
                // The visible pill is shorter than the 48-pixel target.
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: 48,
                    minWidth: 48,
                  ),
                  child: Center(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: Ink(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: value == selected
                            ? colors.onFrame
                            : colors.frameFill,
                        borderRadius: BorderRadius.circular(
                          MobileCorner.control,
                        ),
                      ),
                      child: Text(
                        labelOf(value),
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: value == selected
                              ? EdayaTokens.darkBackground
                              : colors.onFrame,
                        ),
                      ),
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

/// A share of a whole, on the page or on the frame.
class MobileBar extends StatelessWidget {
  const MobileBar({
    super.key,
    required this.value,
    this.onFrame = false,
    this.color,
    this.height = 6,
  });

  final double value, height;
  final bool onFrame;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = MobileColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: LinearProgressIndicator(
        value: value.clamp(0.0, 1.0).toDouble(),
        minHeight: height,
        borderRadius: BorderRadius.circular(MobileCorner.bar),
        backgroundColor: onFrame ? colors.frameFill : scheme.primaryContainer,
        color: color ?? (onFrame ? colors.frameAccent : scheme.primary),
      ),
    );
  }
}

/// A share drawn around its figure.
class MobileRing extends StatelessWidget {
  const MobileRing({
    super.key,
    required this.value,
    required this.child,
    this.size = 72,
    this.onFrame = false,
  });

  final double value, size;
  final Widget child;
  final bool onFrame;

  @override
  Widget build(BuildContext context) {
    final colors = MobileColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ExcludeSemantics(
            child: CircularProgressIndicator(
              value: value.clamp(0.0, 1.0).toDouble(),
              strokeAlign: CircularProgressIndicator.strokeAlignInside,
              strokeWidth: size / 11,
              strokeCap: StrokeCap.round,
              backgroundColor: onFrame
                  ? colors.frameFill
                  : scheme.primaryContainer,
              color: onFrame ? colors.frameAccent : scheme.primary,
            ),
          ),
          Padding(
            padding: EdgeInsets.all(size / 6),
            child: FittedBox(fit: BoxFit.scaleDown, child: child),
          ),
        ],
      ),
    );
  }
}

/// A destination that already shows its answer.
class MobileTile extends StatelessWidget {
  const MobileTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.figure,
    this.caption,
    this.status,
    this.below,
    this.attention = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// The answer itself: an amount, an average, a count.
  final String? figure;
  final String? caption;
  final Widget? status, below;

  /// Something here waits for the reader.
  final bool attention;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return MobileCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: scheme.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (attention) Icon(Icons.circle, size: 9, color: scheme.primary),
            ],
          ),
          if (figure != null) ...[
            const SizedBox(height: 10),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                figure!,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontSize: MobileText.tile,
                  height: 1.2,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
          if (caption != null) ...[
            SizedBox(height: figure == null ? 10 : 2),
            Text(
              caption!,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontSize: MobileText.detail,
                height: 1.35,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          if (status != null) ...[const SizedBox(height: 8), status!],
          if (below != null) ...[const SizedBox(height: 10), below!],
        ],
      ),
    );
  }
}

/// Tiles in even columns; one column at large text.
class MobileTiles extends StatelessWidget {
  const MobileTiles({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = mobileLargeText(context)
          ? 1
          : box.maxWidth >= 640
          ? 4
          : 2;
      return Column(
        spacing: 10,
        children: [
          for (var start = 0; start < children.length; start += columns)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 10,
                children: [
                  for (var i = start; i < start + columns; i++)
                    Expanded(
                      child: i < children.length
                          ? children[i]
                          : const SizedBox.shrink(),
                    ),
                ],
              ),
            ),
        ],
      );
    },
  );
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'controls.dart' show largeText;
import 'lang.dart';
import 'theme.dart';

/// A page: heading, filters, content, and at most one panel beside it.
///
/// The panel is the only overlay in the product. It sits next to the list when
/// there is room and slides over it when there is not, so people never lose
/// their place to read or change a record.
class Workbench extends StatelessWidget {
  const Workbench({
    super.key,
    required this.title,
    required this.body,
    this.count,
    this.description,
    this.actions = const [],
    this.filters = const [],
    this.footer,
    this.panel,
    this.onClosePanel,
    this.panelWidth = 456,
    this.wide = false,
    this.scroll = false,
    this.above,
  });

  /// Leave it empty when the page around already names what this is.
  final String title;
  final String? count, description;
  final List<Widget> actions, filters;
  final Widget body;
  final Widget? footer, panel;
  final VoidCallback? onClosePanel;
  final double panelWidth;

  /// The panel holds a whole file, so it takes the room and the list becomes
  /// its index. People walk through records without losing their place.
  final bool wide;

  /// Sits above the heading, such as the way back to a class. It reads
  /// [IndexMode] to say less when the list is only an index.
  final Widget? above;

  /// The body is a document rather than a list.
  final bool scroll;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final c = context.ed;
      final open = panel != null;
      final back = Wayfinder.of(context);
      final beside = wide ? box.maxWidth >= masterWidth + 620 : box.maxWidth - panelWidth >= 480;
      final index = open && wide && beside;
      final narrow = index || box.maxWidth < 640;
      final pad = narrow ? Gap.lg : 28.0;
      final heading = Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Flexible(
            child: Semantics(header: true, child: Text(title, style: context.type.headlineMedium)),
          ),
          if (count != null) ...[
            const SizedBox(width: Gap.sm),
            Text(
              count!,
              style: context.type.titleMedium!.copyWith(color: c.muted, fontFeatures: tabular),
            ),
          ],
        ],
      );
      final head = Padding(
        padding: EdgeInsets.fromLTRB(pad, narrow ? Gap.lg : Gap.xl, pad, Gap.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (back != null)
              Padding(
                padding: const EdgeInsets.only(bottom: Gap.xs),
                child: back,
              ),
            if (above != null)
              Padding(
                padding: EdgeInsets.only(bottom: index ? 0 : Gap.xs),
                child: IndexMode(active: index, child: above!),
              ),
            // A lone action keeps its corner when a long title wraps.
            if (title.isEmpty)
              // The page around it already carries the name.
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: Gap.lg,
                runSpacing: Gap.sm,
                children: [
                  Wrap(
                    spacing: Gap.sm,
                    runSpacing: Gap.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: index ? filters.take(1).toList() : filters,
                  ),
                  if (!index && actions.isNotEmpty)
                    Wrap(
                      spacing: Gap.sm,
                      runSpacing: Gap.sm,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: actions,
                    ),
                ],
              )
            else if (index)
              heading
            else if (actions.length == 1 && !largeText(context))
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: heading),
                  const SizedBox(width: Gap.sm),
                  actions.single,
                ],
              )
            else
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: Gap.lg,
                runSpacing: Gap.sm,
                children: [
                  heading,
                  if (actions.isNotEmpty)
                    Wrap(
                      spacing: Gap.sm,
                      runSpacing: Gap.sm,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: actions,
                    ),
                ],
              ),
            if (description != null && !index)
              Padding(
                padding: const EdgeInsets.only(top: Gap.xs),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Text(description!, style: context.type.bodySmall),
                ),
              ),
            if (title.isEmpty)
              const SizedBox.shrink()
            else if (filters.isNotEmpty && index)
              Padding(
                padding: const EdgeInsets.only(top: Gap.md),
                child: filters.first,
              )
            else if (filters.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: Gap.lg),
                child: Wrap(
                  spacing: Gap.sm,
                  runSpacing: Gap.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: filters,
                ),
              ),
          ],
        ),
      );
      final page = scroll
          ? SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  head,
                  Padding(padding: EdgeInsets.fromLTRB(pad, 0, pad, pad), child: body),
                ],
              ),
            )
          : largeText(context) && box.maxHeight < 900
          // Enlarged headings and filters may fill a small screen. The whole
          // page then scrolls, and the list keeps most of a screen.
          ? SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  head,
                  SizedBox(
                    height: box.maxHeight * .8,
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: pad),
                      child: Align(alignment: Alignment.topCenter, child: body),
                    ),
                  ),
                  Padding(padding: EdgeInsets.all(pad), child: footer),
                ],
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                head,
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(pad, 0, pad, footer == null ? pad : 0),
                    child: Align(alignment: Alignment.topCenter, child: body),
                  ),
                ),
                if (footer != null)
                  Padding(
                    padding: EdgeInsets.fromLTRB(pad, Gap.xs, pad - 8, Gap.sm),
                    child: footer,
                  ),
              ],
            );
      final width = wide
          ? (beside ? box.maxWidth - masterWidth : box.maxWidth)
          : beside
          ? panelWidth
          : (box.maxWidth < 640 ? box.maxWidth : panelWidth);
      return CallbackShortcuts(
        bindings: {
          if (open && onClosePanel != null)
            const SingleActivator(LogicalKeyboardKey.escape): onClosePanel!,
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              right: open && beside ? width : 0,
              // Under a covering panel the page is out of reach for everyone.
              child: ExcludeFocus(
                excluding: open && !beside,
                child: ExcludeSemantics(excluding: open && !beside, child: page),
              ),
            ),
            if (open && !beside)
              Positioned.fill(
                child: GestureDetector(
                  onTap: onClosePanel,
                  child: const ColoredBox(color: Color(0x660F172A)),
                ),
              ),
            if (open)
              Positioned(
                top: 0,
                bottom: 0,
                right: 0,
                width: width,
                child: _SlideIn(
                  child: Material(
                    color: c.surface,
                    shape: Border(left: BorderSide(color: c.line)),
                    child: panel,
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}

/// The way back that every page below shows above its heading.
class Wayfinder extends InheritedWidget {
  const Wayfinder({super.key, required this.back, required super.child});
  final Widget? back;

  static Widget? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Wayfinder>()?.back;

  @override
  bool updateShouldNotify(Wayfinder old) => old.back?.key != back?.key;
}

/// Whether the page is reduced to an index beside a whole file.
class IndexMode extends InheritedWidget {
  const IndexMode({super.key, required this.active, required super.child});
  final bool active;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<IndexMode>()?.active ?? false;

  @override
  bool updateShouldNotify(IndexMode old) => old.active != active;
}

/// The room left for the list beside a whole file.
const masterWidth = 336.0;

class _SlideIn extends StatelessWidget {
  const _SlideIn({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 1, end: 0),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180),
    curve: Curves.easeOutCubic,
    builder: (_, t, child) => Transform.translate(
      offset: Offset(t * 32, 0),
      child: Opacity(opacity: 1 - t, child: child),
    ),
    child: child,
  );
}

/// The panel's anatomy: who or what this is, its content, and what you can do.
class Inspector extends StatelessWidget {
  const Inspector({
    super.key,
    required this.title,
    required this.onClose,
    required this.child,
    this.subtitle,
    this.leading,
    this.status = const [],
    this.actions = const [],
    this.tabs,
    this.scroll = true,
    this.trailing = const [],
  });

  final String title;
  final Widget? subtitle, leading, tabs;
  final List<Widget> status, actions, trailing;
  final Widget child;
  final VoidCallback onClose;
  final bool scroll;

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 12, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // The words need the width when they are enlarged.
                if (leading != null && !largeText(context)) ...[
                  leading!,
                  const SizedBox(width: Gap.md),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(title, style: context.type.headlineSmall),
                      ),
                      if (subtitle != null)
                        Padding(padding: const EdgeInsets.only(top: 2), child: subtitle),
                      if (status.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: Gap.sm),
                          child: Wrap(spacing: 6, runSpacing: 6, children: status),
                        ),
                    ],
                  ),
                ),
                ...trailing,
                IconButton(
                  tooltip: context.t('Close', 'Fermer'),
                  onPressed: onClose,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          if (tabs != null)
            Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, Gap.md), child: tabs),
          Divider(height: 1, color: c.line),
          Expanded(
            child: scroll
                ? SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                    child: child,
                  )
                : child,
          ),
          if (actions.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: c.line)),
              ),
              child: Wrap(spacing: Gap.sm, runSpacing: Gap.sm, children: actions),
            ),
        ],
      ),
    );
  }
}

/// A white surface for documents: settings, account, overview.
class Surface extends StatelessWidget {
  const Surface({super.key, required this.child, this.padding = const EdgeInsets.all(20)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: context.ed.surface,
      borderRadius: BorderRadius.circular(Corner.surface),
      border: Border.all(color: context.ed.line),
    ),
    child: child,
  );
}

/// A surface with a title. Every title sits at the same height, with or
/// without an action, and the action's words end where the content does.
class TitledCard extends StatelessWidget {
  const TitledCard({
    super.key,
    required this.title,
    required this.child,
    this.note,
    this.action,
    this.actionLabel,
    this.onAction,
    this.rows = false,
  });

  final String title;
  final String? note;
  final Widget child;

  /// What the title's button says, and what a screen reader says instead.
  final String? action, actionLabel;
  final VoidCallback? onAction;

  /// The child is made of rows that bring their own [inset], so that their
  /// hover reaches past the words while the words stay in line.
  final bool rows;

  static const inset = Gap.sm;

  @override
  Widget build(BuildContext context) => Surface(
    padding: const EdgeInsets.fromLTRB(20 - inset, 14, 20 - inset, 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Row(
            children: [
              const SizedBox(width: inset),
              Expanded(
                child: Semantics(header: true, child: Text(title, style: context.type.titleMedium)),
              ),
              if (onAction != null)
                TextButton(
                  onPressed: onAction,
                  style: const ButtonStyle(
                    padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: inset)),
                    minimumSize: WidgetStatePropertyAll(Size(32, 32)),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(action!, semanticsLabel: actionLabel),
                )
              else
                const SizedBox(width: inset),
            ],
          ),
        ),
        if (note != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: inset),
            child: Text(note!, style: context.type.bodySmall),
          ),
        const SizedBox(height: Gap.xs),
        if (rows)
          child
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: inset),
            child: child,
          ),
      ],
    ),
  );
}

/// The way back above a heading. Its arrow stands on the heading's own edge.
class BackLink extends StatelessWidget {
  const BackLink(this.label, {super.key, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: TextButton.icon(
      onPressed: onTap,
      style: const ButtonStyle(
        padding: WidgetStatePropertyAll(EdgeInsetsDirectional.only(end: Gap.sm)),
        minimumSize: WidgetStatePropertyAll(Size(32, 32)),
      ),
      icon: const Icon(Icons.arrow_back, size: 18),
      label: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        semanticsLabel: context.t('Back to $label', 'Retour à $label'),
      ),
    ),
  );
}

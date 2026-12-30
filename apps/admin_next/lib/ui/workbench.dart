import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
    this.scroll = false,
  });

  final String title;
  final String? count, description;
  final List<Widget> actions, filters;
  final Widget body;
  final Widget? footer, panel;
  final VoidCallback? onClosePanel;
  final double panelWidth;

  /// The body is a document rather than a list.
  final bool scroll;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final c = context.ed;
      final narrow = box.maxWidth < 640;
      final pad = narrow ? Gap.lg : 28.0;
      final beside = box.maxWidth - panelWidth >= 480;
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
            // A lone action keeps its corner when a long title wraps.
            if (actions.length == 1)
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
                    Wrap(spacing: Gap.sm, runSpacing: Gap.sm, children: actions),
                ],
              ),
            if (description != null)
              Padding(
                padding: const EdgeInsets.only(top: Gap.xs),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Text(description!, style: context.type.bodySmall),
                ),
              ),
            if (filters.isNotEmpty)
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
      final open = panel != null;
      final width = beside ? panelWidth : (narrow ? box.maxWidth : panelWidth);
      return CallbackShortcuts(
        bindings: {
          if (open && onClosePanel != null)
            const SingleActivator(LogicalKeyboardKey.escape): onClosePanel!,
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              right: open && beside ? panelWidth : 0,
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
  });

  final String title;
  final Widget? subtitle, leading, tabs;
  final List<Widget> status, actions;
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
                if (leading != null) ...[leading!, const SizedBox(width: Gap.md)],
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

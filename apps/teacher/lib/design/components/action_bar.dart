import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';

/// What finishes the page, always in reach of the thumb.
class ActionBar extends StatelessWidget {
  const ActionBar({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: MobileWidth(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: SizedBox(width: double.infinity, child: child),
          ),
        ),
      ),
    );
  }
}

/// Two ways on from here. The one that comes next is wider and filled, and
/// under the thumb; with large text they stack.
class ActionPair extends StatelessWidget {
  const ActionPair({super.key, required this.secondary, required this.primary});

  final Widget secondary, primary;

  @override
  Widget build(BuildContext context) => mobileLargeText(context)
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [primary, secondary],
        )
      : Row(
          spacing: 10,
          children: [
            Expanded(flex: 4, child: secondary),
            Expanded(flex: 5, child: primary),
          ],
        );
}

/// A form in a sheet: its fields scroll, its action stays.
class SheetForm extends StatelessWidget {
  const SheetForm({super.key, required this.children, required this.action});

  final List<Widget> children;
  final Widget action;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        child: SingleChildScrollView(
          child: MobileWidth(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: children,
              ),
            ),
          ),
        ),
      ),
      ActionBar(child: action),
    ],
  );
}

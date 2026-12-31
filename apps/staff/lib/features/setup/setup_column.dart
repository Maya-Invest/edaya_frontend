import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

/// Set-up cards in one column, so their titles, labels and edges line up.
class SetupColumn extends StatelessWidget {
  const SetupColumn(this.children, {super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.topStart,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 820),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Gap.lg,
        children: children,
      ),
    ),
  );
}

/// The width every label takes on a Set-up card.
double setupLabels(BuildContext context) => isCompact(context) ? 140 : 260;

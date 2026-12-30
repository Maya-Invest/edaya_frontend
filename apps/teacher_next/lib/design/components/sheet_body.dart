import 'package:flutter/material.dart';

import '../spacing.dart';

/// The content of a sheet, no taller than what it holds.
class SheetBody extends StatelessWidget {
  const SheetBody({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(
      PrototypeSpacing.md,
      PrototypeSpacing.xs,
      PrototypeSpacing.md,
      PrototypeSpacing.xl + MediaQuery.paddingOf(context).bottom,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}

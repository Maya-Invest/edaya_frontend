import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';

import '../spacing.dart';

class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(PrototypeSpacing.md),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) =>
      MobileCard(padding: padding, child: child);
}

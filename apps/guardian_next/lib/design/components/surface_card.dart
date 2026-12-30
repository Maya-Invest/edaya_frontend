import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';

import '../spacing.dart';

class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(PrototypeSpacing.md),
    this.onTap,
    this.tint,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? tint;

  @override
  Widget build(BuildContext context) =>
      MobileCard(padding: padding, onTap: onTap, color: tint, child: child);
}

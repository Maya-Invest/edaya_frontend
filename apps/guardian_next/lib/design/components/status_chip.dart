import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';

import '../colors.dart';

class StatusChip extends StatelessWidget {
  const StatusChip({
    super.key,
    required this.label,
    this.tone = SemanticTone.neutral,
    this.icon,
  });

  final String label;
  final SemanticTone tone;

  /// Overrides the default tone icon. Status is always icon + label + color.
  final IconData? icon;

  @override
  Widget build(BuildContext context) =>
      MobileStatus(label: label, tone: tone, icon: icon);
}

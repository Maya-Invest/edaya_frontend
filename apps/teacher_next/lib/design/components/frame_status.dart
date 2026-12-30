import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';

/// A state on the navy frame: always an icon and a word beside the colour.
class FrameStatus extends StatelessWidget {
  const FrameStatus({
    super.key,
    required this.icon,
    required this.label,
    this.color,
  });

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = MobileColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: colors.frameFill,
        borderRadius: BorderRadius.circular(MobileCorner.tag),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          Icon(icon, size: 16, color: color ?? colors.onFrameMuted),
          Flexible(
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: colors.onFrame,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

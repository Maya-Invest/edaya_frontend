import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';

import '../../app/guardian_words.dart';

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

/// What was recorded for a child, on the navy frame.
class FrameAttendance extends StatelessWidget {
  const FrameAttendance(this.status, {super.key, required this.missing});

  final String? status;

  /// Said when nothing is recorded.
  final String missing;

  @override
  Widget build(BuildContext context) => switch (status) {
    'present' => FrameStatus(
      icon: Icons.check_circle_outline,
      color: MobileFrameTone.ok,
      label: words(context, 'Présent', 'Present'),
    ),
    'absent' => FrameStatus(
      icon: Icons.cancel_outlined,
      color: MobileFrameTone.danger,
      label: words(context, 'Absent', 'Absent'),
    ),
    'late' => FrameStatus(
      icon: Icons.schedule,
      color: MobileFrameTone.warn,
      label: words(context, 'En retard', 'Late'),
    ),
    'excused' => FrameStatus(
      icon: Icons.verified_outlined,
      color: MobileFrameTone.ok,
      label: words(context, 'Excusé', 'Excused'),
    ),
    _ => FrameStatus(icon: Icons.radio_button_unchecked, label: missing),
  };
}

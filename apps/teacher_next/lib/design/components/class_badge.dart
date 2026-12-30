import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';

/// A class recognised at a glance, the way a teacher names it: "6e A".
class ClassBadge extends StatelessWidget {
  const ClassBadge(this.label, {super.key, this.size = 44, this.spoken = true});

  final String label;
  final double size;

  /// Off where the text beside the badge already names the class.
  final bool spoken;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      excluding: !spoken,
      child: Container(
        width: size * 1.2,
        height: size,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: scheme.primaryContainer,
          borderRadius: BorderRadius.circular(MobileCorner.control),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: scheme.onPrimaryContainer,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

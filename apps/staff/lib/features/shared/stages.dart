import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

/// Where a piece of work stands on its way from start to end.
class Stages extends StatelessWidget {
  const Stages(this.names, this.at, {super.key});
  final List<String> names;
  final int at;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final c = context.ed;
    return Semantics(
      label: t(
        'Step ${at + 1} of ${names.length}: ${names[at]}',
        'Étape ${at + 1} sur ${names.length} : ${names[at]}',
      ),
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, name) in names.indexed)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 4,
                      decoration: BoxDecoration(
                        color: i <= at ? c.primary : c.fill,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      name,
                      style: context.type.bodySmall!.copyWith(
                        color: i == at ? c.ink : c.muted,
                        fontWeight: i == at ? FontWeight.w700 : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

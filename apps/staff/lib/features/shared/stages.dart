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
      child: LayoutBuilder(
        builder: (context, box) {
          // A name that would break in the middle of a word is not shown under
          // its bar: only the current step is named then, on its own line.
          final tight = largeText(context) || box.maxWidth < 104 * names.length;
          final bars = _bars(context, names: !tight);
          if (!tight) return bars;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              bars,
              const SizedBox(height: 6),
              Text(
                '${at + 1}/${names.length} · ${names[at]}',
                style: context.type.bodySmall!.copyWith(color: c.ink, fontWeight: FontWeight.w700),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _bars(BuildContext context, {required bool names}) {
    final c = context.ed;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, name) in this.names.indexed)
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
                  if (names) ...[
                    const SizedBox(height: 6),
                    Text(
                      name,
                      style: context.type.bodySmall!.copyWith(
                        color: i == at ? c.ink : c.muted,
                        fontWeight: i == at ? FontWeight.w700 : null,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

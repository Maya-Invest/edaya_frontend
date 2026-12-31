import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../app/places.dart';
import '../../core/scope.dart';

/// The way back to Set-up, and to the pages that answer the same question.
class SetupTrail extends StatelessWidget {
  const SetupTrail({super.key});

  @override
  Widget build(BuildContext context) {
    if (IndexMode.of(context)) return const SizedBox.shrink();
    final lang = context.lang;
    final at = context.nav.location.path;
    final here = Setup.values.where((p) => at == p.path || at.startsWith('${p.path}/')).firstOrNull;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: Gap.xs,
      children: [
        TextButton.icon(
          onPressed: () => context.nav.open('/configuration'),
          icon: const Icon(Icons.arrow_back, size: 16),
          label: Text(lang.t('Set-up', 'Configuration')),
        ),
        if (here != null)
          for (final page in Setup.values)
            if (page.group == here.group && page.opens(context.can))
              Semantics(
                selected: page == here,
                child: TextButton(
                  onPressed: page == here ? null : () => context.nav.open(page.path),
                  style: TextButton.styleFrom(
                    disabledForegroundColor: context.ed.ink,
                    textStyle: context.type.labelLarge!.copyWith(
                      fontWeight: page == here ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  child: Text(lang.t(page.label.$1, page.label.$2)),
                ),
              ),
      ],
    );
  }
}

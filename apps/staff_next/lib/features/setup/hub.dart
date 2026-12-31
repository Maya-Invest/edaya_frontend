import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../app/places.dart';
import '../../core/scope.dart';

/// Everything a school changes a few times a year, sorted by what it answers.
class SetupPage extends StatelessWidget {
  const SetupPage({super.key});

  @override
  Widget build(BuildContext context) {
    final lang = context.lang;
    return Workbench(
      title: context.t('Set-up', 'Configuration'),
      description: context.t(
        'What rarely changes once the year has started.',
        'Ce qui change rarement une fois l’année lancée.',
      ),
      scroll: true,
      body: LayoutBuilder(
        builder: (context, box) {
          final columns = (box.maxWidth / 380).floor().clamp(1, 3);
          final width = (box.maxWidth - Gap.lg * (columns - 1)) / columns;
          return Wrap(
            spacing: Gap.lg,
            runSpacing: Gap.lg,
            children: [
              for (final group in SetupGroup.values)
                if ([
                      for (final page in Setup.values)
                        if (page.group == group && page.opens(context.can)) page,
                    ]
                    case final pages when pages.isNotEmpty)
                  SizedBox(
                    width: width,
                    child: Surface(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(left: 6, bottom: Gap.xs),
                            child: Text(
                              lang.t(group.label.$1, group.label.$2),
                              style: context.type.titleMedium,
                            ),
                          ),
                          for (final page in pages)
                            Semantics(
                              link: true,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(Corner.control),
                                onTap: () => context.nav.open(page.path),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
                                  child: Row(
                                    children: [
                                      Icon(page.icon, size: 20, color: context.ed.primary),
                                      const SizedBox(width: Gap.md),
                                      Expanded(
                                        child: TwoLine(
                                          lang.t(page.label.$1, page.label.$2),
                                          lang.t(page.detail.$1, page.detail.$2),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}

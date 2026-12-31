import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/places.dart';
import '../../core/scope.dart';

/// The groups this person may open something in, with those pages.
List<(SetupGroup, List<Setup>)> _open(BuildContext context) => [
  for (final group in SetupGroup.values)
    if ([
          for (final page in Setup.values)
            if (page.group == group && page.opens(context.can)) page,
        ]
        case final pages when pages.isNotEmpty)
      (group, pages),
];

/// Keeps the sections of Set-up beside the one being read. Where there is no
/// room the list is a page of its own, one press above.
class SetupFrame extends StatelessWidget {
  const SetupFrame({super.key, required this.child});
  final Widget child;

  static const _width = 248.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => LWatch(() {
      final path = context.nav.location.path;
      final here = Setup.of(path);
      // An open record needs its list and its own room more than the sections.
      final record = here != null && path.length > here.path.length;
      final beside = box.maxWidth >= (record ? 1160 : 900);
      final lang = context.lang;
      final way = Wayfinder.of(context);
      final page = Wayfinder(
        back:
            way ??
            (beside || here == null
                ? null
                : BackLink(
                    lang.t('Set-up', 'Configuration'),
                    onTap: () => context.nav.visit(Place.setup.path),
                  )),
        child: KeyedSubtree(key: const ValueKey('page'), child: child),
      );
      if (beside && here == null) {
        final first = _open(context).firstOrNull?.$2.first;
        if (first != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted && context.nav.now.path == Place.setup.path) {
              context.nav.pass(context, first.path);
            }
          });
          return const SizedBox.shrink();
        }
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (beside)
            Container(
              width: _width,
              decoration: BoxDecoration(
                border: BorderDirectional(end: BorderSide(color: context.ed.line)),
              ),
              child: _Sections(here),
            ),
          Expanded(child: page),
        ],
      );
    }),
  );
}

class _Sections extends StatelessWidget {
  const _Sections(this.here);
  final Setup? here;

  @override
  Widget build(BuildContext context) {
    final lang = context.lang;
    final c = context.ed;
    return Semantics(
      container: true,
      label: lang.t('Set-up sections', 'Sections de la configuration'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.md, Gap.xl, Gap.md, Gap.xl),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.sm, 0, Gap.sm, Gap.xs),
            child: Text(lang.t('Set-up', 'Configuration'), style: context.type.titleLarge),
          ),
          for (final (group, pages) in _open(context)) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.sm, Gap.lg, Gap.sm, Gap.xs),
              child: GroupName(lang.t(group.label.$1, group.label.$2)),
            ),
            for (final page in pages)
              Semantics(
                link: true,
                selected: page == here,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(Corner.control),
                  child: Material(
                    // The same mark as the open row of a table.
                    color: page == here ? c.tint.withValues(alpha: .6) : Colors.transparent,
                    child: InkWell(
                      onTap: () => context.nav.visit(page.path),
                      child: Container(
                        decoration: BoxDecoration(
                          border: BorderDirectional(
                            start: BorderSide(
                              width: 3,
                              color: page == here ? c.primary : Colors.transparent,
                            ),
                          ),
                        ),
                        padding: const EdgeInsetsDirectional.fromSTEB(Gap.sm - 3, 7, Gap.sm, 7),
                        child: Text(
                          lang.t(page.label.$1, page.label.$2),
                          style: context.type.bodyMedium!.copyWith(
                            color: c.ink,
                            fontWeight: page == here ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// The sections as a page of their own, for narrow windows.
class SetupPage extends StatelessWidget {
  const SetupPage({super.key});

  @override
  Widget build(BuildContext context) {
    final lang = context.lang;
    return Workbench(
      title: lang.t('Set-up', 'Configuration'),
      scroll: true,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Gap.lg,
        children: [
          for (final (group, pages) in _open(context))
            TitledCard(
              title: lang.t(group.label.$1, group.label.$2),
              rows: true,
              child: Column(
                children: [
                  for (final page in pages)
                    Semantics(
                      link: true,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(Corner.control),
                        onTap: () => context.nav.visit(page.path),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 9,
                            horizontal: TitledCard.inset,
                          ),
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
                              Icon(Icons.chevron_right, size: 20, color: context.ed.muted),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

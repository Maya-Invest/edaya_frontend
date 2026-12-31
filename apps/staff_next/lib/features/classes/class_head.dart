import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../app/places.dart';
import '../../core/class_context.dart';
import '../../core/scope.dart';

/// The class every page under it is about, and the way to the others.
///
/// Going to another class keeps the section being read, so the same check can
/// be made class after class.
class ClassHead extends StatelessWidget {
  const ClassHead(this.classId, this.tab, {super.key});
  final String classId;
  final ClassTab tab;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final work = context.work;
    final book = context.book;
    // Beside an open record only the class itself is left.
    final index = IndexMode.of(context);
    return Reads<List<Json>>(
      topics: const ['classes', 'levels', 'students'],
      load: book.classes,
      waiting: SizedBox(height: index ? 40 : 74),
      failed: (_, _, _) => SizedBox(height: index ? 40 : 74),
      builder: (context, classes) {
        final row = classes.where((c) => c.id == classId).firstOrNull;
        final tabs = {
          for (final item in ClassTab.values)
            if (row == null
                ? item.opens(work.can)
                : item.permissions.any(
                    ClassContext(work, classId, row.s('gradeLevelId'), row.s('name')).allowsAny,
                  ))
              item.path: t(item.label.$1, item.label.$2),
        };
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: Gap.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Popover(
                  width: 260,
                  anchor: (context, toggle, open) => TextButton(
                    onPressed: toggle,
                    style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          row?.s('name') ?? t('Class', 'Classe'),
                          style: context.type.titleLarge,
                        ),
                        const Icon(Icons.expand_more),
                      ],
                    ),
                  ),
                  content: (context, close) => ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 420),
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final other in classes)
                            PopoverOption(
                              label: other.s('name'),
                              detail: other.opt('gradeName'),
                              selected: other.id == classId,
                              autofocus: other.id == classId,
                              onTap: () {
                                close();
                                context.nav.open(
                                  '/classes/${Uri.encodeComponent(other.id)}/${tab.path}',
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (row != null && !index)
                  Text(
                    [
                      if (row.opt('gradeName') case final grade? when grade != row['name']) grade,
                      t('${row.i('students')} students', '${row.i('students')} élèves'),
                    ].join(' · '),
                    style: context.type.bodySmall,
                  ),
                if (row != null && !index)
                  IconButton(
                    tooltip: t('About this class', 'À propos de cette classe'),
                    iconSize: 18,
                    onPressed: () => context.nav.peek('class', classId),
                    icon: const Icon(Icons.info_outline),
                  ),
              ],
            ),
            if (!index)
              TabStrip(
                value: tab.path,
                tabs: tabs,
                onChanged: (path) => context.nav.open(
                  '/classes/${Uri.encodeComponent(classId)}/$path',
                  {'periodId': context.nav.now.queryParameters['periodId']},
                ),
              ),
            if (!index) const SizedBox(height: Gap.md),
          ],
        );
      },
    );
  }
}

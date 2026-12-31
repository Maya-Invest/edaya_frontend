import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../app/places.dart';
import '../../core/class_context.dart';
import '../../core/scope.dart';

/// Every class of the year by grade level. A class opens on the section this
/// person uses, so one press reaches the daily work.
class ClassesPage extends StatelessWidget {
  const ClassesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final work = context.work;
    return Reads<List<Json>>(
      topics: const ['classes', 'levels', 'students'],
      load: context.book.classes,
      builder: (context, classes) {
        final text = context.nav.location.queryParameters['q'] ?? '';
        final found = [
          for (final row in classes)
            if (matches(text, [row['name'], row['gradeName'], row['shortName']])) row,
        ];
        final levels = <String, List<Json>>{};
        for (final row in found) {
          (levels[row.s('gradeName')] ??= []).add(row);
        }
        return Workbench(
          title: t('Classes', 'Classes'),
          count: context.lang.number(classes.length),
          filters: [
            SearchField(
              value: text,
              hint: t('Class or grade level', 'Classe ou niveau'),
              onChanged: (value) => context.nav.set({'q': value.isEmpty ? null : value}),
            ),
          ],
          body: classes.isEmpty
              ? EmptyState(
                  icon: Icons.meeting_room_outlined,
                  title: t('No class this year', 'Aucune classe cette année'),
                  detail: t(
                    'Classes are created in Set-up → Classes.',
                    'Les classes se créent dans Configuration → Classes.',
                  ),
                  action: Setup.classes.opens(work.can)
                      ? OutlinedButton(
                          onPressed: () => context.nav.open(Setup.classes.path),
                          child: Text(t('Open Set-up', 'Ouvrir la configuration')),
                        )
                      : null,
                )
              : found.isEmpty
              ? EmptyState(
                  icon: Icons.filter_alt_off_outlined,
                  title: t('Nothing matches', 'Aucun résultat'),
                )
              : ListView(
                  children: [
                    for (final level in levels.entries) ...[
                      SectionTitle(level.key.isEmpty ? t('Other', 'Autres') : level.key),
                      Surface(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            for (final (i, row) in level.value.indexed) ...[
                              if (i > 0) Divider(height: 1, color: context.ed.line),
                              _ClassRow(row),
                            ],
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: Gap.xl),
                  ],
                ),
        );
      },
    );
  }
}

/// One class: its name opens the usual section, the links the others.
class _ClassRow extends StatelessWidget {
  const _ClassRow(this.row);
  final Json row;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final group = ClassContext(context.work, row.id, row.s('gradeLevelId'), row.s('name'));
    final tabs = [
      for (final tab in ClassTab.values)
        if (tab.permissions.any(group.allowsAny)) tab,
    ];
    final capacity = row.n('capacity')?.toInt();
    final students = row.i('students');
    void open(ClassTab tab) =>
        context.nav.open('/classes/${Uri.encodeComponent(row.id)}/${tab.path}');
    final name = Semantics(
      link: true,
      child: InkWell(
        onTap: tabs.isEmpty ? null : () => open(tabs.first),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(row.s('name'), style: context.type.titleMedium),
              Text(
                capacity == null
                    ? t('$students students', '$students élèves')
                    : t('$students of $capacity places', '$students places sur $capacity'),
                style: context.type.bodySmall!.copyWith(
                  color: capacity != null && students > capacity ? context.ed.warn : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, box) {
        final words = box.maxWidth >= 860;
        final links = [
          for (final tab in tabs)
            words
                ? TextButton.icon(
                    onPressed: () => open(tab),
                    icon: Icon(tab.icon, size: 18),
                    label: Text(
                      t(tab.label.$1, tab.label.$2),
                      semanticsLabel: '${row.s('name')}, ${t(tab.label.$1, tab.label.$2)}',
                    ),
                  )
                : IconButton(
                    tooltip: '${row.s('name')} · ${t(tab.label.$1, tab.label.$2)}',
                    iconSize: 20,
                    onPressed: () => open(tab),
                    icon: Icon(tab.icon),
                  ),
        ];
        if (box.maxWidth < 480) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              name,
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
                child: Wrap(children: links),
              ),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: name),
            ...links,
            const SizedBox(width: Gap.sm),
          ],
        );
      },
    );
  }
}

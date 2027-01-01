import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../app/places.dart';
import '../../core/class_context.dart';
import '../../core/csv.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart' show runNow;
import '../teachers/assignments.dart';
import '../tools/import_button.dart';

/// Every class of the year by grade level. A class opens on the section this
/// person uses, so one press reaches the daily work.
class ClassesPage extends StatelessWidget {
  const ClassesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final work = context.work;
    final assigns = assignsTeachers(work);
    final book = context.book;
    return Reads<(List<Json>, Map<String, List<String>>)>(
      topics: const ['classes', 'levels', 'students', 'assignments', 'subjects'],
      load: () async {
        final gaps = assigns
            ? book.unstaffed().catchError((Object _) => const <String, List<String>>{})
            : Future.value(const <String, List<String>>{});
        return (await book.classes(), await gaps);
      },
      builder: (context, read) {
        final (classes, gaps) = read;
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
          actions: [
            if (assigns && classes.isNotEmpty)
              IconButton(
                tooltip: t('Export who teaches what (CSV)', 'Exporter qui enseigne quoi (CSV)'),
                onPressed: () => _export(context),
                icon: const Icon(Icons.download),
              ),
            const ImportButton(ImportKind.classes),
          ],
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
                      Padding(
                        padding: const EdgeInsets.only(top: Gap.xl, bottom: Gap.sm),
                        child: GroupName(level.key.isEmpty ? t('Other', 'Autres') : level.key),
                      ),
                      Surface(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            for (final (i, row) in level.value.indexed) ...[
                              if (i > 0) Divider(height: 1, color: context.ed.line),
                              _ClassRow(row, gaps: gaps[row.id] ?? const []),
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

/// Every subject of every class with who teaches it.
Future<void> _export(BuildContext context) async {
  final t = context.lang.t;
  final lang = context.lang;
  await runNow(context, () async {
    final book = await AssignmentBook.load(context);
    final active = book.rows.where((r) => r['status'] == 'active').toList();
    String who(Iterable<Json> rows) =>
        rows.map((r) => personName(book.teachers[r['teacherId']] ?? const {})).join(', ');
    downloadCsv('teacher-assignments.csv', [
      [t('Class', 'Classe'), t('Subject', 'Matière'), t('Teacher', 'Enseignant')],
      for (final group in book.classes) ...[
        [
          group.s('name'),
          t('Class teacher', 'Professeur principal'),
          who(active.where((r) => r['kind'] == 'homeroom' && r['classGroupId'] == group.id)),
        ],
        for (final offer in book.offers.values)
          if (offer.classId == group.id && offer.offered)
            [
              group.s('name'),
              catalogLabel(offer.subject, lang.code),
              who(active.where((r) => r['classSubjectId'] == offer.id)),
            ],
      ],
    ]);
  }, done: t('Exported.', 'Exporté.'));
}

/// One class: its name opens the usual section, the links the others.
class _ClassRow extends StatelessWidget {
  const _ClassRow(this.row, {required this.gaps});
  final Json row;

  /// Subjects without a teacher, and the class teacher when there is none.
  final List<String> gaps;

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
    final posts = gaps.isEmpty || !tabs.contains(ClassTab.teaching)
        ? null
        : Semantics(
            link: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(99),
              onTap: () => open(ClassTab.teaching),
              child: Tooltip(
                message: postNames(gaps, context.lang),
                child: StatusPill(
                  gaps.length == 1
                      ? t('1 post to fill', '1 poste à pourvoir')
                      : t('${gaps.length} posts to fill', '${gaps.length} postes à pourvoir'),
                  tone: Tone.warn,
                ),
              ),
            ),
          );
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
              if (posts != null)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.sm),
                    child: posts,
                  ),
                ),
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
            if (posts != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: Gap.md),
                child: posts,
              ),
            ...links,
            const SizedBox(width: Gap.sm),
          ],
        );
      },
    );
  }
}

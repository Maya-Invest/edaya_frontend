import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/listing.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import '../shared/peeks.dart';
import 'assignments.dart';

const _topics = ['assignments', 'subjects', 'teachers'];

/// Names a teacher from the class they will teach. `on` is the assignment to
/// change, or `class` for the class teacher.
class ClassAssignment extends StatelessWidget {
  const ClassAssignment(this.bench, this.classId, {super.key, this.offer});
  final Bench bench;
  final String classId;

  /// The subject of this class the form was opened on.
  final String? offer;

  @override
  Widget build(BuildContext context) => FormRead<AssignmentBook>(
    bench,
    load: () => AssignmentBook.load(context, classId: classId),
    builder: (context, book) => AssignmentForm(
      bench,
      book,
      row: book.rows.where((r) => r.id == bench.subject).firstOrNull,
      offer: offer,
      homeroomOf: offer == null ? classId : null,
    ),
  );
}

/// Who leads the class, above the subjects it is taught.
class ClassTeacherLine extends StatelessWidget {
  const ClassTeacherLine(this.bench, this.classId, {super.key});
  final Bench bench;
  final String classId;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    if (!context.canAny(const ['STAFF_READ', 'ACCESS_CONTROL_READ'])) {
      return const SizedBox.shrink();
    }
    final manages = assignsTeachers(context.work);
    return Reads<AssignmentBook>(
      key: ValueKey(classId),
      topics: _topics,
      load: () => AssignmentBook.load(context, classId: classId),
      waiting: const SizedBox(height: 56),
      failed: (_, _, _) => const SizedBox.shrink(),
      builder: (context, book) {
        final held = [
          for (final row in book.rows)
            if (row['status'] == 'active' &&
                row['kind'] == 'homeroom' &&
                row['classGroupId'] == classId)
              row,
        ];
        return Surface(
          padding: const EdgeInsets.fromLTRB(20, Gap.sm, Gap.md, Gap.sm),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Gap.md,
            children: [
              Wrap(
                spacing: Gap.md,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(t('Class teacher', 'Professeur principal'), style: context.type.bodySmall),
                  if (held.isEmpty)
                    StatusPill(t('Nobody yet', 'À pourvoir'), tone: Tone.warn)
                  else
                    Text(
                      [
                        for (final row in held)
                          personName(book.teachers[row['teacherId']] ?? const {}),
                      ].join(', '),
                      style: context.type.titleSmall,
                    ),
                ],
              ),
              if (manages)
                TextButton(
                  onPressed: () => bench.act('assign', on: held.firstOrNull?.id ?? 'class'),
                  child: Text(held.isEmpty ? t('Assign', 'Affecter') : t('Change', 'Modifier')),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Who teaches one subject of the class, and the way to change it.
class SubjectTeachers extends StatelessWidget {
  const SubjectTeachers(this.bench, this.classId, this.offer, {super.key});
  final Bench bench;
  final String classId, offer;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    if (!context.canAny(const ['STAFF_READ', 'ACCESS_CONTROL_READ'])) {
      return const SizedBox.shrink();
    }
    final manages = assignsTeachers(context.work);
    final add = !manages ? null : () => bench.act('assign');
    return Reads<AssignmentBook>(
      key: ValueKey(offer),
      topics: _topics,
      load: () => AssignmentBook.load(context, classId: classId),
      builder: (context, book) {
        final held = [
          for (final row in book.rows)
            if (row['status'] == 'active' && row['classSubjectId'] == offer) row,
        ];
        if (held.isEmpty) {
          return SectionCard(
            t('Teachers', 'Enseignants'),
            children: [
              Notice(
                t('Nobody teaches this subject yet.', 'Personne n’enseigne encore cette matière.'),
                tone: Tone.warn,
                action: add == null
                    ? null
                    : TextButton(
                        onPressed: add,
                        child: Text(t('Assign a teacher', 'Affecter un enseignant')),
                      ),
              ),
            ],
          );
        }
        return SectionCard(
          t('Teachers', 'Enseignants'),
          trailing: add == null
              ? null
              : TextButton.icon(
                  onPressed: add,
                  icon: const Icon(Icons.add, size: 17),
                  label: Text(t('Add another teacher', 'Ajouter un autre enseignant')),
                ),
          children: [
            Ruled(gap: 0, [
              for (final row in held)
                PersonLink(
                  book.teachers[row['teacherId']] ?? {'id': row['teacherId']},
                  kind: 'teacher',
                  detail: [
                    assignmentDates(row, context.lang) ?? t('Whole year', 'Toute l’année'),
                    ?row.opt('responsibility'),
                  ].join(' · '),
                  trailing: !manages
                      ? null
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: t('Change the assignment', 'Modifier l’affectation'),
                              iconSize: 18,
                              onPressed: () => bench.act('assign', on: row.id),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            IconButton(
                              tooltip: t('Remove the assignment', 'Supprimer l’affectation'),
                              iconSize: 18,
                              onPressed: () => removeAssignment(
                                context,
                                row,
                                '${personName(book.teachers[row['teacherId']] ?? const {})} · ${dutyName(row, book, context.lang)} · ${book.className(classId)}',
                              ),
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                ),
            ]),
          ],
        );
      },
    );
  }
}

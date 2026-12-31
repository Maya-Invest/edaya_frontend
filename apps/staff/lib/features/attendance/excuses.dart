import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/listing.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import '../shared/peeks.dart';
import '../incidents/incidents.dart' show ClassFilter;
import 'register.dart';
import 'writer.dart';

/// Every reason for an absence still waiting for an answer, whatever the
/// class or the day.
class ExcusesPage extends StatelessWidget {
  const ExcusesPage({super.key});

  Future<ListPage> _load(BuildContext context, ListQuery query) async {
    final work = context.work;
    final book = context.book;
    final marks = await work.client.attendance.listAll({
      'schoolId': work.schoolId,
      'justificationStatus': 'pending',
    });
    final sheets = <String, Json>{};
    final keys = {for (final row in marks) row.s('sheetId')}.toList();
    for (var i = 0; i < keys.length; i += 80) {
      final found = await work.client.attendanceSheets.listAll({
        'id': {r'$in': keys.skip(i).take(80).toList()},
      });
      sheets.addAll({for (final row in found) row.id: row});
    }
    final classes = {for (final row in await book.classes()) row.id: row};
    final from = work.year?.day('startDate') ?? '', to = work.year?.day('endDate') ?? '';
    final kept = [
      for (final row in marks)
        if (sheets[row['sheetId']] case final sheet?
            when classes.containsKey(sheet['classGroupId']) &&
                sheet.day('date').compareTo(from) >= 0 &&
                sheet.day('date').compareTo(to) <= 0)
          (row, sheet),
    ];
    final people = await studentsOf(work, [for (final (row, _) in kept) row.s('studentId')]);
    return ListPage.all(
      [
        for (final (row, sheet) in kept)
          {
            ...row,
            'student': switch (people[row['studentId']]) {
              final Json person => personName(person),
              null => null,
            },
            'classId': sheet['classGroupId'],
            'className': classes[sheet['classGroupId']]!['name'],
            'lessonId': sheet['lessonSessionId'],
            'date': sheet.day('date'),
          },
      ]..sort((a, b) => a.s('date').compareTo(b.s('date'))),
      query,
      search: (row) => [row['student'], row['className'], row['reason']],
      where: (row) => query['class'] == null || row['classId'] == query['class'],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    return Reads<List<Json>>(
      topics: const ['classes'],
      load: context.book.classes,
      builder: (context, classes) {
        final grades = {for (final row in classes) row.id: row.opt('gradeLevelId')};
        final writer = AttendanceWriter(context.work, gradeOf: (id) => grades[id]);
        return ListBench(
          base: '/school/excuses',
          title: t('Absence reasons to answer', 'Motifs d’absence à traiter'),
          description: t(
            'The oldest come first. A decision opens the next one.',
            'Les plus anciens d’abord. Une décision ouvre le suivant.',
          ),
          topics: const ['attendance'],
          load: (query) => _load(context, query),
          search: t('Student or reason', 'Élève ou motif'),
          labelOf: (row) => row.opt('student') ?? t('Student', 'Élève'),
          emptyIcon: Icons.task_alt,
          emptyTitle: t('Nothing to answer', 'Rien à traiter'),
          emptyDetail: t(
            'Reasons sent by families or noted by teachers appear here.',
            'Les motifs envoyés par les familles ou notés par les enseignants apparaissent ici.',
          ),
          filters: (context, bench) => [ClassFilter(bench)],
          columns: [
            Col(
              label: t('Student', 'Élève'),
              flex: 3,
              cell: (_, row) => TwoLine(
                row.opt('student') ?? t('Student not shown', 'Élève non affiché'),
                row.s('className'),
              ),
            ),
            Col(
              label: t('Reason given', 'Motif invoqué'),
              flex: 4,
              from: 560,
              cell: (_, row) => Cell(row.opt('reason') ?? '—'),
            ),
            Col(
              label: t('Day', 'Jour'),
              width: 124,
              cell: (_, row) => Cell(lang.date(row.s('date'))),
            ),
            Col(
              label: t('Mark', 'Pointage'),
              width: 120,
              from: 700,
              cell: (_, row) => StatusPill(
                attendanceName(row.opt('status'), t),
                tone: attendanceTone(row.opt('status')),
              ),
            ),
          ],
          panel: (context, bench, id, row) {
            if (id == null) return null;
            if (row == null) return MissingRecord(bench);
            final group = row.s('classId');
            final lesson = row.opt('lessonId');
            final next = bench.neighbour(1);
            return JustificationForm(
              bench,
              lesson == null
                  ? Occurrence.daily(group, row.s('date'))
                  : Occurrence.lesson(group, lesson),
              writer,
              key: ValueKey(id),
              record: id,
              subtitle: PersonLink({
                'id': row.s('studentId'),
                'name': row.opt('student') ?? '',
              }, kind: 'student'),
              onClose: bench.close,
              onDone: () => next == null ? bench.close() : bench.open(next),
            );
          },
        );
      },
    );
  }
}

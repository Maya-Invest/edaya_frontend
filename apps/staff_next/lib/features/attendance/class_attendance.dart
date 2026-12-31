import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../app/places.dart';
import '../../core/listing.dart';
import '../../core/scope.dart';
import '../../core/school_today.dart';
import '../../core/week.dart';
import '../classes/class_head.dart';
import '../shared/document_panel.dart';
import '../shared/list_bench.dart';
import 'register.dart';
import 'writer.dart';

/// Every day of a class that takes attendance once a day.
///
/// Today is offered first. In a class that marks each lesson, this page shows
/// the days recorded so far and sends people to the timetable.
class ClassAttendancePage extends StatelessWidget {
  const ClassAttendancePage(this.classId, {super.key});
  final String classId;

  static String progress(Json row, int total) {
    final done = row.i('recordedCount');
    return total == 0 || done == 0
        ? 'unmarked'
        : done >= total
        ? 'marked'
        : 'partial';
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final work = context.work;
    final book = context.book;
    final today = schoolToday(work);
    final names = {
      'marked': t('Complete', 'Complet'),
      'partial': t('Started', 'En cours'),
      'unmarked': t('Not marked', 'Non pointé'),
    };
    return Reads<Json?>(
      key: ValueKey(classId),
      topics: const ['classes'],
      load: () => book.classById(classId),
      builder: (context, group) {
        final daily = group?['attendanceMode'] == 'daily';
        final writer = AttendanceWriter(
          work,
          gradeOf: (id) => id == classId ? group?.opt('gradeLevelId') : null,
        );
        final records = daily && writer.allowed('ATTENDANCE_RECORD', classId);
        String day(String id) => id.split(':').last;
        return ListBench(
          base: '/classes/${Uri.encodeComponent(classId)}/attendance',
          title: t('Attendance', 'Présences'),
          above: ClassHead(classId, ClassTab.attendance),
          byPath: true,
          panelWidth: 620,
          topics: const ['attendance'],
          load: (query) async {
            final data = await work.client.runQuery('get-class-attendance-overview', {
              'classGroupId': classId,
            });
            final total = data.i('studentCount');
            final rows = [
              for (final row in data.list('days'))
                {...row, 'date': row.day('date'), 'total': total, 'progress': progress(row, total)},
            ]..sort((a, b) => b.s('date').compareTo(a.s('date')));
            return ListPage.all(
              rows,
              query,
              where: (row) => query['completion'] == null || row['progress'] == query['completion'],
              extra: rows.any((row) => row['date'] == today),
            );
          },
          labelOf: (row) => context.lang.date(row.s('date'), utc: true),
          emptyTitle: t('No day recorded yet', 'Aucune journée enregistrée'),
          emptyIcon: Icons.how_to_reg_outlined,
          intro: (context, bench, page) => group == null || daily
              ? null
              : Notice(
                  t(
                    'This class marks attendance lesson by lesson.',
                    'Cette classe fait l’appel à chaque séance.',
                  ),
                  action: TextButton(
                    onPressed: () =>
                        context.nav.open('/classes/${Uri.encodeComponent(classId)}/timetable'),
                    child: Text(t('Open the timetable', 'Ouvrir l’emploi du temps')),
                  ),
                ),
          actions: (context, bench, page) => [
            if (records)
              FilledButton.icon(
                onPressed: () => bench.openId('daily:$classId:$today', tab: ''),
                icon: const Icon(Icons.how_to_reg_outlined, size: 18),
                label: Text(
                  page?.extra == true
                      ? t('Open today', 'Ouvrir aujourd’hui')
                      : t('Take today’s attendance', 'Faire l’appel du jour'),
                ),
              ),
            if (records)
              DateButton(
                label: t('Another day', 'Un autre jour'),
                first: work.year?.day('startDate'),
                last: today,
                onPicked: (value) => bench.openId('daily:$classId:$value', tab: ''),
              ),
          ],
          filters: (context, bench) => [
            ChoiceFilter<String>(
              label: t('State', 'État'),
              value: bench.filterOrNull('completion'),
              options: names,
              onChanged: (value) => bench.setFilter({'completion': value}),
            ),
          ],
          columns: [
            Col(
              label: t('Day', 'Jour'),
              flex: 3,
              cell: (context, row) => TwoLine(context.lang.longDay(row.s('date'))),
            ),
            Col(
              label: t('Marked', 'Pointés'),
              width: 120,
              cell: (_, row) => Cell('${row['recordedCount']} / ${row['total']}'),
            ),
            Col(
              label: t('State', 'État'),
              width: 140,
              from: 420,
              cell: (_, row) => StatusPill(
                names[row['progress']]!,
                tone: switch (row['progress']) {
                  'marked' => Tone.ok,
                  'partial' => Tone.warn,
                  _ => Tone.neutral,
                },
              ),
            ),
          ],
          panel: (context, bench, id, row) {
            if (id == null) return null;
            final date = day(id);
            final title = context.lang.longDay(date);
            final occurrence = Occurrence.daily(classId, date);
            if (bench.action == 'print') {
              return DocumentPanel(
                bench,
                template: 'attendance-sheet.v1',
                source: '$classId:$date',
                classId: classId,
                name: '${group?.s('name') ?? ''} $date'.trim(),
              );
            }
            if (bench.action == 'justify') return JustificationForm(bench, occurrence, writer);
            return Inspector(
              cards: true,
              title: title.isEmpty ? date : title,
              subtitle: Text(group?.s('name') ?? ''),
              onClose: bench.close,
              actions: [
                OutlinedButton.icon(
                  onPressed: () => bench.act('print'),
                  icon: const Icon(Icons.print_outlined, size: 18),
                  label: Text(t('Attendance sheet', 'Feuille d’appel')),
                ),
              ],
              child: date.compareTo(today) > 0
                  ? Notice(
                      t('This day has not come yet.', 'Cette journée n’est pas encore arrivée.'),
                    )
                  : Register(
                      key: ValueKey(id),
                      bench: bench,
                      occurrence: occurrence,
                      writer: writer,
                      writable: daily,
                    ),
            );
          },
        );
      },
    );
  }
}

/// Opens a calendar from a button.
class DateButton extends StatelessWidget {
  const DateButton({
    super.key,
    required this.label,
    required this.onPicked,
    required this.last,
    this.first,
  });
  final String label;
  final String? first;
  final String last;
  final ValueChanged<String> onPicked;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: () async {
      final end = DateTime.parse(last);
      final start = DateTime.tryParse(first ?? '');
      final from = start == null || start.isAfter(end) ? DateTime(end.year - 1) : start;
      final chosen = await showDatePicker(
        context: context,
        initialDate: end,
        firstDate: from,
        lastDate: end,
      );
      if (chosen != null) onPicked(dayKey(DateTime.utc(chosen.year, chosen.month, chosen.day)));
    },
    icon: const Icon(Icons.event_outlined, size: 18),
    label: Text(label),
  );
}

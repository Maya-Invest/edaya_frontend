import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/class_context.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'teacher_profile_controller.dart';
import 'teacher_timetable_controller.dart';

class TeacherTimetable extends LScopedView<TeacherTimetableController> {
  const TeacherTimetable({super.key});
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<TeacherTimetableController>(
        () =>
            TeacherTimetableController(scope.find<TeacherProfileController>()),
      );
  @override
  Widget buildView(
    BuildContext context,
    TeacherTimetableController controller,
  ) {
    final c = controller, t = context.t, lang = context.labels.language;
    String display(String value) => SchoolDates.displayDate(value, lang);
    if (!c.validYear) {
      return Text(
        t('Année scolaire indisponible.', 'School year unavailable.'),
      );
    }
    return result(
      context,
      c,
      (agenda) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.inset,
        children: [
          DeskCollectionToolbar(
            filter: OutlinedButton.icon(
              onPressed: () async {
                c.go(
                  await showDatePicker(
                    context: context,
                    initialDate: c.target,
                    firstDate: c.start!,
                    lastDate: c.end!,
                  ),
                );
              },
              icon: const Icon(Icons.calendar_month_outlined),
              label: Text(display(c.date)),
            ),
            summary: context.labels.resultCount(
              c.days.fold<int>(0, (n, day) => n + (agenda[day]?.length ?? 0)),
            ),
            menu: DeskCollectionMenu(
              label: t('Actions du tableau', 'Table actions'),
              commands: {
                if (c.inYear) t('Aujourd’hui', 'Today'): () => c.go(c.today),
                if (c.earlier case final previous?)
                  t(
                    'Jour précédent avec séances',
                    'Previous teaching day',
                  ): () =>
                      c.go(SchoolDates.parse(previous)),
              },
            ),
          ),
          if (!c.inYear)
            Text(
              t(
                'Aujourd’hui est hors de cette année scolaire.',
                'Today falls outside this school year.',
              ),
            ),
          if (agenda.isEmpty)
            Text(
              t(
                'Aucune séance cette année scolaire.',
                'No sessions this school year.',
              ),
            )
          else
            for (final day in c.days)
              DeskPanel(
                children: [
                  if (day != c.date)
                    Text(display(day), style: context.type.titleMedium),
                  if (agenda[day] == null)
                    Text(
                      t(
                        'Aucune séance à cette date.',
                        'No sessions on this date.',
                      ),
                    ),
                  for (final event in agenda[day] ?? [])
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextButton(
                          onPressed: c.canOpen(event)
                              ? () => c.open(event)
                              : null,
                          child: Text(catalogLabel(event['title'], lang)),
                        ),
                        Text(
                          [
                            '${c.time(event['startsAt'])} – ${c.time(event['endsAt'])}',
                            c.className(event),
                            if (event['subjectLabel'] != null &&
                                event['subjectLabel'] != event['title'])
                              catalogLabel(event['subjectLabel'], lang),
                            if (event['status'] == 'cancelled')
                              t('Annulée', 'Cancelled'),
                          ].join(' · '),
                        ),
                      ],
                    ),
                ],
              ),
          if (c.more)
            TextButton(
              onPressed: c.showMore,
              child: Text(t('Afficher la suite', 'Load more')),
            ),
        ],
      ),
    );
  }
}

import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/features/students/profile/student_profile_controller.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'attendance_writer.dart';
import 'register.dart';
import 'student_attendance_controller.dart';

class StudentAttendance extends LScopedView<StudentAttendanceController> {
  const StudentAttendance({super.key});
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<StudentAttendanceController>(
        () =>
            StudentAttendanceController(scope.find<StudentProfileController>()),
      );
  @override
  Widget buildView(
    BuildContext context,
    StudentAttendanceController controller,
  ) {
    final t = context.t, labels = context.labels;
    return result(
      context,
      controller,
      (history) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.inset,
        children: [
          if (controller.busy) const LinearProgressIndicator(),
          if (controller.error != null)
            Text(switch (controller.error) {
              'date' => t('Date invalide', 'Invalid date'),
              'denied' => t(
                'Modification non autorisée.',
                'Correction not permitted.',
              ),
              'load' => t(
                'Chargement impossible. Réessayez.',
                'Could not load more. Try again.',
              ),
              _ => t(
                'Impossible d’enregistrer. Réessayez.',
                'Could not save. Try again.',
              ),
            }, style: TextStyle(color: context.colors.error)),
          if (controller.editing)
            StaffDialog(
              scroll: true,
              onDismiss: controller.profile.close,
              child: Align(
                alignment: Alignment.topLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 500),
                  child: DeskPanel(
                    children: [
                      Text(
                        t('Déclarer une absence', 'Record absence'),
                        style: context.type.titleMedium,
                      ),
                      TextField(
                        controller: controller.date,
                        enabled: !controller.busy,
                        keyboardType: TextInputType.datetime,
                        decoration: InputDecoration(
                          labelText: 'Date',
                          hintText: t('JJ/MM/AAAA', 'YYYY-MM-DD'),
                        ),
                      ),
                      DeskGroup([
                        for (final key in ['absent', 'late'])
                          ChoiceChip(
                            selected: controller.status == key,
                            label: Text(labels.mark(key)),
                            onSelected: controller.busy
                                ? null
                                : (_) => controller.change(key),
                          ),
                      ]),
                      DeskGroup([
                        TextButton(
                          onPressed: controller.busy
                              ? null
                              : controller.profile.close,
                          child: Text(t('Annuler', 'Cancel')),
                        ),
                        FilledButton(
                          onPressed: controller.busy
                              ? null
                              : () => controller.save(labels.language),
                          child: Text(t('Enregistrer', 'Save')),
                        ),
                      ]),
                    ],
                  ),
                ),
              ),
            ),
          ...[
            DeskCollectionToolbar(
              primary: controller.canRecord
                  ? FilledButton.icon(
                      onPressed: controller.busy ? null : controller.add,
                      icon: const Icon(Icons.add, size: Desk.icon),
                      label: Text(t('Déclarer une absence', 'Record absence')),
                    )
                  : null,
              summary: context.labels.resultCount(controller.items.length),
              menu: controller.timetable
                  ? DeskCollectionMenu(
                      label: t('Actions du tableau', 'Table actions'),
                      commands: {
                        t('Emploi du temps', 'Timetable'):
                            controller.openTimetable,
                      },
                    )
                  : null,
            ),
            if (controller.sessionMode)
              Text(
                t(
                  'L’appel se fait par séance.',
                  'Attendance is taken per lesson.',
                ),
              ),
            if (controller.items.isEmpty)
              DeskEmpty(t('Aucune présence enregistrée', 'No attendance yet'))
            else ...[
              DeskGroup([
                for (final key in marks)
                  Text(
                    '${labels.mark(key)} · ${history[key]}',
                    style: context.type.titleSmall,
                  ),
              ]),
              for (final r in controller.items) ...[
                const Divider(height: 1),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: Desk.related,
                        children: [
                          Text(
                            r['label'] ??
                                (r['eventKind'] == 'daily'
                                    ? t('Appel du jour', 'Daily')
                                    : t('Séance', 'Lesson')),
                            style: context.type.titleSmall,
                          ),
                          Text(
                            [
                              SchoolDates.displayDate(
                                r['date'],
                                labels.language,
                              ),
                              ?r['time'],
                            ].join(' · '),
                          ),
                        ],
                      ),
                    ),
                    Text(labels.mark(r['status'])),
                  ],
                ),
              ],
              if (controller.more)
                TextButton(
                  onPressed: controller.busy ? null : controller.loadMore,
                  child: Text(t('Afficher la suite', 'Show more')),
                ),
            ],
          ],
        ],
      ),
    );
  }
}

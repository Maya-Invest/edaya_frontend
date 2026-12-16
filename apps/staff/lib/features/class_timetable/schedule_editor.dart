import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/class_context.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'class_timetable_controller.dart';
import 'schedule_editor_controller.dart';

class ScheduleEditor extends LScopedView<ScheduleEditorController> {
  const ScheduleEditor({super.key});
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<ScheduleEditorController>(
        () => ScheduleEditorController(scope.find<ClassTimetableController>()),
      );
  @override
  Widget buildView(BuildContext context, ScheduleEditorController controller) {
    final c = controller, t = context.t, language = context.labels.language;
    Widget field(String id, String label, {double width = 360}) =>
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: width),
          child: TextField(
            controller: c.fields[id],
            enabled: !c.busy,
            decoration: InputDecoration(labelText: label),
            onChanged: (v) => c.change(id, v),
          ),
        );
    final action = switch (c.action) {
      'reschedule' => t('Déplacer la séance', 'Move lesson'),
      'edit-event' => t('Modifier la séance', 'Edit lesson'),
      'cancel' => t('Annuler la séance', 'Cancel lesson'),
      'create-schedule' => t('Créer un créneau', 'Create schedule'),
      _ => t('Créer une séance', 'Create session'),
    };
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: Desk.maxForm),
        child: DeskPanel(
          children: [
            Text(action, style: context.type.titleLarge),
            if (!c.edit && c.table.zone.name != 'UTC')
              Text(
                t('Heures en UTC', 'Times in UTC'),
                style: context.type.bodySmall,
              ),
            if (c.cancel || c.move)
              Text('${c.event!.title} · ${c.event!.date} · ${c.event!.times}'),
            if (c.cancel)
              Text(
                t(
                  'Seule cette séance sera annulée.',
                  'Only this occurrence will be cancelled.',
                ),
              ),
            if (c.action == 'new-session' && c.canAssess)
              DeskGroup([
                ChoiceChip(
                  label: Text(t('Leçon', 'Lesson')),
                  selected: !c.quiz,
                  onSelected: (_) => c.change('kind', 'lesson'),
                ),
                ChoiceChip(
                  label: Text(t('Évaluation', 'Quiz')),
                  selected: c.quiz,
                  onSelected: (_) => c.change('kind', 'assessment'),
                ),
              ]),
            if (!c.cancel && !c.move) ...[
              if (c.subjects.isEmpty)
                Text(t('Aucune matière disponible.', 'No subjects available.'))
              else
                DropdownButtonFormField<String>(
                  key: ValueKey(c.quiz),
                  isExpanded: true,
                  initialValue: c.subjects.containsKey(c.value('subject'))
                      ? c.value('subject')
                      : null,
                  decoration: InputDecoration(
                    labelText: t('Matière', 'Subject'),
                  ),
                  items: [
                    for (final e in c.subjects.entries)
                      DropdownMenuItem(
                        value: e.key,
                        child: Text(
                          catalogLabel(e.value, language),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) => c.change('subject', v ?? ''),
                ),
              field('title', t('Titre', 'Title')),
              if (c.quiz)
                DeskGroup([
                  field('max', t('Barème', 'Max score'), width: 150),
                  field('coefficient', 'Coefficient', width: 150),
                ]),
            ],
            if (!c.edit && !c.cancel) ...[
              if (c.action == 'create-schedule')
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(t('Chaque semaine', 'Repeat weekly')),
                  value: c.recurring,
                  onChanged: (v) => c.change('repeat', v ? 'yes' : 'no'),
                ),
              DeskGroup([
                OutlinedButton.icon(
                  onPressed: c.busy
                      ? null
                      : () async {
                          c.pick(
                            await showDatePicker(
                              context: context,
                              initialDate: c.date,
                              firstDate: DateTime(1900),
                              lastDate: DateTime(2199, 12, 31),
                            ),
                          );
                        },
                  icon: const Icon(Icons.calendar_today_outlined),
                  label: Text(
                    SchoolDates.displayDate(c.value('day'), language),
                  ),
                ),
                field('start', t('Début (HH:mm)', 'Start (HH:mm)'), width: 155),
                field('end', t('Fin (HH:mm)', 'End (HH:mm)'), width: 155),
              ]),
              if (c.recurring)
                Text(
                  t(
                    'Ce jour de la semaine pendant toute l’année scolaire, hors fermetures.',
                    'This weekday throughout the school year, excluding closures.',
                  ),
                ),
              if (!c.inYear)
                Text(
                  t(
                    'Choisissez une date dans l’année scolaire.',
                    'Choose a date within the school year.',
                  ),
                )
              else if (c.blocked)
                Text(
                  t('Jour non scolaire.', 'The school is closed on this date.'),
                )
              else if (c.quiz && c.period == null)
                Text(t('Date hors période.', 'Date outside the selected term.'))
              else if (c.start == null ||
                  c.end == null ||
                  !c.start!.isBefore(c.end!))
                Text(
                  t(
                    'Saisissez deux heures valides dans l’ordre.',
                    'Enter valid start and end times in order.',
                  ),
                )
              else if (c.conflict)
                Text(
                  t(
                    'Une autre séance occupe déjà ce créneau.',
                    'Another session overlaps this time.',
                  ),
                ),
            ],
            if (c.unavailable)
              Text(
                t(
                  'Une indisponibilité de l’enseignant chevauche ce créneau.',
                  'The assigned teacher is unavailable for this slot.',
                ),
              ),
            if (c.issue case final problem?)
              Semantics(
                liveRegion: true,
                child: Text(switch (problem) {
                  ScheduleIssue.denied => t('Accès refusé.', 'Access denied.'),
                  ScheduleIssue.history => t(
                    'Les inscriptions empêchent cette modification.',
                    'Enrollment history prevents this change.',
                  ),
                  ScheduleIssue.conflict => t(
                    'Conflit de planning. Changez de créneau.',
                    'Schedule conflict. Choose another slot.',
                  ),
                  ScheduleIssue.unavailable => t(
                    'Enseignant indisponible.',
                    'Teacher unavailable.',
                  ),
                  ScheduleIssue.stale => t(
                    'Fermez puis actualisez avant de réessayer.',
                    'Close and refresh before retrying.',
                  ),
                  _ => t(
                    'Échec de l’enregistrement. Réessayez.',
                    'Could not save. Please retry.',
                  ),
                }, style: TextStyle(color: context.colors.error)),
              ),
            if (c.busy) const LinearProgressIndicator(),
            DeskGroup([
              TextButton(
                onPressed: c.busy ? null : c.dismiss,
                child: Text(
                  c.cancel
                      ? t('Conserver', 'Keep lesson')
                      : t('Annuler', 'Cancel'),
                ),
              ),
              FilledButton(
                onPressed: c.ready ? c.save : null,
                style: c.cancel
                    ? FilledButton.styleFrom(
                        backgroundColor: context.colors.error,
                      )
                    : null,
                child: Text(c.edit ? t('Enregistrer', 'Save') : action),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

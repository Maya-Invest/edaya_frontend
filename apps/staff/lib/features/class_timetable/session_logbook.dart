import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/features/class_teaching/teaching_logbook.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'class_timetable_controller.dart';
import 'session_logbook_controller.dart';
import 'timetable.dart';

Widget _status(BuildContext context, EntryStatus status) {
  final t = context.t;
  return Semantics(
    liveRegion: true,
    child: Text(switch (status) {
      EntryStatus.failed => t(
        'Échec de la demande. Réessayez.',
        'Could not save. Try again.',
      ),
      EntryStatus.saved => t('Cahier enregistré.', 'Lesson notes saved.'),
      EntryStatus.requested => t(
        'Correction soumise.',
        'Correction submitted.',
      ),
      EntryStatus.validated => t('Cahier validé.', 'Logbook validated.'),
      EntryStatus.conflict => t(
        'Les notes ont changé. Fermez puis rouvrez le formulaire.',
        'Notes have changed. Close and reopen the editor.',
      ),
      EntryStatus.denied => t('Accès refusé.', 'Access denied.'),
    }),
  );
}

class SessionLogbook extends LScopedView<SessionLogbookController> {
  const SessionLogbook(this.event, {super.key});
  final TimetableEvent event;
  @override
  List<Object?> get args => [event];
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<SessionLogbookController>(
        () => SessionLogbookController(
          scope.find<ClassTimetableController>(),
          event,
        ),
      );
  @override
  Widget buildView(BuildContext context, SessionLogbookController controller) {
    final c = controller, t = context.t;
    if (!c.canLoad) {
      return Text(t('Séance indisponible.', 'Lesson unavailable.'));
    }
    return result(context, c, (data) {
      return DeskPanel(
        children: [
          if (c.editing)
            StaffDialog(
              onDismiss: c.close,
              scroll: true,
              child: const _Editor(),
            ),
          ...lessonContents(context, data.lesson),
          if (c.status case final status?) _status(context, status),
          if (c.busy) const LinearProgressIndicator(),
          if (c.confirming)
            StaffDialog(
              scroll: true,
              onDismiss: () => c.confirm(false),
              child: DeskPanel(
                children: [
                  Text(
                    t(
                      'Les modifications suivantes nécessiteront une demande de correction.',
                      'Further changes will require a correction request.',
                    ),
                  ),
                  DeskGroup([
                    TextButton(
                      onPressed: c.busy ? null : () => c.confirm(false),
                      child: Text(t('Annuler', 'Cancel')),
                    ),
                    FilledButton(
                      onPressed: c.busy ? null : c.lock,
                      child: Text(t('Confirmer', 'Confirm')),
                    ),
                  ]),
                ],
              ),
            ),
          DeskGroup([
            if (c.manage)
              FilledButton(
                onPressed: c.busy ? null : c.edit,
                child: Text(t('Modifier les notes', 'Edit notes')),
              ),
            if (c.validate)
              OutlinedButton(
                onPressed: c.busy ? null : () => c.confirm(true),
                child: Text(t('Valider le cahier', 'Validate logbook')),
              ),
          ]),
        ],
      );
    });
  }
}

class _Editor extends LScopedView<LogbookEditorController> {
  const _Editor();
  @override
  void onConfigureScope(LevitScope scope) => scope.put<LogbookEditorController>(
    () => LogbookEditorController(scope.find<SessionLogbookController>()),
  );
  @override
  Widget buildView(BuildContext context, LogbookEditorController controller) {
    final c = controller, t = context.t;
    return DeskPanel(
      children: [
        result(context, c, (_) {
          if (c.other) {
            return Text(
              t(
                'Une autre personne a soumis une correction en attente.',
                'Another author has a pending correction.',
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.related,
            children: [
              TextField(
                controller: c.contentField,
                onChanged: c.content,
                enabled: !c.busy,
                minLines: 3,
                maxLines: 8,
                decoration: InputDecoration(
                  labelText: t('Contenu de la séance', 'Lesson notes'),
                ),
              ),
              if (c.locked)
                TextField(
                  controller: c.reasonField,
                  onChanged: c.reason,
                  enabled: !c.busy,
                  minLines: 2,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: t(
                      'Motif de correction',
                      'Reason for correction',
                    ),
                  ),
                ),
              for (final entry in c.book.data!.chapters.entries) ...[
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: c.included(entry.key),
                  onChanged: c.busy
                      ? null
                      : (v) => c.include(entry.key, v == true),
                  title: Text(entry.value),
                ),
                if (c.included(entry.key)) ...[
                  SwitchListTile(
                    title: Text(t('Chapitre terminé', 'Chapter completed')),
                    value: c.finished(entry.key),
                    onChanged: c.busy
                        ? null
                        : (v) => c.change(entry.key, done: v),
                  ),
                  TextField(
                    controller: c.notes[entry.key],
                    enabled: !c.busy,
                    onChanged: (v) => c.change(entry.key, text: v),
                    decoration: InputDecoration(
                      labelText: t('Notes du chapitre', 'Chapter notes'),
                    ),
                  ),
                ],
              ],
            ],
          );
        }),
        if (c.status case final status?) _status(context, status),
        if (c.busy) const LinearProgressIndicator(),
        DeskGroup([
          TextButton(
            onPressed: c.busy ? null : c.close,
            child: Text(t('Annuler', 'Cancel')),
          ),
          if (c.data != null && !c.other)
            FilledButton(
              onPressed: c.ready ? c.save : null,
              child: Text(
                c.locked
                    ? t('Soumettre la correction', 'Submit correction')
                    : t('Enregistrer', 'Save'),
              ),
            ),
        ]),
      ],
    );
  }
}

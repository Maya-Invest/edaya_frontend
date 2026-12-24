import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'attendance_writer.dart';
import 'register_controller.dart';

extension AttendanceLabels on StaffLabels {
  String mark(String? status) => switch (status) {
    'present' => t('Présent', 'Present'),
    'late' => t('Retard', 'Late'),
    'absent' => t('Absent', 'Absent'),
    'excused' => t('Justifié', 'Excused'),
    'rejected' => t('Refusé', 'Rejected'),
    'pending' => t('En attente', 'Pending'),
    _ => t('Non renseigné', 'Unmarked'),
  };
}

class AttendanceRegister extends LScopedView<RegisterController> {
  const AttendanceRegister(
    this.occurrence, {
    super.key,
    this.creating = false,
    required this.writable,
    required this.writer,
    this.onSaved,
  });
  final Occurrence occurrence;
  final AttendanceWriter writer;
  final bool creating, writable;
  final void Function(Occurrence)? onSaved;
  @override
  void onConfigureScope(LevitScope scope) => scope.put<RegisterController>(
    () => RegisterController(
      scope.find<AppShellController>(),
      occurrence,
      writer: writer,
      creating: creating,
      writable: writable,
      onSaved: onSaved,
    ),
  );
  @override
  Widget buildView(BuildContext context, RegisterController controller) {
    final c = controller, t = context.t, language = context.labels.language;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        if (creating)
          DeskGroup([
            SizedBox(
              width: 190,
              child: TextField(
                controller: c.date,
                enabled: !c.busy,
                onSubmitted: (_) => c.updateDate(language),
                decoration: InputDecoration(
                  labelText: 'Date',
                  hintText: t('JJ/MM/AAAA', 'YYYY-MM-DD'),
                ),
              ),
            ),
            OutlinedButton(
              onPressed: c.busy ? null : () => c.updateDate(language),
              child: Text(t('Charger la journée', 'Load day')),
            ),
          ]),
        if (!c.single && c.error != null) _RegisterError(c.error!),
        result(context, c, (call) {
          if (creating && call.submitted) {
            return DeskEmpty(
              t(
                'Appel déjà enregistré pour cette journée.',
                'Attendance already submitted for this day.',
              ),
            );
          }
          if (call.students.isEmpty) {
            return DeskEmpty(
              t(
                'Aucun élève inscrit pour cet appel.',
                'No students enrolled for this call.',
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.inset,
            children: [
              LWatch(() {
                final draft = c.draft;
                return DeskCollectionToolbar(
                  summary: t(
                    '${draft.length} sur ${call.students.length} pointés',
                    '${draft.length} of ${call.students.length} marked',
                  ),
                  primary: c.canRecord && c.perLesson && !c.single && !c.bulk
                      ? OutlinedButton(
                          onPressed: c.busy ? null : c.openBulk,
                          child: Text(t('Faire l’appel', 'Take attendance')),
                        )
                      : c.canRecord &&
                            !c.complete &&
                            !c.single &&
                            (!c.perLesson || c.bulk)
                      ? OutlinedButton.icon(
                          icon: const Icon(Icons.done_all, size: Desk.icon),
                          onPressed: c.busy ? null : c.present,
                          label: Text(
                            t('Autres présents', 'Mark remaining present'),
                          ),
                        )
                      : null,
                );
              }),
              if (c.busy) const LinearProgressIndicator(),
              for (final row in call.students)
                _RegisterRow(
                  row,
                  call.official[row['id']],
                  key: ValueKey(row['id']),
                ),
              if (c.canRecord && !c.single && (!c.perLesson || c.bulk))
                DeskGroup([
                  const _Save(),
                  if (c.bulk)
                    TextButton(
                      onPressed: c.busy ? null : () => c.action(),
                      child: Text(t('Fermer', 'Close')),
                    ),
                  TextButton(
                    onPressed: c.busy ? null : c.reset,
                    child: Text(t('Réinitialiser', 'Reset')),
                  ),
                ]),
            ],
          );
        }),
      ],
    );
  }
}

class _RegisterError extends StatelessWidget {
  const _RegisterError(this.error);
  final String error;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Text(switch (error) {
      'date' => t(
        'Saisissez une date valide, au plus tard aujourd’hui.',
        'Enter a valid date no later than today.',
      ),
      'conflict' => t(
        'L’appel ou les inscriptions ont changé. Rechargez la journée.',
        'Attendance or enrollment changed. Reload the day.',
      ),
      _ => t(
        'Échec de l’enregistrement. Réessayez.',
        'Save failed. Try again.',
      ),
    }, style: TextStyle(color: context.colors.error));
  }
}

class _Save extends LView<RegisterController> {
  const _Save();
  @override
  Widget buildView(BuildContext context, RegisterController c) => FilledButton(
    onPressed: c.canSave ? () => c.save(context.labels.language) : null,
    child: Text(
      c.complete || c.submitted || c.creating || c.bulk
          ? context.t('Enregistrer', 'Save')
          : context.t('Enregistrer le brouillon', 'Save draft'),
    ),
  );
}

class _RegisterRow extends LView<RegisterController> {
  const _RegisterRow(this.student, this.record, {super.key});
  final Json student;
  final Json? record;
  @override
  Widget buildView(BuildContext context, RegisterController c) {
    final t = context.t, label = context.labels.mark;
    final String id = student['id'];
    final status = c.statusFor(id);
    final String? markId = record?['id'];
    final show =
        c.creating ||
        c.editing(id) ||
        c.bulk ||
        !c.perLesson && !c.submitted && !c.single;
    final reviewing = c.reviewing(markId);
    final overlay = c.editing(id) || reviewing && markId != null;
    final choices = DeskGroup([
      if (show && c.canRecord)
        for (final key in marks)
          ChoiceChip(
            label: Text(label(key)),
            selected: status == key,
            onSelected: c.busy ? null : (_) => c.mark(id, key),
          )
      else ...[
        Text(label(status)),
        if (c.canRecord && !c.single)
          TextButton(
            onPressed: c.busy ? null : () => c.edit(id),
            child: Text(t('Modifier', 'Edit')),
          ),
      ],
      if (c.editing(id)) ...[
        const _Save(),
        TextButton(
          onPressed: c.busy ? null : () => c.action(),
          child: Text(t('Fermer', 'Close')),
        ),
      ],
      if (markId != null && !c.single && !c.bulk)
        TextButton(
          onPressed: c.busy
              ? null
              : () => reviewing
                    ? c.action()
                    : c.action('attendance-review', markId),
          child: Text(
            reviewing
                ? t('Fermer', 'Close')
                : t('Justificatif', 'Justification'),
          ),
        ),
    ]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.related,
      children: [
        const Divider(height: 1),
        if (overlay)
          StaffDialog(
            scroll: true,
            onDismiss: () => c.action(),
            child: DeskPanel(
              children: [
                Text(name(student), style: context.type.titleSmall),
                if (c.editing(id) && c.error != null) _RegisterError(c.error!),
                choices,
                if (reviewing && markId != null)
                  _Review(markId, id, key: ValueKey(markId)),
              ],
            ),
          ),
        LayoutBuilder(
          builder: (context, box) {
            final controls = overlay ? Text(label(status)) : choices;
            final title = Text(name(student), style: context.type.titleSmall);
            return box.maxWidth < 660
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: Desk.related,
                    children: [title, controls],
                  )
                : Row(
                    children: [
                      Expanded(flex: 2, child: title),
                      Expanded(flex: 3, child: controls),
                    ],
                  );
          },
        ),
      ],
    );
  }
}

class _Review extends LScopedView<AttendanceReviewController> {
  const _Review(this.id, this.student, {super.key});
  final String id, student;
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<AttendanceReviewController>(
        () => AttendanceReviewController(
          scope.find<RegisterController>(),
          id,
          student,
        ),
      );
  @override
  Widget buildView(BuildContext context, AttendanceReviewController c) {
    final t = context.t;
    return result(
      context,
      c,
      (r) => DeskPanel(
        children: [
          Text(
            context.labels.mark(r['justificationStatus']),
            style: context.type.titleSmall,
          ),
          if (r['justifiedAt'] != null)
            Text('${r['justifiedAt']} · ${r['justifiedByStaffId'] ?? ''}'),
          if (r['correctedAt'] != null)
            Text(
              '${t('Correction', 'Correction')} · ${r['correctedAt']} · ${r['correctedByStaffId'] ?? ''}',
            ),
          if (c.canDecide) ...[
            DeskGroup([
              for (final key in ['excused', 'rejected'])
                ChoiceChip(
                  selected: c.decision == key,
                  label: Text(context.labels.mark(key)),
                  onSelected: c.busy ? null : (_) => c.decide(key),
                ),
            ]),
            TextField(
              controller: c.reason,
              enabled: !c.busy,
              decoration: InputDecoration(
                labelText: t('Motif', 'Reason'),
                errorText: c.empty
                    ? t('Motif obligatoire', 'Reason required')
                    : null,
              ),
            ),
            TextField(
              controller: c.notes,
              enabled: !c.busy,
              decoration: const InputDecoration(labelText: 'Notes'),
            ),
            if (c.failed)
              Text(
                t(
                  'Échec de la validation. Réessayez.',
                  'Review failed. Try again.',
                ),
              ),
            FilledButton(
              onPressed: c.busy ? null : c.save,
              child: Text(t('Valider', 'Confirm')),
            ),
          ] else ...[
            if (r['reason'] != null) Text(r['reason']),
            if (r['notes'] != null) Text(r['notes']),
          ],
        ],
      ),
    );
  }
}

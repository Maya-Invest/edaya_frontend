import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'teachers_controller.dart';
import 'teacher_annual.dart';
import 'teacher_assignments.dart';
import 'teacher_availability.dart';
import 'teacher_documents.dart';
import 'teacher_timetable.dart';
import '../assessments/assessments_page.dart';
import '../family_feedback/teacher_feedback.dart';
import 'teacher_quick_login.dart';
import 'package:edaya_staff/common/widgets/status_badge.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/profile/account_invitations.dart';
import 'package:edaya_staff/common/profile/person_portrait.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'teacher_fields.dart';
import 'teacher_editor.dart';
import 'teacher_profile_controller.dart';

class TeacherProfilePage extends LScopedView<TeacherProfileController> {
  const TeacherProfilePage(this.id, {super.key});
  final String id;
  @override
  List<Object?> get args => [id];
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<TeacherProfileController>(
        () => TeacherProfileController(scope.find<TeachersController>(), id),
      );
  @override
  Widget buildView(BuildContext context, TeacherProfileController controller) {
    final c = controller;
    final t = context.t;
    final label = context.labels.teacherField;

    Widget? editor;
    if (c.data != null) {
      if (c.action == 'edit-profile' || c.action == 'delete') {
        editor = TeacherEditor(profile: c, deleting: c.action == 'delete');
      }
    }
    return StaffLayers(
      dialog: editor,
      wide: c.action == 'edit-profile',
      onCancel: c.dismiss,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): c.action != null
              ? c.dismiss
              : c.close,
        },
        child: FocusScope(
          autofocus: true,
          child: StaffScrollPage(
            key: ValueKey(id),
            child: DeskPage(
              reading: true,
              title: c.displayName.isEmpty
                  ? t('Enseignant', 'Teacher')
                  : c.displayName,
              primary: DeskGroup([
                if (c.hasOrigin) BackButton(onPressed: c.back),
                if (c.manage &&
                    c.permitted &&
                    c.data != null &&
                    c.action == null)
                  OutlinedButton(
                    onPressed: c.busy
                        ? null
                        : () => c.openAction('edit-profile'),
                    child: Text(t('Modifier', 'Edit')),
                  ),
                IconButton(
                  focusNode: c.closeFocus,
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  onPressed: c.close,
                  icon: const Icon(Icons.close),
                ),
              ]),
              body: result(
                context,
                c,
                (row) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: Desk.inset,
                  children: [
                    if (c.tabs.length > 1)
                      Wrap(
                        spacing: Desk.related,
                        runSpacing: Desk.micro,
                        children: [
                          for (final key in c.tabs)
                            ChoiceChip(
                              label: Text(label(key)),
                              selected: c.tab == key,
                              showCheckmark: false,
                              onSelected: (_) => c.choose(key),
                            ),
                        ],
                      ),
                    KeyedSubtree(
                      key: ValueKey((c.tab, c.action, c.target)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: Desk.inset,
                        children: [
                          if (!c.permitted)
                            Text(t('Accès refusé', 'Access denied'))
                          else if (c.tab == 'assignments')
                            const TeacherAssignments()
                          else if (c.tab == 'availability')
                            const TeacherAvailability()
                          else if (c.tab == 'evaluations')
                            const TeacherAssessments()
                          else if (c.tab == 'family-feedback')
                            const TeacherFeedback()
                          else if (c.tab == 'timetable')
                            const TeacherTimetable()
                          else if (c.tab == 'documents')
                            const TeacherDocuments()
                          else if (c.tab == 'profile') ...[
                            if (c.action == null) ...[
                              DeskGroup([
                                PersonPortrait(
                                  kind: 'teacher',
                                  person: row,
                                  permission: c.manage ? 'STAFF_MANAGE' : '',
                                  onSaved: c.photoSaved,
                                ),
                                statusBadge(context, row),
                                if (c.manage)
                                  TextButton(
                                    onPressed: c.busy ? null : c.toggleStatus,
                                    child: Text(
                                      row['isActive'] == true
                                          ? t('Désactiver', 'Deactivate')
                                          : t('Activer', 'Activate'),
                                    ),
                                  ),
                              ]),
                              if (c.failed)
                                Text(
                                  t(
                                    'Statut inchangé. Réessayez.',
                                    'Status unchanged. Try again.',
                                  ),
                                  style: TextStyle(color: context.colors.error),
                                ),
                              if (c.assignments != null)
                                Text(
                                  '${label('assignments')} · ${c.assignments}',
                                ),
                              _Facts(row),
                            ],
                            if (c.work.yearId != null) TeacherAnnual(c.action),
                            if (c.action == null) ...[
                              if (c.unsent)
                                Text(
                                  t(
                                    'Fiche créée. Vérifiez les invitations avant de renvoyer le courriel.',
                                    'Teacher added. Check invitation history before resending the email.',
                                  ),
                                  style: TextStyle(color: context.colors.error),
                                ),
                              AccountInvitations(kind: 'teacher', person: row),
                              if (c.quickLogin) const TeacherQuickLogin(),
                              if (c.manage) ...[
                                const Divider(),
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: TextButton.icon(
                                    style: TextButton.styleFrom(
                                      foregroundColor: context.colors.error,
                                    ),
                                    onPressed: c.busy
                                        ? null
                                        : () => c.openAction('delete'),
                                    icon: const Icon(Icons.delete_outline),
                                    label: Text(
                                      t(
                                        'Supprimer cet enseignant',
                                        'Delete teacher',
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Facts extends LView<TeacherProfileController> {
  const _Facts(this.row);
  final Json row;
  @override
  Widget buildView(BuildContext context, TeacherProfileController controller) {
    final details = controller.details(row, context.labels);
    return SelectionArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.related,
        children: [
          for (final e in details.visible.entries)
            Wrap(
              spacing: Desk.inset,
              runSpacing: Desk.micro,
              children: [
                SizedBox(
                  width: 180,
                  child: Text(
                    e.key,
                    style: context.type.bodyMedium?.copyWith(
                      color: context.colors.onSurfaceVariant,
                    ),
                  ),
                ),
                Text(e.value),
              ],
            ),
          if (row['sourceFullName'] != null &&
              row['sourceFullName'] != controller.displayName)
            Text(
              '${context.labels.teacherField('sourceFullName')} · ${row['sourceFullName']}',
            ),
          if (details.missing.isNotEmpty)
            Text(
              '${context.t('Non renseigné', 'Not provided')} · ${details.missing.join(', ')}',
              style: context.type.bodySmall,
            ),
          const Divider(),
        ],
      ),
    );
  }
}

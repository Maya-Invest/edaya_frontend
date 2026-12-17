import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/directory/directory_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/profile/contacts_controller.dart';
import 'package:edaya_staff/common/profile/person_portrait.dart';
import 'package:edaya_staff/common/profile/profile_controller.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/common/widgets/status_badge.dart';
import 'package:edaya_staff/features/guardians/guardian_fields.dart';
import 'package:edaya_staff/features/incidents/incidents_page.dart';
import 'package:edaya_staff/features/attendance/student_attendance.dart';
import 'package:edaya_staff/features/students/grades/student_grades.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../student_fields.dart';
import '../../report_cards/class_reports_page.dart';
import 'student_profile_controller.dart';
import 'student_editor.dart';
import '../documents/student_documents.dart';
import '../finances/student_finances.dart';
import 'annual_profile.dart';
import '../subject_selection_page.dart';

class StudentProfilePage extends LScopedView<StudentProfileController> {
  const StudentProfilePage(this.id, {super.key});
  final String id;
  @override
  List<Object?> get args => [id];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<StudentProfileController>(
      () => StudentProfileController(scope.find<DirectoryController>(), id),
    );
    scope.bindExisting<ProfileController, StudentProfileController>();
  }

  @override
  Widget buildView(BuildContext context, StudentProfileController controller) {
    final c = controller, t = context.t;
    final mode = c.action;
    final action = context.labels.studentAction;
    final student = c.data;
    final menus = [
      if (c.can('STUDENT_MANAGE')) ...[
        'edit-profile',
        'correct-identifier',
        'change-status',
      ],
      if (c.can('ENROLLMENT_MANAGE') && c.can('ENROLLMENT_READ'))
        'change-class',
      if (c.can('ENROLLMENT_READ')) 'placement-history',
    ];
    Widget body(Json row) {
      final details = c.details(row, context.labels);
      final facts = {
        ...details.visible,
        for (final key in ['sourceFullName', 'gender', 'enrollmentDate'])
          if (row[key] != null && row[key] != '')
            context.labels.studentField(key): context.labels.studentValue(
              row,
              key,
            ),
      };
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.group,
        children: [
          DeskPanel(
            variant: DeskPanelVariant.summary,
            children: [
              DeskGroup([
                PersonPortrait(
                  kind: 'student',
                  person: row,
                  permission: 'STUDENT_MANAGE',
                  onSaved: c.photoSaved,
                ),
                if (lifeCycle(row) != null) statusBadge(context, row),
              ]),
              DeskGroup([
                ChoiceChip(
                  label: Text(t('Profil', 'Profile')),
                  selected: c.currentTab == 'profile',
                  onSelected: (_) => c.tab('profile'),
                ),
                ChoiceChip(
                  label: Text(t('Inscription', 'Enrollment')),
                  selected: c.enrollments,
                  onSelected: (_) => c.tab('enrollments'),
                ),
                if (c.canReadAttendance)
                  ChoiceChip(
                    label: Text(t('Assiduité', 'Attendance')),
                    selected: c.attendance,
                    onSelected: (_) => c.tab('attendance'),
                  ),
                if (c.can('REPORT_CARD_READ'))
                  ChoiceChip(
                    label: Text(t('Bulletin', 'Report card')),
                    selected: c.currentTab == 'report-card',
                    onSelected: (_) => c.tab('report-card'),
                  ),
                if (c.canReadGrades)
                  ChoiceChip(
                    label: Text(t('Notes', 'Grades')),
                    selected: c.grades,
                    onSelected: (_) => c.tab('grades'),
                  ),
                if (c.can('DISCIPLINE_READ'))
                  ChoiceChip(
                    label: const Text('Incidents'),
                    selected: c.incidents,
                    onSelected: (_) => c.tab('incidents'),
                  ),
                if (c.canReadFinances)
                  ChoiceChip(
                    label: const Text('Finances'),
                    selected: c.finances,
                    onSelected: (_) => c.tab('finances'),
                  ),
                ChoiceChip(
                  label: const Text('Documents'),
                  selected: c.documents,
                  onSelected: (_) => c.tab('documents'),
                ),
              ]),
            ],
          ),
          if (mode == 'placement-history') ...[
            const _Section(StudentSection.history),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: c.close,
                child: Text(t('Retour', 'Back')),
              ),
            ),
          ] else if (c.attendance) ...[
            if (c.canReadAttendance)
              const StudentAttendance()
            else
              Text(t('Accès refusé', 'Access denied')),
          ] else if (c.currentTab == 'report-card') ...[
            if (c.can('REPORT_CARD_READ'))
              const ReportPage.student()
            else
              Text(t('Accès refusé', 'Access denied')),
          ] else if (c.grades) ...[
            if (c.canReadGrades)
              const StudentGrades()
            else
              Text(t('Accès refusé', 'Access denied')),
          ] else if (c.incidents) ...[
            if (c.can('DISCIPLINE_READ'))
              const IncidentsPage.student()
            else
              Text(t('Accès refusé', 'Access denied')),
          ] else if (c.finances) ...[
            if (!c.canReadFinances)
              Text(t('Accès refusé', 'Access denied'))
            else if (c.work.yearId == null)
              Text(
                t('Sélectionnez une année scolaire.', 'Select a school year.'),
              )
            else
              StudentFinances(
                key: ValueKey((id, c.work.yearId, row['classId'])),
              ),
          ] else if (c.documents) ...[
            if (c.work.yearId == null)
              Text(
                t('Sélectionnez une année scolaire.', 'Select a school year.'),
              )
            else
              StudentDocuments(key: ValueKey((id, mode, c.target))),
          ] else if (c.enrollments) ...[
            if (c.work.yearId != null) ...[
              StudentAnnualProfile(key: ValueKey(mode)),
              if (c.can('ENROLLMENT_READ') && !c.editingAnnual)
                const StudentParticipation(),
            ] else
              Text(
                t('Sélectionnez une année scolaire.', 'Select a school year.'),
              ),
            if (c.can('ENROLLMENT_READ') && !c.editingAnnual)
              const _Section(StudentSection.history),
          ] else ...[
            if (facts.isNotEmpty)
              DeskSection(
                title: t('Identité', 'Identity'),
                children: [_Facts(facts)],
              ),
            if (c.showContacts) const _Guardians(),
            if (c.can('STUDENT_HEALTH_READ'))
              const _Section(StudentSection.health),
            if (c.can('STUDENT_NOTE_READ'))
              const _Section(StudentSection.notes),
            if (c.can('STUDENT_MANAGE')) const _Section(StudentSection.photo),
          ],
        ],
      );
    }

    final editing =
        mode != null &&
        !const {
          'add-incident',
          'add-absence',
          'placement-history',
          'report-comments',
          'homeroom-comment',
        }.contains(mode) &&
        !c.editingAnnual &&
        !c.editingDocument;
    return StaffLayers(
      dialog: mode == 'subject-selection'
          ? SubjectSelectionPage(profile: c, key: ValueKey(c.target))
          : editing
          ? StudentEditor(mode, key: ValueKey((mode, c.target)))
          : null,
      wide: mode == 'edit-profile',
      assistant: mode == 'subject-selection',
      onCancel: c.close,
      child: CallbackShortcuts(
        bindings: {const SingleActivator(LogicalKeyboardKey.escape): c.close},
        child: FocusScope(
          autofocus: true,
          child: DeskWorkspace(
            child: StaffScrollPage(
              key: ValueKey(id),
              child: DeskPage(
                title: student == null
                    ? t('Fiche élève', 'Student profile')
                    : name(student),
                primary: DeskGroup([
                  if (menus.isNotEmpty)
                    PopupMenuButton<String>(
                      tooltip: t('Actions du profil', 'Profile actions'),
                      onSelected: c.open,
                      itemBuilder: (_) => [
                        for (final key in menus)
                          PopupMenuItem(value: key, child: Text(action(key))),
                      ],
                    ),
                  IconButton(
                    focusNode: c.closeFocus,
                    tooltip: MaterialLocalizations.of(
                      context,
                    ).closeButtonTooltip,
                    icon: const Icon(Icons.close),
                    onPressed: c.close,
                  ),
                ]),
                body: result(context, c, body),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Guardians extends LScopedView<ContactsController> {
  const _Guardians();
  @override
  void onConfigureScope(LevitScope scope) => scope.put<ContactsController>(
    () => ContactsController(scope.find<StudentProfileController>()),
  );
  @override
  Widget buildView(BuildContext context, ContactsController controller) {
    final c = controller, profile = c.profile as StudentProfileController;
    final t = context.t, labels = context.labels;
    final manage = profile.can('PARENT_MANAGE');
    return DeskPanel(
      children: [
        DeskCollectionToolbar(
          heading: t('Responsables', 'Guardians'),
          summary: c.data == null ? null : labels.resultCount(c.data!.length),
          primary: manage
              ? OutlinedButton(
                  onPressed: () => profile.open('link-guardian'),
                  child: Text(labels.studentAction('link-guardian')),
                )
              : null,
        ),
        result(
          context,
          c,
          (people) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (people.isEmpty)
                Text(t('Aucun responsable lié', 'No linked guardians')),
              for (final person in people) ...[
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(name(person)),
                  subtitle: Text(
                    [
                      labels.guardianField(
                        person['relationshipLink']['relationship'] ?? 'parent',
                      ),
                      if (person['phone'] != null) person['phone'],
                      if (person['email'] != null) person['email'],
                    ].join(' · '),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  focusNode: profile.linkFocus(person['id']),
                  onTap: () => c.openGuardian(person),
                ),
                if (manage)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => profile.open(
                        'guardian-relationship',
                        target: person['id'],
                      ),
                      child: Text(
                        labels.studentAction('guardian-relationship'),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Section extends LScopedView<StudentSectionController> {
  const _Section(this.kind);
  final StudentSection kind;
  @override
  List<Object?> get args => [kind];
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<StudentSectionController>(
        () => StudentSectionController(
          scope.find<StudentProfileController>(),
          kind,
        ),
      );
  @override
  Widget buildView(BuildContext context, StudentSectionController controller) {
    final c = controller, p = c.profile;
    final t = context.t,
        labels = context.labels,
        action = context.labels.studentAction;
    final noteAccess = p.can('STUDENT_NOTE_MANAGE');
    Widget button(String key, [String? target]) => TextButton(
      onPressed: () => p.open(key, target: target),
      child: Text(action(key)),
    );
    return result(
      context,
      c,
      (items) => switch (kind) {
        StudentSection.photo =>
          items.isEmpty
              ? const SizedBox.shrink()
              : DeskPanel(
                  children: [
                    DeskGroup([
                      Text(t('Photo en attente', 'Pending photo')),
                      button('review-photo', items.first['id']),
                    ]),
                  ],
                ),
        StudentSection.health => DeskPanel(
          children: [
            DeskGroup([
              Text(t('Santé', 'Health'), style: context.type.titleLarge),
              if (p.can('STUDENT_HEALTH_UPDATE')) button('edit-health'),
            ]),
            if (items.isEmpty ||
                studentHealthFields.every((k) => items.first[k] == null))
              Text(t('Aucune information de santé.', 'No health information.'))
            else
              _Facts({
                for (final key in studentHealthFields)
                  if (items.first[key] != null)
                    labels.studentField(key): labels.studentValue(
                      items.first,
                      key,
                    ),
              }),
          ],
        ),
        StudentSection.notes => DeskPanel(
          children: [
            DeskCollectionToolbar(
              heading: t('Notes pédagogiques', 'Teaching notes'),
              summary: context.labels.resultCount(items.length),
              primary: noteAccess ? button('note') : null,
            ),
            if (items.isEmpty) Text(t('Aucune note.', 'No notes.')),
            for (final n in items) ...[
              const Divider(height: 1),
              DeskGroup([
                Text(
                  n['title'] ?? action(n['category']),
                  style: context.type.titleSmall,
                ),
                if (noteAccess) button('edit-note', n['id']),
              ]),
              Text(
                [
                  if (n['authorName'] != null) n['authorName'],
                  if (n['createdAt'] != null)
                    n['createdAt'].toString().split('T').first,
                  if (n['title'] != null) action(n['category']),
                  action(n['visibility'] ?? 'staff'),
                ].join(' · '),
                style: context.type.bodySmall,
              ),
              Text(n['body']),
            ],
          ],
        ),
        StudentSection.history => DeskPanel(
          children: [
            DeskCollectionToolbar(
              heading: action('placement-history'),
              summary: context.labels.resultCount(items.length),
            ),
            if (items.isEmpty) Text(t('Aucune affectation', 'No placements')),
            for (final item in items)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  [
                    item['className'] ?? '—',
                    item['yearName'] ?? '—',
                  ].join(' · '),
                ),
                subtitle: Text(
                  [
                    if (item['createdAt'] != null)
                      item['createdAt'].toString().split('T').first,
                    switch (item['status']) {
                      'transferred' => t('Transféré', 'Transferred'),
                      'withdrawn' => t('Retiré', 'Withdrawn'),
                      _ => context.status(item['status']),
                    },
                  ].join(' · '),
                ),
              ),
          ],
        ),
      },
    );
  }
}

class _Facts extends LView<StudentProfileController> {
  const _Facts(this.facts);
  final Map<String, String> facts;
  @override
  Widget buildView(BuildContext context, StudentProfileController controller) =>
      SelectionArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final count = box.maxWidth >= 860
                ? 3
                : box.maxWidth >= 520
                ? 2
                : 1;
            return Wrap(
              spacing: Desk.group,
              runSpacing: Desk.group,
              children: [
                for (final pair in facts.entries)
                  SizedBox(
                    width: (box.maxWidth - (count - 1) * Desk.group) / count,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          pair.key,
                          style: context.type.bodySmall?.copyWith(
                            color: context.colors.onSurfaceVariant,
                          ),
                        ),
                        Text(pair.value),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      );
}

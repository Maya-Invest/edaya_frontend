import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/profile/person_portrait.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/features/guardians/guardian_fields.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../student_fields.dart';
import 'student_profile_controller.dart';
import 'student_editor_controller.dart';

extension StudentActionLabels on StaffLabels {
  String studentAction(String key) => switch (key) {
    'edit-profile' => t('Modifier le profil', 'Edit profile'),
    'correct-identifier' => t('Corriger le matricule', 'Correct identifier'),
    'change-status' => t('Changer le statut', 'Change status'),
    'change-class' => t('Changer de classe', 'Change class'),
    'placement-history' => t(
      'Historique des affectations',
      'Placement history',
    ),
    'link-guardian' => t('Lier un responsable', 'Link guardian'),
    'guardian-relationship' => t('Modifier le lien', 'Edit relationship'),
    'edit-health' => t(
      'Modifier les informations de santé',
      'Edit health information',
    ),
    'note' => t('Ajouter une note', 'Add note'),
    'edit-note' => t('Modifier la note', 'Edit note'),
    'review-photo' => t('Examiner la photo', 'Review photo'),
    'work' => t('Travail', 'Work'),
    'behavior' => t('Comportement', 'Behavior'),
    'progress' => t('Progrès', 'Progress'),
    'encouragement' => t('Encouragement', 'Encouragement'),
    'staff' => t('Personnel', 'Staff'),
    'admin_only' => t('Administration', 'Administration'),
    'guardian_visible' => t(
      'Visible par les responsables',
      'Visible to guardians',
    ),
    _ => key,
  };
}

class StudentEditor extends LScopedView<StudentEditorController> {
  const StudentEditor(this.mode, {super.key});
  final String mode;
  @override
  List<Object?> get args => [mode];
  @override
  void onConfigureScope(LevitScope scope) => scope.put<StudentEditorController>(
    () => StudentEditorController(scope.find<StudentProfileController>(), mode),
  );
  @override
  Widget buildView(BuildContext context, StudentEditorController controller) {
    final c = controller, t = context.t, labels = context.labels;
    final action = labels.studentAction;
    Widget field(
      String key, {
      String? label,
      int lines = 1,
      bool date = false,
    }) => TextField(
      controller: c.fields[key],
      onChanged: (_) => c.changed(),
      readOnly: c.busy,
      minLines: lines,
      maxLines: lines == 1 ? 1 : 8,
      maxLength: key == 'identifier' ? 20 : null,
      decoration: InputDecoration(
        labelText: label ?? labels.studentField(key),
        hintText: date ? t('JJ/MM/AAAA', 'YYYY-MM-DD') : null,
        errorText: c.invalid(key)
            ? t('Valeur manquante ou incorrecte', 'Missing or invalid value')
            : null,
      ),
    );
    Widget choose(
      String key,
      String label,
      Map<dynamic, String> values, {
      bool optional = false,
    }) => DropdownButtonFormField<Object>(
      decoration: InputDecoration(
        labelText: label,
        errorText: c.invalid(key)
            ? t('Choix obligatoire', 'Choose an option')
            : null,
      ),
      initialValue: values.containsKey(c.options[key]) ? c.options[key] : null,
      isExpanded: true,
      items: [
        if (optional)
          DropdownMenuItem(child: Text(t('Non renseigné', 'Not set'))),
        for (final option in values.entries)
          DropdownMenuItem(
            value: option.key,
            child: Text(option.value, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: c.busy ? null : (v) => c.choose(key, v),
    );
    Widget contents(Json data) => DeskPanel(
      children: [
        if (mode == 'edit-profile') ...[
          field('firstName'),
          field('lastName'),
          field('birthdate', date: true),
          if (data['identifier'] != null)
            Text(
              '${labels.studentField('identifier')} · ${data['identifier']}',
            ),
          field('globalIdentifier'),
          field('sourceFullName'),
          choose('gender', labels.studentField('gender'), {
            'F': t('Féminin', 'Female'),
            'M': t('Masculin', 'Male'),
          }, optional: true),
          field('placeOfBirth'),
          field('nationality'),
          field('enrollmentDate', date: true),
        ] else if (mode == 'correct-identifier') ...[
          Text(
            [
              t('Matricule actuel', 'Current identifier'),
              data['identifier'] ?? '—',
            ].join(' · '),
          ),
          field('identifier', label: t('Nouveau matricule', 'New identifier')),
        ] else if (mode == 'change-status')
          choose('status', t('Statut', 'Status'), {
            for (final key in ['active', 'inactive', 'archived'])
              key: context.status(key),
          })
        else if (mode == 'change-class') ...[
          if (data['placement']?['className'] != null)
            Text(
              [
                t('Classe actuelle', 'Current class'),
                data['placement']['className'],
              ].join(' · '),
            ),
          if (rows(data['classes']).isEmpty)
            Text(
              t(
                'Aucune autre classe accessible.',
                'No other classes are available.',
              ),
            )
          else
            choose('classGroupId', t('Nouvelle classe', 'New class'), {
              for (final item in rows(data['classes']))
                item['id']: item['name'],
            }),
          if (data['placement'] != null)
            field(
              'effectiveAt',
              label: t(
                'Date d’effet (facultative)',
                'Effective date (optional)',
              ),
              date: true,
            ),
          if (c.drops.isNotEmpty)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                t(
                  'Confirmer la perte des matières suivantes',
                  'Confirm dropping these subjects',
                ),
              ),
              subtitle: Text(c.drops.map((o) => o['name']).join(', ')),
              value: c.options['acknowledge'] == true,
              onChanged: (v) => c.choose('acknowledge', v),
            ),
        ] else if (mode == 'edit-health') ...[
          choose('bloodType', labels.studentField('bloodType'), {
            for (final blood in [
              'A+',
              'A-',
              'B+',
              'B-',
              'AB+',
              'AB-',
              'O+',
              'O-',
            ])
              blood: blood,
          }, optional: true),
          field('allergies', lines: 3),
          field('emergencyProtocols', lines: 3),
        ] else if (mode == 'note' || mode == 'edit-note') ...[
          field('title', label: t('Titre (facultatif)', 'Title (optional)')),
          choose('category', t('Catégorie', 'Category'), {
            for (final key in ['work', 'behavior', 'progress', 'encouragement'])
              key: action(key),
          }),
          field('body', label: t('Contenu', 'Note'), lines: 4),
          choose('visibility', t('Visibilité', 'Visibility'), {
            for (final key in c.visibilities) key: action(key),
          }),
        ] else if (mode == 'review-photo') ...[
          PersonPortrait.related(
            kind: 'student',
            person: {
              ...c.person,
              'photoUrl': '/core/files/${data['attachmentId']}/content',
              'photoAttachmentId': data['attachmentId'],
            },
            relatedTo: c.id,
          ),
          choose('decision', t('Décision', 'Decision'), {
            'approve': t('Approuver', 'Approve'),
            'reject': t('Refuser', 'Reject'),
          }),
          if (c.options['decision'] == 'reject')
            field(
              'rejectionReason',
              label: t('Motif du refus', 'Rejection reason'),
              lines: 3,
            ),
        ] else if (mode == 'link-guardian' ||
            mode == 'guardian-relationship') ...[
          if (mode == 'link-guardian')
            choose('guardianId', labels.studentField('guardian'), {
              for (final g in rows(data['guardians']))
                g['id']: [
                  name(g),
                  if (g['phone'] != null) g['phone'],
                ].join(' · '),
            })
          else
            for (final g in rows(data['guardians']))
              Text(name(g), style: context.type.titleMedium),
          choose('relationship', t('Lien avec l’élève', 'Relationship'), {
            for (final key in relationships) key: labels.guardianField(key),
          }),
          for (final key in linkFlags)
            CheckboxListTile(
              title: Text(labels.guardianField(key)),
              contentPadding: EdgeInsets.zero,
              value: c.options[key],
              onChanged: c.busy ? null : (v) => c.choose(key, v),
            ),
          choose(
            'emergencyContactPriority',
            labels.guardianField('emergencyContactPriority'),
            {for (final p in data['priorities']) p: '$p'},
            optional: true,
          ),
          for (final key in linkDetails.skip(1))
            field(key, label: labels.guardianField(key), lines: 2),
        ],
        if (c.issue != null)
          Text(switch (c.issue!) {
            ProfileIssue.denied => t('Accès refusé.', 'Access denied.'),
            ProfileIssue.conflict => t(
              'Cette fiche a changé ou existe déjà. Rechargez-la pour vérifier.',
              'This record changed or already exists. Reload to check.',
            ),
            ProfileIssue.invalid => t(
              'Vérifiez les valeurs indiquées.',
              'Check the values above.',
            ),
            ProfileIssue.failed => t(
              'Enregistrement impossible. Réessayez.',
              'Could not save. Try again.',
            ),
          }, style: TextStyle(color: context.colors.error)),
        if (c.busy) const LinearProgressIndicator(),
      ],
    );
    return StaffScrollPage(
      footer: DeskGroup([
        TextButton(
          onPressed: c.busy ? null : c.cancel,
          child: Text(t('Annuler', 'Cancel')),
        ),
        FilledButton(
          onPressed: c.busy ? null : () => c.save(labels.language),
          child: Text(t('Enregistrer', 'Save')),
        ),
      ]),
      key: ValueKey(mode),
      child: DeskPage(
        title: action(mode),
        primary: IconButton(
          tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
          onPressed: c.busy ? null : c.cancel,
          icon: const Icon(Icons.close),
        ),
        body: Align(
          alignment: Alignment.topLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Desk.group,
              children: [
                Text(name(c.person), style: context.type.titleMedium),
                result(context, c, contents),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

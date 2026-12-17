import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'student_registration_controller.dart';
import 'student_fields.dart';
import 'students_controller.dart';

class StudentRegistration extends LScopedView<StudentRegistrationController> {
  const StudentRegistration({super.key});
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => StudentRegistrationController(scope.find<StudentsController>()),
    );
  }

  @override
  Widget buildView(
    BuildContext context,
    StudentRegistrationController controller,
  ) {
    final c = controller;
    final t = context.t;
    final labels = context.labels;
    final saving = c.saving;
    final errors = c.errors;
    final issue = switch (c.issue) {
      StudentRegistrationIssue.denied => t('Accès refusé.', 'Access denied.'),
      StudentRegistrationIssue.duplicate => t(
        'Ce matricule ou cette inscription existe déjà.',
        'This identifier or enrollment already exists.',
      ),
      StudentRegistrationIssue.invalid => t(
        'Vérifiez les informations saisies.',
        'Check the information entered.',
      ),
      StudentRegistrationIssue.failed => t(
        'Enregistrement impossible. Réessayez.',
        'Could not save. Try again.',
      ),
      null => null,
    };
    Widget field(String key) {
      final calendar = key == 'birthdate' || key == 'enrollmentDate';
      final dateHint = t('JJ/MM/AAAA', 'YYYY-MM-DD');
      return TextField(
        autofocus: key == 'firstName',
        controller: c.fields[key],
        readOnly: saving,
        onChanged: (_) => c.changed(key),
        keyboardType: calendar ? TextInputType.datetime : null,
        maxLength: key == 'identifier' ? 20 : null,
        decoration: InputDecoration(
          labelText: labels.studentField(key),
          hintText: calendar ? dateHint : null,
          suffixIcon: calendar
              ? IconButton(
                  tooltip: t('Calendrier', 'Calendar'),
                  icon: const Icon(Icons.calendar_month_outlined),
                  onPressed: saving
                      ? null
                      : () async {
                          final date = await showDatePicker(
                            context: context,
                            initialDate: c.calendarDay(key, labels.language),
                            firstDate: DateTime(1900),
                            lastDate: DateTime(2199, 12, 31),
                          );
                          c.setDay(key, labels.language, date);
                        },
                )
              : null,
          errorMaxLines: 3,
          errorText: !errors.contains(key)
              ? null
              : calendar
              ? dateHint
              : key == 'identifier'
              ? t(
                  'Lettres, chiffres et tirets internes uniquement.',
                  'Use letters, numbers and internal hyphens.',
                )
              : t('Champ obligatoire', 'Required'),
        ),
      );
    }

    Widget pair(String a, String b) => LayoutBuilder(
      builder: (context, box) =>
          box.maxWidth >= Desk.phone &&
              MediaQuery.textScalerOf(context).scale(14) <= 16
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Desk.inset,
              children: [
                Expanded(child: field(a)),
                Expanded(child: field(b)),
              ],
            )
          : Column(spacing: Desk.inset, children: [field(a), field(b)]),
    );
    Widget choice(
      String label,
      String? value,
      Map<String?, String> options,
      ValueChanged<String?> callback,
    ) => InputDecorator(
      decoration: InputDecoration(labelText: label),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          isDense: true,
          menuMaxHeight: Desk.maxForm,
          onChanged: saving ? null : callback,
          items: [
            for (final entry in options.entries)
              DropdownMenuItem(
                value: entry.key,
                child: Text(entry.value, overflow: TextOverflow.ellipsis),
              ),
          ],
        ),
      ),
    );
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): c.close},
      child: Focus(
        autofocus: true,
        child: StaffScrollPage(
          child: DeskPage(
            reading: true,
            title: t('Ajouter un élève', 'Add student'),
            body: DeskPanel(
              children: [
                result(
                  context,
                  c,
                  (classes) => Column(
                    spacing: Desk.group,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (classes.isEmpty)
                        Text(
                          t(
                            'Aucune classe disponible pour cette année.',
                            'No classes available for this year.',
                          ),
                        )
                      else ...[
                        if (!c.registered) ...[
                          pair('firstName', 'lastName'),
                          pair('birthdate', 'identifier'),
                        ] else
                          Text(
                            t(
                              'Élève enregistré. L’inscription dans la classe reste à confirmer.',
                              'Student registered. Class enrollment still needs confirmation.',
                            ),
                          ),
                        choice(
                          t('Classe', 'Class'),
                          c.classId,
                          classes,
                          c.selectClass,
                        ),
                        if (!c.registered) ...[
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: TextButton.icon(
                              onPressed: c.toggleDetails,
                              icon: Icon(
                                c.expanded
                                    ? Icons.expand_less
                                    : Icons.expand_more,
                              ),
                              label: Text(
                                t(
                                  'Informations complémentaires',
                                  'Additional details',
                                ),
                              ),
                            ),
                          ),
                          if (c.expanded) ...[
                            pair('sourceFullName', 'globalIdentifier'),
                            choice(
                              labels.studentField('gender'),
                              c.gender,
                              {
                                null: t('Non défini', 'Unspecified'),
                                'M': t('Masculin', 'Male'),
                                'F': t('Féminin', 'Female'),
                              },
                              c.selectGender,
                            ),
                            pair('placeOfBirth', 'nationality'),
                            field('enrollmentDate'),
                          ],
                        ],
                      ],
                    ],
                  ),
                ),
                if (issue != null)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      issue,
                      style: TextStyle(color: context.colors.error),
                    ),
                  ),
                if (saving) const LinearProgressIndicator(),
                DeskGroup([
                  TextButton(
                    onPressed: saving ? null : c.close,
                    child: Text(t('Annuler', 'Cancel')),
                  ),
                  FilledButton(
                    onPressed: c.ready ? () => c.save(labels.language) : null,
                    child: Text(
                      c.registered
                          ? t('Inscrire', 'Enroll')
                          : t('Enregistrer', 'Save'),
                    ),
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

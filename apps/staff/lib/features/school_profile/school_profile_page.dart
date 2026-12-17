import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'assets/school_assets.dart';
import 'school_fields_controller.dart';
import 'school_profile_controller.dart';
import 'timetable/school_timetable_settings.dart';

class SchoolProfilePage extends LScopedView<SchoolProfileController> {
  const SchoolProfilePage(this.work, {super.key});
  final Workspace work;
  @override
  List<Object?> get args => [work];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => SchoolProfileController(
        work,
        scope.find<ShellDataController>(),
        scope.find<StaffRouter>(),
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, SchoolProfileController controller) {
    final c = controller;
    final school = c.school;
    final t = context.t;
    if (school == null) {
      return Center(
        child: c.failed
            ? Column(
                mainAxisSize: MainAxisSize.min,
                spacing: Desk.inset,
                children: [
                  Text(t('Fiche indisponible.', 'School profile unavailable.')),
                  OutlinedButton(
                    onPressed: c.load,
                    child: Text(t('Réessayer', 'Retry')),
                  ),
                ],
              )
            : const CircularProgressIndicator(),
      );
    }
    return CallbackShortcuts(
      bindings: {
        if (c.active != null)
          const SingleActivator(LogicalKeyboardKey.escape): c.closeEditor,
      },
      child: DeskWorkspace(
        child: SingleChildScrollView(
          child: DeskPage(
            reading: true,
            primary: TextButton.icon(
              onPressed: c.busy ? null : c.export,
              icon: const Icon(Icons.file_download_outlined, size: Desk.icon),
              label: Text(t('Exporter en CSV', 'Export CSV')),
            ),
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Desk.group,
              children: [
                if (c.notice == ProfileNotice.exported ||
                    c.notice == ProfileNotice.exportFailed)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      c.notice == ProfileNotice.exported
                          ? t('Fiche exportée.', 'Profile exported.')
                          : t('Échec de l’export.', 'Export failed.'),
                    ),
                  ),
                for (final section in ProfileSection.values)
                  _Section(section, school, key: ValueKey(section)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Section extends LView<SchoolProfileController> {
  const _Section(this.section, this.school, {super.key});
  final ProfileSection section;
  final Json school;
  @override
  Widget buildView(BuildContext context, SchoolProfileController controller) {
    final c = controller;
    final t = context.t;
    final title = switch (section) {
      ProfileSection.identity => t('Identité', 'Identity'),
      ProfileSection.issuing => t(
        'Coordonnées officielles',
        'Official contact details',
      ),
      ProfileSection.location => t(
        'Localisation et devise',
        'Location and currency',
      ),
      ProfileSection.assets => t('Images officielles', 'Official images'),
      ProfileSection.timetable => t('Emploi du temps', 'Timetable'),
    };
    final editing = c.active == section;
    Widget view(bool editing) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        Focus(
          key: editing ? null : c.anchors[section],
          focusNode: editing ? null : c.headings[section],
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Desk.related,
            children: [
              Semantics(
                header: true,
                child: Text(title, style: context.type.titleLarge),
              ),
              if (c.saved == section)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    t('Enregistré', 'Saved'),
                    style: context.type.bodySmall,
                  ),
                ),
              if (c.canEdit && !editing)
                TextButton.icon(
                  onPressed: c.busy ? null : () => c.edit(section),
                  icon: const Icon(Icons.edit_outlined, size: Desk.icon),
                  label: Text(
                    t('Modifier', 'Edit'),
                    semanticsLabel: t('Modifier · $title', 'Edit · $title'),
                  ),
                ),
              if (editing && section == ProfileSection.assets)
                FilledButton(
                  onPressed: c.busy ? null : c.closeEditor,
                  child: Text(t('Terminé', 'Done')),
                ),
            ],
          ),
        ),
        switch (section) {
          ProfileSection.timetable => SchoolTimetableSettings(
            work: c.work,
            school: school,
            editing: editing,
            save: c.save,
            cancel: c.closeEditor,
          ),
          ProfileSection.assets => SchoolAssets(
            work: c.work,
            school: school,
            editing: editing,
            save: c.save,
            refresh: c.load,
            onBusy: c.setAssetBusy,
          ),
          _ when editing => _Fields(section),
          _ => _summary(context),
        },
        if (editing &&
            c.notice == ProfileNotice.failed &&
            section.fields.isNotEmpty)
          Semantics(
            liveRegion: true,
            child: Text(
              t(
                'Échec de l’enregistrement. Vérifiez les valeurs et réessayez.',
                'Could not save. Check the values and try again.',
              ),
              style: TextStyle(color: context.colors.error),
            ),
          ),
        if (section == ProfileSection.assets &&
            c.notice == ProfileNotice.refreshFailed)
          TextButton(
            onPressed: c.busy ? null : c.load,
            child: Text(t('Actualiser les images', 'Reload images')),
          ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DeskPanel(
          variant: section == ProfileSection.identity
              ? DeskPanelVariant.summary
              : DeskPanelVariant.standard,
          children: [view(false)],
        ),
        if (editing)
          StaffDialog(
            wide: true,
            scroll: true,
            onDismiss: c.closeEditor,
            child: view(true),
          ),
      ],
    );
  }

  Widget _summary(BuildContext context) {
    final t = context.t;
    final combined = school['name'] == school['shortName'];
    return LayoutBuilder(
      builder: (context, box) {
        final columns =
            Desk.stackFilters(box.maxWidth, MediaQuery.textScalerOf(context))
            ? 1
            : 2;
        final width = (box.maxWidth - (columns - 1) * Desk.inset) / columns;
        return Wrap(
          spacing: Desk.inset,
          runSpacing: Desk.inset,
          children: [
            for (final field in section.fields)
              if (field != 'shortName' || !combined)
                SizedBox(
                  width: combined && field == 'name' ? box.maxWidth : width,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: Desk.micro,
                    children: [
                      Text(
                        combined && field == 'name'
                            ? t(
                                'Nom complet et nom court',
                                'Full and short name',
                              )
                            : _label(context, field),
                        style: context.type.bodySmall?.copyWith(
                          color: context.colors.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        field == 'issuingName' &&
                                school[field] == school['name']
                            ? t('Nom de l’établissement', 'Same as school name')
                            : school[field] ?? '—',
                        style: context.type.titleSmall,
                      ),
                    ],
                  ),
                ),
          ],
        );
      },
    );
  }
}

String _label(BuildContext context, String key) {
  final t = context.t;
  return switch (key) {
    'name' => t('Nom complet', 'Full name'),
    'shortName' => t('Nom court', 'Short name'),
    'issuingName' => t('Nom de l’émetteur', 'Issuing name'),
    'postalAddress' => t('Adresse postale', 'Postal address'),
    'phone' => t('Téléphone', 'Phone'),
    'email' => t('E-mail', 'Email'),
    'schoolCode' => t('Code de l’établissement', 'School code'),
    'city' => t('Ville', 'City'),
    'country' => t('Pays', 'Country'),
    'timeZone' => t('Fuseau horaire', 'Time zone'),
    'financeCurrency' => t('Devise', 'Currency'),
    _ => key,
  };
}

class _Fields extends LScopedView<SchoolFieldsController> {
  const _Fields(this.section);
  final ProfileSection section;
  @override
  List<Object?> get args => [section];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => SchoolFieldsController(
        scope.find<SchoolProfileController>(),
        section,
        confirmDiscard,
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, SchoolFieldsController c) {
    final t = context.t;
    final busy = c.parent.busy;
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: Desk.maxForm),
        child: Column(
          spacing: Desk.group,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final field in section.fields)
              TextField(
                controller: c.fields[field],
                focusNode: c.focus[field],
                autofocus: field == section.fields.first,
                readOnly: busy,
                onChanged: (_) => c.changed(field),
                keyboardType: switch (field) {
                  'email' => TextInputType.emailAddress,
                  'phone' => TextInputType.phone,
                  _ => TextInputType.text,
                },
                textInputAction: field == section.fields.last
                    ? TextInputAction.done
                    : TextInputAction.next,
                onSubmitted: field == section.fields.last
                    ? (_) => c.submit()
                    : null,
                decoration: InputDecoration(
                  labelText: _label(context, field),
                  helperMaxLines: 4,
                  errorMaxLines: 4,
                  helperText: switch (field) {
                    'financeCurrency' => t(
                      'Code à trois lettres, par exemple XOF.',
                      'Three-letter code, such as XOF.',
                    ),
                    'issuingName' => t(
                      'Nom affiché sur les documents officiels.',
                      'Name shown on official documents.',
                    ),
                    'schoolCode' => t(
                      'Identifiant officiel de l’établissement.',
                      'Official school identifier.',
                    ),
                    'timeZone' => t(
                      'Exemple · Africa/Abidjan',
                      'Example zone · Africa/Abidjan',
                    ),
                    _ => null,
                  },
                  errorText: switch (c.issue(field)) {
                    null => null,
                    FieldIssue.missing => t(
                      'Ce champ est obligatoire.',
                      'This field is required.',
                    ),
                    FieldIssue.currency => t(
                      'Saisissez trois lettres.',
                      'Enter three letters.',
                    ),
                    FieldIssue.email => t(
                      'Vérifiez l’adresse e-mail.',
                      'Check the email address.',
                    ),
                  },
                ),
              ),
            Wrap(
              spacing: Desk.related,
              runSpacing: Desk.related,
              children: [
                FilledButton(
                  onPressed: busy ? null : c.submit,
                  child: Text(
                    busy
                        ? t('Enregistrement…', 'Saving…')
                        : t('Enregistrer', 'Save'),
                  ),
                ),
                TextButton(
                  onPressed: busy ? null : c.parent.closeEditor,
                  child: Text(t('Annuler', 'Cancel')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

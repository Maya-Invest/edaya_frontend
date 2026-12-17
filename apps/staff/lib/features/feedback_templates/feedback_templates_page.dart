import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'feedback_templates_controller.dart';

class FeedbackTemplatesPage extends LScopedView<FeedbackTemplatesController> {
  const FeedbackTemplatesPage({super.key});
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => FeedbackTemplatesController(scope.find<AppShellController>()),
    );
  }

  @override
  Widget buildView(
    BuildContext context,
    FeedbackTemplatesController controller,
  ) {
    final c = controller;
    final t = context.t;
    if (!c.canLoad) {
      return Center(child: Text(t('Accès refusé', 'Access denied')));
    }
    return result(context, c, (_) {
      final target = c.target;
      final templates = c.visible;
      final notice = switch (c.notice) {
        TemplateAction.create => t('Modèle créé.', 'Template created.'),
        TemplateAction.edit => t('Modèle enregistré.', 'Template saved.'),
        TemplateAction.archive => t('Modèle archivé.', 'Template archived.'),
        null => null,
      };
      return StaffLayers(
        dialog: target == null
            ? null
            : FeedbackEditor(target, key: ValueKey(target)),
        onCancel: c.closeEditor,
        child: SingleChildScrollView(
          controller: c.scroll,
          key: const PageStorageKey('feedback-templates'),
          child: DeskPage(
            reading: true,

            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Desk.inset,
              children: [
                DeskCollectionToolbar(
                  filter: DeskQuickFilter(
                    label: t('Afficher les archivés', 'Show archived'),
                    selected: c.archived,
                    onPressed: c.toggleArchived,
                  ),
                  resetLabel: t('Réinitialiser les filtres', 'Reset filters'),
                  reset: c.archived ? c.toggleArchived : null,
                  menu: DeskCollectionMenu(
                    label: t('Actions du tableau', 'Table actions'),
                    commands: {t('Actualiser', 'Refresh'): c.refresh},
                  ),
                  primary: c.manage
                      ? FilledButton.icon(
                          onPressed: () => c.open(TemplateAction.create),
                          icon: const Icon(Icons.add, size: Desk.icon),
                          label: Text(t('Nouveau modèle', 'New template')),
                        )
                      : null,
                  search: DeskSearchField(
                    field: c.search,
                    label: t('Rechercher un modèle', 'Search templates'),
                    submit: c.submit,
                    onChanged: c.type,
                  ),

                  summary: templates.length == 1
                      ? t('1 modèle', '1 template')
                      : t(
                          '${templates.length} modèles',
                          '${templates.length} templates',
                        ),
                ),
                if (c.unavailable)
                  DeskGroup([
                    Text(
                      t(
                        'Cette action est indisponible.',
                        'This action is unavailable.',
                      ),
                    ),
                    TextButton(
                      onPressed: c.closeEditor,
                      child: Text(t('Retour aux modèles', 'Back to templates')),
                    ),
                  ]),
                if (notice != null)
                  Semantics(liveRegion: true, child: Text(notice)),
                if (templates.isEmpty)
                  Text(
                    t('Aucun modèle à afficher.', 'No templates to display.'),
                  ),
                for (final template in templates)
                  _Template(template, key: ValueKey(template['id'])),
              ],
            ),
          ),
        ),
      );
    });
  }
}

class _Template extends LView<FeedbackTemplatesController> {
  const _Template(this.item, {super.key});
  final Json item;
  @override
  Widget buildView(
    BuildContext context,
    FeedbackTemplatesController controller,
  ) {
    final c = controller;
    final t = context.t;
    final archived = item['archivedAt'] != null;
    final questions = rows(item['questions']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.related,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: Desk.related,
          runSpacing: Desk.related,
          children: [
            Text(item['title'], style: context.type.titleLarge),
            if (c.manage && !archived)
              DeskGroup([
                TextButton.icon(
                  onPressed: () => c.open(TemplateAction.edit, item),
                  icon: const Icon(Icons.edit_outlined, size: Desk.icon),
                  label: Text(t('Modifier', 'Edit')),
                ),
                IconButton(
                  onPressed: () => c.open(TemplateAction.archive, item),
                  tooltip: t('Archiver', 'Archive'),
                  icon: const Icon(Icons.archive_outlined, size: Desk.icon),
                ),
              ]),
          ],
        ),
        if (item['description'] case final String text) Text(text),
        DeskGroup([
          if (item['isDefault'] == true)
            DeskStatus(t('Par défaut', 'Default'), tone: DeskTone.info),
          if (archived)
            DeskStatus(t('Archivé', 'Archived'), tone: DeskTone.neutral),
          Text(
            item['allowComment'] == true
                ? t('Commentaires autorisés', 'Comments allowed')
                : t('Sans commentaires', 'Comments off'),
            style: context.type.bodySmall,
          ),
        ]),
        DeskDisclosure(
          key: PageStorageKey(item['id']),
          title: questions.length == 1
              ? '1 question'
              : '${questions.length} questions',
          summary: t('Note de 1 à 5', 'Rated 1 to 5'),
          children: [
            for (final (i, q) in questions.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Desk.related),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${i + 1}. ${q["label"]}'),
                    if (q['description'] case final String text)
                      Text(text, style: context.type.bodySmall),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class FeedbackEditor extends LScopedView<FeedbackEditorController> {
  const FeedbackEditor(this.target, {super.key});
  final TemplateTarget target;
  @override
  List<Object?> get args => [target.mode, target.record?['id']];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => FeedbackEditorController(
        scope.find<FeedbackTemplatesController>(),
        target,
        confirmDiscard,
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, FeedbackEditorController controller) {
    final c = controller;
    final t = context.t;
    final title = switch (target.mode) {
      TemplateAction.create => t('Nouveau modèle', 'New template'),
      TemplateAction.edit => t('Modifier le modèle', 'Edit template'),
      TemplateAction.archive => t(
        'Archiver ce modèle ?',
        'Archive this template?',
      ),
    };
    final issue = switch (c.issue) {
      TemplateIssue.access => t('Accès refusé', 'Access denied'),
      TemplateIssue.inUse => t(
        'Ce modèle est utilisé par une campagne en brouillon ou planifiée.',
        'A draft or scheduled campaign uses this template.',
      ),
      TemplateIssue.save => t(
        'Enregistrement impossible. Réessayez.',
        'Could not save. Try again.',
      ),
      null => null,
    };
    Widget field(
      TextEditingController field,
      String label,
      int limit, {
      int lines = 1,
    }) => TextField(
      controller: field,
      enabled: !c.saving,
      maxLines: lines,
      maxLength: limit,
      onChanged: c.changed,
      decoration: InputDecoration(labelText: label),
    );
    final qs = c.questions;
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): c.cancel},
      child: Focus(
        autofocus: true,
        child: StaffScrollPage(
          child: DeskPage(
            reading: true,
            title: title,
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Desk.inset,
              children: [
                if (c.archive) ...[
                  Text(c.title.text, style: context.type.titleLarge),
                  Text(
                    t(
                      'Ce modèle ne sera plus proposé pour les nouvelles campagnes.',
                      'This template will no longer be available for new campaigns.',
                    ),
                  ),
                ] else ...[
                  field(c.title, t('Titre du modèle', 'Template title'), 160),
                  field(
                    c.description,
                    t('Description (facultatif)', 'Description (optional)'),
                    500,
                    lines: 2,
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(
                      t(
                        'Autoriser les commentaires privés des familles',
                        'Allow optional private comments from families',
                      ),
                    ),
                    value: c.comments,
                    onChanged: c.saving ? null : (v) => c.toggleComments(v!),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(
                      t(
                        'Modèle par défaut pour les nouvelles campagnes',
                        'Default for new campaigns',
                      ),
                    ),
                    value: c.isDefault,
                    onChanged: c.saving ? null : (v) => c.toggleDefault(v!),
                  ),
                  const Divider(height: 1),
                  Text(
                    'Questions (${qs.length}/20)',
                    style: context.type.titleLarge,
                  ),
                  Text(
                    t(
                      'Les familles attribuent une note de 1 à 5 à chaque question.',
                      'Families rate each question from 1 to 5.',
                    ),
                  ),
                  for (final (i, q) in qs.indexed)
                    Column(
                      key: ValueKey(q.id),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: Desk.related,
                      children: [
                        Align(
                          alignment: Alignment.centerRight,
                          child: DeskGroup([
                            IconButton(
                              tooltip: t('Monter', 'Move up'),
                              icon: const Icon(
                                Icons.arrow_upward,
                                size: Desk.icon,
                              ),
                              onPressed: c.saving || i == 0
                                  ? null
                                  : () => c.move(i, -1),
                            ),
                            IconButton(
                              tooltip: t('Descendre', 'Move down'),
                              icon: const Icon(
                                Icons.arrow_downward,
                                size: Desk.icon,
                              ),
                              onPressed: c.saving || i == qs.length - 1
                                  ? null
                                  : () => c.move(i, 1),
                            ),
                            IconButton(
                              tooltip: t(
                                'Supprimer la question',
                                'Remove question',
                              ),
                              icon: const Icon(
                                Icons.delete_outline,
                                size: Desk.icon,
                              ),
                              onPressed: c.saving || qs.length <= 1
                                  ? null
                                  : () => c.remove(i),
                            ),
                          ]),
                        ),
                        field(q.label, 'Question ${i + 1}', 240),
                        field(
                          q.description,
                          t('Aide (facultatif)', 'Help text (optional)'),
                          400,
                        ),
                        const Divider(height: 1),
                      ],
                    ),
                  if (qs.length < 20)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: c.saving ? null : c.add,
                        icon: const Icon(Icons.add, size: Desk.icon),
                        label: Text(t('Ajouter une question', 'Add question')),
                      ),
                    ),
                ],
                if (issue != null)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      issue,
                      style: TextStyle(color: context.colors.error),
                    ),
                  ),
                DeskGroup([
                  FilledButton(
                    onPressed: c.valid ? c.save : null,
                    child: Text(
                      c.saving
                          ? t('Enregistrement…', 'Saving…')
                          : c.archive
                          ? t('Archiver', 'Archive')
                          : t('Enregistrer', 'Save'),
                    ),
                  ),
                  TextButton(
                    onPressed: c.saving ? null : c.cancel,
                    child: Text(t('Annuler', 'Cancel')),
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

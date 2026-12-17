import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/features/grade_scales/grade_scale.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'subject_catalog.dart';
import 'subject_catalog_controller.dart';

class SubjectProgression extends LView<SubjectCatalogController> {
  const SubjectProgression({super.key});
  @override
  Widget buildView(BuildContext context, SubjectCatalogController controller) {
    final c = controller;
    final t = context.t;
    final item = c.subject;
    final back = IconButton(
      icon: const Icon(Icons.arrow_back, size: Desk.icon),
      onPressed: c.back,
      tooltip: t('Retour aux matières', 'Back to subjects'),
    );
    if (item == null || !c.inspect) {
      return StaffScrollPage(
        child: DeskPage(
          primary: back,
          body: DeskGroup([
            Text(t('Matière introuvable.', 'Subject not found.')),
          ]),
        ),
      );
    }
    final category = c.data?.label(item)?.label(categoriesKind, context.labels);
    final details = [
      ?category,
      item.optional
          ? t('Optionnelle', 'Optional')
          : t('Obligatoire', 'Required'),
      if (item.coefficient case final coeff?)
        t('Coef. ${scoreText(coeff)}', 'Coeff. ${scoreText(coeff)}'),
      if (item.weekly case final weekly?)
        t('$weekly périodes par semaine', '$weekly periods per week'),
    ];
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): c.back},
      child: Focus(
        autofocus: true,
        child: StaffScrollPage(
          child: DeskPage(
            primary: DeskGroup([
              back,
              if (c.manage) ...[
                OutlinedButton(
                  onPressed: () => c.open(SubjectAction.edit),
                  focusNode: c.subjectFocus,
                  child: Text(t('Modifier la matière', 'Edit subject')),
                ),
                IconButton(
                  onPressed: () => c.open(SubjectAction.remove),
                  tooltip: t('Supprimer la matière', 'Delete subject'),
                  icon: const Icon(Icons.delete_outline, size: Desk.icon),
                ),
              ],
            ]),
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Desk.inset,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    t(item.name, item.english),
                    style: context.type.titleLarge,
                  ),
                ),
                Text(
                  details.join('  ·  '),
                  style: context.type.bodyMedium?.copyWith(
                    color: context.colors.onSurfaceVariant,
                  ),
                ),
                DeskCollectionToolbar(
                  summary: t(
                    'Chapitres · ${item.chapters.length}',
                    'Chapters · ${item.chapters.length}',
                  ),
                  primary: c.chapters
                      ? FilledButton.icon(
                          onPressed: () => c.open(SubjectAction.addChapter),
                          focusNode: c.chapterFocus,
                          icon: const Icon(Icons.add, size: Desk.icon),
                          label: Text(t('Ajouter un chapitre', 'Add chapter')),
                        )
                      : null,
                ),
                if (item.chapters.isEmpty)
                  Text(
                    t(
                      'Aucun chapitre pour cette matière.',
                      'No chapters for this subject.',
                    ),
                  ),
                for (final chapter in item.chapters) ...[
                  const Divider(height: 1),
                  _Chapter(chapter, key: ValueKey(chapter.id)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Chapter extends LView<SubjectCatalogController> {
  const _Chapter(this.chapter, {super.key});
  final SubjectChapter chapter;
  @override
  Widget buildView(BuildContext context, SubjectCatalogController controller) {
    final c = controller;
    final t = context.t;
    final hours = chapter.hours;
    final weight = scoreText(chapter.weight);
    final info = [
      if (hours != null) '${scoreText(hours)} h',
      t('Poids · $weight', 'Weight · $weight'),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.micro,
            children: [
              Text(
                '${scoreText(chapter.order)}. ${chapter.name}',
                style: context.type.titleSmall,
              ),
              if (chapter.description.isNotEmpty) Text(chapter.description),
              Text(
                info.join('  ·  '),
                style: context.type.bodySmall?.copyWith(
                  color: context.colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        if (c.chapters)
          MenuAnchor(
            menuChildren: [
              MenuItemButton(
                onPressed: () => c.open(SubjectAction.editChapter, chapter.id),
                child: Text(t('Modifier le chapitre', 'Edit chapter')),
              ),
              MenuItemButton(
                onPressed: () =>
                    c.open(SubjectAction.removeChapter, chapter.id),
                child: Text(t('Supprimer le chapitre', 'Delete chapter')),
              ),
            ],
            builder: (_, menu, _) => IconButton(
              onPressed: menu.open,
              tooltip: t(
                'Chapitre · ${chapter.name}',
                'Chapter · ${chapter.name}',
              ),
              icon: const Icon(Icons.more_horiz),
            ),
          ),
      ],
    );
  }
}

import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'class_teaching_controller.dart';
import 'logbook_controller.dart';
import 'teaching_subject.dart';

class TeachingLogbook extends LScopedView<TeachingLogbookController> {
  const TeachingLogbook(this.item, {super.key});
  final TeachingSubject item;
  @override
  List<Object?> get args => [item];
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<TeachingLogbookController>(
        () => TeachingLogbookController(
          scope.find<ClassTeachingController>(),
          item,
        ),
      );
  @override
  Widget buildView(BuildContext context, TeachingLogbookController controller) {
    final c = controller, t = context.t, lang = context.labels.language;
    if (!c.canLoad) return Text(t('Accès refusé.', 'Access denied.'));
    return result(
      context,
      c,
      (_) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.inset,
        children: [
          DeskCollectionToolbar(
            summary: context.labels.resultCount(c.entries.length),
            filter: DeskFilterMenu(
              label: t('Filtrer', 'Filter'),
              active: c.period == null ? 0 : 1,
              children: [
                MenuItemButton(
                  onPressed: c.busy ? null : () => c.select(''),
                  child: Text(t('Toutes les périodes', 'All terms')),
                ),
                for (final p in c.periods)
                  MenuItemButton(
                    onPressed: c.busy ? null : () => c.select(p['id']),
                    leadingIcon: Icon(p['id'] == c.period ? Icons.check : null),
                    child: Text(p['name'] ?? p['label'] ?? ''),
                  ),
              ],
            ),
            resetLabel: t('Réinitialiser les filtres', 'Reset filters'),
            reset: c.period != null && !c.busy ? () => c.select('') : null,
            menu: DeskCollectionMenu(
              label: t('Actions du tableau', 'Table actions'),
              commands: {
                t('Exporter le cahier', 'Export logbook'):
                    c.period == null || c.busy ? null : () => c.export(lang),
              },
            ),
          ),
          if (c.period == null)
            Text(
              t(
                'Choisissez une période pour exporter le PDF.',
                'Choose a term to export a PDF.',
              ),
            ),
          if (c.busy) const LinearProgressIndicator(),
          if (c.status case final status?)
            Semantics(
              liveRegion: true,
              child: Text(switch (status) {
                LogbookExport.done => t('Export demandé.', 'Export requested.'),
                LogbookExport.empty => t(
                  'Aucune séance à exporter.',
                  'No lessons to export.',
                ),
                LogbookExport.failed => t(
                  'Échec de l’export. Réessayez.',
                  'Export failed. Try again.',
                ),
              }),
            ),
          if (c.entries.isEmpty)
            Text(t('Aucune séance à afficher.', 'No lessons to show.'))
          else
            DeskPanel(
              children: [
                for (final (index, e) in c.entries.indexed) ...[
                  if (index > 0) const Divider(height: 1),
                  DeskGroup([
                    Text(
                      [
                        SchoolDates.displayDate(e.date, lang),
                        if (e.title != item.title && e.title.isNotEmpty)
                          e.title,
                      ].join(' · '),
                      style: context.type.titleMedium,
                    ),
                    if (c.canVisit)
                      TextButton(
                        onPressed: () => c.visit(e),
                        child: Text(t('Voir la séance', 'View lesson')),
                      ),
                  ]),
                  ...lessonContents(context, e),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

List<Widget> lessonContents(BuildContext context, LessonEntry entry) {
  final t = context.t, note = entry.note;
  return [
    if (entry.progress.isEmpty && note.content.isEmpty && note.extras.isEmpty)
      Text(t('Aucune note pour cette séance.', 'No notes for this lesson.')),
    if (note.content.isNotEmpty) SelectionArea(child: Text(note.content)),
    for (final text in note.extras) SelectionArea(child: Text(text)),
    for (final row in entry.progress)
      Text(
        [
          row['title'],
          switch (row['completed']) {
            true => t('Terminé', 'Completed'),
            false => t('Abordé', 'Covered'),
            _ => t('Référence', 'Reference'),
          },
          if ((row['notes'] ?? '').isNotEmpty) row['notes'],
        ].join(' · '),
      ),
  ];
}

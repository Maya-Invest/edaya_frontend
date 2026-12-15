import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'teaching_progression_controller.dart';
import 'class_teaching_controller.dart';
import 'teaching_subject.dart';

class TeachingProgression extends LScopedView<TeachingProgressionController> {
  const TeachingProgression(this.item, {super.key});
  final TeachingSubject item;
  @override
  List<Object?> get args => [item];
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<TeachingProgressionController>(
        () => TeachingProgressionController(
          scope.find<ClassTeachingController>(),
          item,
        ),
      );
  @override
  Widget buildView(
    BuildContext context,
    TeachingProgressionController controller,
  ) {
    final c = controller, t = context.t;
    return result(
      context,
      c,
      (chapters) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.inset,
        children: [
          DeskGroup([
            Text(
              t(
                '${c.done} sur ${chapters.length} terminés · ${c.ongoing} en cours',
                '${c.done} of ${chapters.length} completed · ${c.ongoing} ongoing',
              ),
              style: context.type.titleMedium,
            ),
            if (c.manage)
              OutlinedButton.icon(
                onPressed: () => c.edit('add-chapter'),
                icon: const Icon(Icons.add),
                label: Text(t('Ajouter un chapitre', 'Add chapter')),
              ),
          ]),
          Text(
            c.manage
                ? t(
                    'La progression concerne cette classe. Les modifications du catalogue concernent toutes les classes du niveau.',
                    'Progress is for this class. Catalog changes apply to every class in the grade.',
                  )
                : t(
                    'La progression provient du cahier de textes de cette classe.',
                    'Progress comes from this class’s logbook.',
                  ),
          ),
          if (c.requested != null &&
              c.manage &&
              c.requested != 'add-chapter' &&
              c.target == null)
            Text(t('Chapitre indisponible.', 'Chapter unavailable.')),
          if (chapters.isEmpty)
            Text(t('Aucun chapitre configuré.', 'No chapters configured.'))
          else
            DeskPanel(
              children: [
                for (final (i, chapter) in chapters.indexed) ...[
                  if (i > 0) const Divider(height: 1),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: Desk.micro,
                    children: [
                      Text(chapter.title, style: context.type.titleMedium),
                      if (chapter.hasDescription) Text(chapter.description!),
                      DeskGroup([
                        Text(
                          [
                            switch (chapter.status) {
                              'completed' => t('Terminé', 'Completed'),
                              'in_progress' => t('En cours', 'Ongoing'),
                              _ => t('Non commencé', 'Not started'),
                            },
                            if (chapter.hours != null) '${chapter.hours} h',
                          ].join(' · '),
                        ),
                        if (c.manage)
                          PopupMenuButton<String>(
                            tooltip: t(
                              'Catalogue · ${chapter.title}',
                              'Catalog · ${chapter.title}',
                            ),
                            onSelected: (action) => c.edit(action, chapter),
                            itemBuilder: (_) => [
                              PopupMenuItem(
                                value: 'edit-chapter',
                                child: Text(
                                  t('Modifier le chapitre', 'Edit chapter'),
                                ),
                              ),
                              PopupMenuItem(
                                value: 'delete-chapter',
                                child: Text(
                                  t(
                                    'Supprimer du catalogue',
                                    'Remove from catalog',
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ]),
                    ],
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

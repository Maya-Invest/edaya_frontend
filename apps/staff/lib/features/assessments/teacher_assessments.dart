part of 'assessments_page.dart';

class TeacherAssessments extends LScopedView<TeacherAssessmentsController> {
  const TeacherAssessments({super.key});
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<TeacherAssessmentsController>(
        () => TeacherAssessmentsController(
          scope.find<TeacherProfileController>(),
        ),
      );
  @override
  Widget buildView(
    BuildContext context,
    TeacherAssessmentsController controller,
  ) {
    final c = controller, l = context.labels, t = context.t;
    if (c.period == null) return DeskEmpty(t('Aucune période.', 'No periods.'));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        DeskCollectionToolbar(
          filter: _Pick(t('Période', 'Period'), c.period, {
            for (final p in c.periods) p['id']: p['name'],
          }, c.select),
          summary: c.data == null
              ? null
              : l.resultCount(c.data!.expand((group) => group.items).length),
        ),
        result(
          context,
          c,
          (groups) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.inset,
            children: [
              if (groups.isEmpty)
                DeskEmpty(
                  t(
                    'Aucune évaluation pour les matières assignées.',
                    'No assessments for assigned subjects.',
                  ),
                ),
              for (final group in groups) ...[
                Text(
                  '${group.name} · ${catalogLabel(group.subject, l.language)}',
                  style: context.type.titleMedium,
                ),
                for (final row in group.items)
                  InkWell(
                    onTap: () => c.open(row),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: Desk.related,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: Desk.related,
                              children: [
                                Text(
                                  row.row['title'],
                                  style: context.type.titleSmall,
                                ),
                                DeskGroup([
                                  DeskStatus(
                                    l.assessment(row.kind),
                                    tone: DeskTone.neutral,
                                  ),
                                  if (row.date.isNotEmpty) Text(l.date(row)),
                                ]),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                    ),
                  ),
                const Divider(height: 1),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

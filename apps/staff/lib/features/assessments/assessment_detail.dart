part of 'assessments_page.dart';

class _Detail extends LScopedView<AssessmentDetailController> {
  const _Detail(this.item, {super.key});
  final Assessment item;
  @override
  List<Object?> get args => [item.id];
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<AssessmentDetailController>(
        () => AssessmentDetailController(
          scope.find<AssessmentsController>(),
          item,
        ),
      );
  @override
  Widget buildView(
    BuildContext context,
    AssessmentDetailController controller,
  ) {
    final c = controller, t = context.t, l = context.labels;

    final row = item.row;
    return StaffLayers(
      dialog: c.editing ? _Editor(c.mode!) : null,
      onCancel: () => c.action(),
      child: StaffScrollPage(
        key: ValueKey(item.id),
        child: DeskPage(
          reading: true,
          title: row['title'],
          refresh: IconButton(
            tooltip: t('Retour à la liste', 'Back to list'),
            onPressed: c.busy ? null : c.back,
            icon: const Icon(Icons.close),
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.inset,
            children: [
              DeskGroup([
                DeskStatus(l.assessment(item.kind), tone: DeskTone.neutral),
                if (item.subject.isNotEmpty && item.subject != row['title'])
                  Text(catalogLabel(item.subject, l.language)),
                Text(c.page.period!['name']),
              ]),
              if (['delete', 'complete'].contains(c.mode))
                StaffDialog(
                  scroll: true,
                  onDismiss: () => c.action(),
                  child: DeskPanel(
                    children: [
                      Text(
                        !c.manage
                            ? l.assessment('denied')
                            : c.mode == 'delete'
                            ? t(
                                'Supprimer définitivement cette évaluation ?',
                                'Permanently delete this assessment?',
                              )
                            : t(
                                'Marquer cette évaluation comme terminée ?',
                                'Mark this assessment complete?',
                              ),
                      ),
                      if (c.error != null) Text(l.assessment(c.error!)),
                      DeskGroup([
                        TextButton(
                          onPressed: c.busy ? null : () => c.action(),
                          child: Text(t('Retour', 'Back')),
                        ),
                        if (c.manage)
                          FilledButton(
                            onPressed: c.busy ? null : c.confirm,
                            child: Text(l.assessment(c.mode!)),
                          ),
                      ]),
                    ],
                  ),
                ),
              ...[
                if (c.mode == null || c.mode == 'account-profile') ...[
                  if (c.page.data!.locked) Text(l.assessment('locked')),
                  if (c.tab != 'grading')
                    DeskGroup([
                      if (c.entry)
                        FilledButton(
                          onPressed: () => c.action('grade-entry'),
                          child: Text(l.assessment('grade-entry')),
                        ),
                      if (c.manage)
                        for (final key in [
                          'edit',
                          if (row['completedAt'] == null) 'complete',
                          'delete',
                        ])
                          OutlinedButton(
                            onPressed: () => c.action(key),
                            child: Text(l.assessment(key)),
                          ),
                    ]),
                  DeskTabs(
                    key: const ValueKey('assessment-tabs'),
                    selected: c.tab,
                    values: {
                      'details': l.assessment('details'),
                      'grading': l.assessment('grading'),
                    },
                    onSelected: c.select,
                  ),
                ],
                if (c.tab == 'grading')
                  _Grading(c)
                else if (!c.editing &&
                    c.mode != null &&
                    c.mode != 'account-profile') ...[
                  Text(l.assessment('denied')),
                  TextButton(
                    onPressed: () => c.action(),
                    child: Text(t('Retour', 'Back')),
                  ),
                ] else ...[
                  if (row['description'] case final String text
                      when text.trim().isNotEmpty)
                    Text(text),
                  if (item.homework)
                    DeskGroup([
                      if (row['createdAt'] != null)
                        Text(
                          "${l.assessment('assigned')} · ${l.formatDay(row['createdAt'])}",
                        ),
                      Text(l.date(item)),
                    ])
                  else ...[
                    if (row['startsAt'] != null)
                      Text(
                        [
                          l.timestamp(row['startsAt']),
                          if (row['endsAt'] != null) l.timestamp(row['endsAt']),
                        ].join(' – '),
                      ),
                    DeskGroup([
                      Text("${l.assessment('average')} · ${l.average(item)}"),
                      Text(
                        "${l.assessment('total')} · ${item.completion ?? '—'}",
                      ),
                    ]),
                  ],
                  DeskGroup([
                    Text("${l.assessment('maximum')} · ${row['maxScore']}"),
                    Text(
                      "${l.assessment('weight')} · ${row['coefficient'] ?? 1}",
                    ),
                  ]),
                  if (row['completedAt'] != null)
                    Text(
                      "${t('Terminé le', 'Completed')} · ${l.timestamp(row['completedAt'])}",
                    ),
                  if (item.attachments.isNotEmpty || c.manage)
                    const Divider(height: 1),
                  if (item.attachments.isNotEmpty)
                    Text(
                      l.assessment('attachments'),
                      style: context.type.titleMedium,
                    ),
                  for (final file in item.attachments)
                    Text("${file['name']} · ${file['size']}"),
                  if (c.manage)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => c.action('attach'),
                        icon: const Icon(Icons.attach_file),
                        label: Text(l.assessment('attach')),
                      ),
                    ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

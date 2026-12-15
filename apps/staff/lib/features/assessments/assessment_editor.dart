part of 'assessments_page.dart';

class _Editor extends LScopedView<AssessmentEditorController> {
  const _Editor(this.mode);
  final String mode;
  @override
  List<Object?> get args => [mode];
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<AssessmentEditorController>(
        () => AssessmentEditorController(
          scope.find<AssessmentsController>(),
          scope.find<ShellDataController>(),
          mode,
          confirmDiscard,
        ),
      );
  @override
  Widget buildView(
    BuildContext context,
    AssessmentEditorController controller,
  ) {
    final c = controller, t = context.t, l = context.labels;
    Widget field(
      TextEditingController v,
      String label, {
      String? hint,
      bool multiline = false,
    }) => TextField(
      controller: v,
      enabled: !c.busy,
      minLines: multiline ? 3 : 1,
      maxLines: multiline ? 8 : 1,
      onChanged: c.change,
      decoration: InputDecoration(labelText: label, hintText: hint),
    );
    final issue = c.error ?? c.issue;
    return SingleChildScrollView(
      child: DeskPage(
        reading: true,
        title: c.creating
            ? l.assessment('create')
            : '${l.assessment(mode)} · ${c.original!.row['title']}',
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Desk.inset,
          children: [
            if (!c.attachmentsOnly) ...[
              if (c.creating)
                DeskGroup([
                  _Pick(
                    t('Classe', 'Class'),
                    c.group,
                    c.classes,
                    c.busy ? null : c.switchClass,
                  ),
                  _Pick('Type', c.kind, {
                    for (final k in assessmentKinds) k: l.assessment(k),
                  }, c.busy ? null : c.type),
                ])
              else
                Text(l.assessment(c.kind)),
              if (c.loading)
                const LinearProgressIndicator()
              else if (c.error == 'load')
                TextButton(
                  onPressed: () => c.switchClass(c.group),
                  child: Text(t('Réessayer', 'Retry')),
                )
              else
                DeskGroup([
                  if (c.book.available.isEmpty && c.creating)
                    Text(
                      t('Aucune matière autorisée.', 'No eligible subjects.'),
                    )
                  else
                    _Pick(t('Matière', 'Subject'), c.subject, {
                      for (final k in c.book.offerings.keys)
                        if (k == c.subject || c.book.available.contains(k))
                          k: catalogLabel(
                            c.book.offerings[k]!['name'],
                            l.language,
                          ),
                    }, c.busy ? null : c.select),
                  Text(c.period['name']),
                ]),
              field(c.title, t('Titre', 'Title')),
              field(c.description, 'Description', multiline: true),
              if (!c.homework)
                Text(
                  t(
                    'Heure de l’école · ${c.zoneName}',
                    'School time · ${c.zoneName}',
                  ),
                ),
              DeskGroup([
                SizedBox(
                  width: 195,
                  child: field(
                    c.day,
                    c.homework ? l.assessment('due') : 'Date',
                    hint: '2027-01-15',
                  ),
                ),
                if (!c.homework) ...[
                  SizedBox(
                    width: 145,
                    child: field(c.start, t('Début', 'Start'), hint: '08:00'),
                  ),
                  SizedBox(
                    width: 145,
                    child: field(c.end, t('Fin', 'End'), hint: '09:00'),
                  ),
                ],
              ]),
              DeskGroup([
                SizedBox(
                  width: 190,
                  child: field(c.maximum, l.assessment('maximum')),
                ),
                SizedBox(
                  width: 180,
                  child: field(c.coefficient, l.assessment('weight')),
                ),
              ]),
              const Divider(height: 1),
              Text(
                l.assessment('attachments'),
                style: context.type.titleMedium,
              ),
            ],
            for (final file in c.files)
              DeskGroup([
                SizedBox(
                  width: 255,
                  child: field(file.name, t('Nom du fichier', 'File name')),
                ),
                SizedBox(
                  width: 145,
                  child: field(file.size, t('Taille', 'File size')),
                ),
                IconButton(
                  onPressed: c.busy ? null : () => c.remove(file),
                  tooltip: l.assessment('delete'),
                  icon: const Icon(Icons.delete_outline),
                ),
              ]),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: c.busy ? null : c.add,
                icon: const Icon(Icons.add),
                label: Text(t('Ajouter une référence', 'Add file reference')),
              ),
            ),
            if (issue != null && issue != 'new')
              Text(
                l.assessment(issue),
                style: TextStyle(color: context.colors.error),
              ),
            DeskGroup([
              FilledButton(
                onPressed: c.ready ? c.save : null,
                child: Text(t('Enregistrer', 'Save')),
              ),
              TextButton(
                onPressed: c.busy ? null : c.cancel,
                child: Text(t('Annuler', 'Cancel')),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

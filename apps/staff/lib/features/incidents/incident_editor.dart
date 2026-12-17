part of 'incidents_page.dart';

class _IncidentEditor extends LScopedView<IncidentEditorController> {
  const _IncidentEditor(this.mode, {super.key});
  final String mode;
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<IncidentEditorController>(
        () => IncidentEditorController(scope.find<IncidentsController>(), mode),
      );
  @override
  Widget buildView(BuildContext context, IncidentEditorController controller) {
    final c = controller, t = context.t, l = context.labels.label;
    final locked = c.locked;
    final classes = c.page.classes;
    Widget input(
      TextEditingController field,
      String title, {
      int lines = 1,
      bool date = false,
    }) => TextField(
      controller: field,
      minLines: lines,
      maxLines: lines == 1 ? 1 : 8,
      readOnly: locked,
      onChanged: c.change,
      keyboardType: date ? TextInputType.datetime : null,
      decoration: InputDecoration(
        labelText: title,
        hintText: date ? t('JJ/MM/AAAA', 'YYYY-MM-DD') : null,
      ),
    );
    Widget student(
      String? value,
      List<Json> options,
      void Function(String?) change,
    ) => LayoutBuilder(
      builder: (context, box) => DropdownMenu<String>(
        width: box.maxWidth,
        enabled: !locked,
        enableFilter: true,
        requestFocusOnTap: true,
        label: Text(t('Élève', 'Student')),
        initialSelection: value,
        dropdownMenuEntries: [
          for (final p in options)
            DropdownMenuEntry(
              value: p['id'],
              label: [
                name(p),
                if (classes[p['classId']] != null) classes[p['classId']],
                if (p['identifier'] != null) p['identifier'],
              ].join(' · '),
            ),
        ],
        onSelected: change,
      ),
    );
    Widget resolution(Json draft) {
      final key = draft['key'];
      return DeskPanel(
        key: ValueKey(key),
        children: [
          if (draft['id'] == null) ...[
            student(
              draft['studentId'],
              c.options(draft),
              (v) => c.update(draft, 'studentId', v),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: locked ? null : () => c.remove(draft),
                child: Text(t('Retirer', 'Remove')),
              ),
            ),
          ] else
            Text(
              c.page.student(draft['studentId']),
              style: context.type.titleMedium,
            ),
          if (c.canEdit(draft)) ...[
            _pick(
              t('Rôle', 'Role'),
              draft['role'],
              {for (final role in eventRoles) role: l(role)},
              locked ? null : (v) => c.update(draft, 'role', v),
            ),
            input(c.notes[key]!, 'Notes', lines: 2),
          ] else ...[
            Text(l(draft['role'])),
            if (draft['notes'] != null) Text(draft['notes']),
          ],
          _pick(
            t('Mesure disciplinaire', 'Disciplinary action'),
            draft['sanction'],
            c.data!.sanctions,
            locked ? null : (v) => c.update(draft, 'sanction', v),
            empty: t('Aucune', 'None'),
          ),
          if (draft['sanction'] != null) ...[
            input(c.starts[key]!, t('Début', 'Start'), date: true),
            input(c.ends[key]!, t('Fin', 'End'), date: true),
            input(
              c.sanctionNotes[key]!,
              t('Notes sur la mesure', 'Action notes'),
              lines: 2,
            ),
          ],
        ],
      );
    }

    return result(
      context,
      c,
      (data) => Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.inset,
            children: [
              if (c.resolve) ...[
                Text(summary(c.event!), style: context.type.titleMedium),
                for (final row in c.drafts) resolution(row),
                if (c.canAdd)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton(
                      onPressed: locked ? null : c.add,
                      child: Text(t('Ajouter un élève', 'Add student')),
                    ),
                  ),
                input(
                  c.resolution,
                  t('Notes de résolution', 'Resolution notes'),
                  lines: 3,
                ),
              ] else if (c.recorded)
                Text(
                  t(
                    'Incident enregistré. Terminez le rattachement de l’élève.',
                    'Incident saved. Finish linking the student.',
                  ),
                )
              else
                DeskPanel(
                  children: [
                    if (!c.edit && c.selected == null)
                      student(c.student, data.students, c.chooseStudent),
                    input(c.title, t('Titre', 'Title')),
                    _pick(t('Type', 'Type'), c.kind, {
                      for (final k in incidentKinds) k: l(k),
                    }, locked ? null : c.chooseKind),
                    input(c.description, t('Détails', 'Details'), lines: 4),
                    if (c.selected == null) ...[
                      input(c.date, 'Date', date: true),
                      if (c.group != null) ...[
                        if (c.lessonsBusy) const LinearProgressIndicator(),
                        if (c.lessonsFailed)
                          TextButton(
                            onPressed: c.loadLessons,
                            child: Text(
                              t(
                                'Réessayer de charger les séances',
                                'Retry lesson lookup',
                              ),
                            ),
                          ),
                        if (c.more || c.lessonSearch.text.isNotEmpty)
                          TextField(
                            controller: c.lessonSearch,
                            onChanged: c.query,
                            maxLength: 200,
                            decoration: InputDecoration(
                              labelText: t(
                                'Rechercher une séance',
                                'Find a lesson',
                              ),
                            ),
                          ),
                        if (c.lessons.isNotEmpty || c.lesson != null)
                          _pick(
                            t('Séance', 'Lesson'),
                            c.lesson,
                            {
                              if (c.lesson != null &&
                                  !c.lessons.containsKey(c.lesson))
                                c.lesson!: t('Accès restreint', 'Restricted'),
                              ...c.lessons,
                            },
                            locked ? null : c.chooseLesson,
                            empty: t('Aucune', 'None'),
                          ),
                        if (c.more)
                          TextButton(
                            onPressed: c.lessonsBusy
                                ? null
                                : () => c.loadLessons(append: true),
                            child: Text(t('Charger plus', 'Load more')),
                          ),
                      ],
                    ],
                  ],
                ),
              if (c.invalid || c.failed)
                Text(
                  c.invalid
                      ? t(
                          'Vérifiez les champs obligatoires et les dates.',
                          'Check required fields and dates.',
                        )
                      : t(
                          'Enregistrement impossible. Réessayez.',
                          'Could not save. Try again.',
                        ),
                  style: TextStyle(color: context.colors.error),
                ),
              if (c.busy) const LinearProgressIndicator(),
              DeskGroup([
                TextButton(
                  onPressed: c.busy ? null : c.cancel,
                  child: Text(t('Annuler', 'Cancel')),
                ),
                FilledButton(
                  onPressed: c.busy
                      ? null
                      : () => c.save(context.labels.language),
                  child: Text(
                    c.resolve
                        ? l('resolve')
                        : c.recorded
                        ? t('Réessayer', 'Retry')
                        : t('Enregistrer', 'Save'),
                  ),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

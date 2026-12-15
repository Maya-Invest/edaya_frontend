part of 'school_timetable_planner.dart';

class _Classes extends LView<GenerationController> {
  const _Classes();
  @override
  Widget buildView(BuildContext context, GenerationController controller) {
    final c = controller, t = context.t;
    final groups = c.visible;
    final selection = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.micro,
      children: [
        DeskCollectionToolbar(
          search: DeskSearchField(
            field: c.searchField,
            submit: c.search,
            label: t('Classe ou niveau', 'Class or grade'),
            onChanged: c.search,
          ),
          summary: context.labels.resultCount(groups.length),
          menu: DeskCollectionMenu(
            label: t('Actions du tableau', 'Table actions'),
            commands: {
              t('Tout sélectionner', 'Select all'): () => c.include(null, true),
              t('Tout effacer', 'Clear all'): () => c.include(null, false),
            },
          ),
        ),
        if (groups.isEmpty) Text(t('Aucun résultat.', 'No matches.')),
        for (final (i, g) in groups.indexed) ...[
          if ((i == 0 || groups[i - 1]['grade'] != g['grade']) &&
              g['grade'] != null)
            Text(g['grade'], style: context.type.labelLarge),
          ListTile(
            contentPadding: EdgeInsets.zero,
            selected: c.active == g['id'],
            selectedTileColor: context.colors.surfaceContainer,
            leading: Checkbox(
              value: c.included(g['id']),
              semanticLabel: g['name'],
              onChanged: (v) => c.include(g['id'], v == true),
            ),
            title: Text(g['name']),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => c.included(g['id'])
                ? c.focus(g['id'])
                : c.include(g['id'], true),
          ),
        ],
      ],
    );
    final subjects = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.related,
      children: [
        if (c.active.isEmpty)
          DeskEmpty(
            t(
              'Sélectionnez une classe pour vérifier ses matières.',
              'Select a class to review its subjects.',
            ),
          )
        else ...[
          DeskCollectionToolbar(
            heading: t(
              'Matières · ${c.label(c.active)}',
              'Subjects · ${c.label(c.active)}',
            ),
            summary: context.labels.resultCount(c.subjects.length),
          ),
          if (c.subjects.isEmpty)
            Text(t('Aucune matière proposée.', 'No subjects offered.')),
          if (c.subjects.isNotEmpty && (c.noTeachers || c.noLoads))
            Text(
              [
                if (c.noTeachers)
                  t('Aucun enseignant indiqué.', 'No teachers listed.'),
                if (c.noLoads)
                  t(
                    'Sélectionnez une matière pour préciser ses périodes par semaine.',
                    'Select a subject to set its periods per week.',
                  ),
              ].join(' '),
              style: context.type.bodyMedium,
            ),
          for (final row in c.subjects) ...[
            const Divider(height: 1),
            _Subject(row),
          ],
        ],
      ],
    );
    return LayoutBuilder(
      builder: (_, box) => box.maxWidth < 730
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Desk.group,
              children: [selection, subjects],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Desk.generous,
              children: [
                SizedBox(width: 300, child: selection),
                Expanded(child: subjects),
              ],
            ),
    );
  }
}

class _Subject extends LView<GenerationController> {
  const _Subject(this.row);
  final Json row;
  @override
  Widget buildView(BuildContext context, GenerationController controller) {
    final c = controller, t = context.t, id = row['id'] as String;
    final weekly = c.weekly(row);
    final expanded = c.expanded == id;
    final teacher = row['teacher'] as String;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.related,
      children: [
        InkWell(
          onTap: () => c.expand(id),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Desk.related),
            child: Row(
              spacing: Desk.related,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        catalogLabel(row['name'], context.labels.language),
                        style: context.type.titleSmall,
                      ),
                      if (!c.noTeachers)
                        Text(
                          teacher.isEmpty
                              ? t(
                                  'Sans enseignant identifié',
                                  'No teacher listed',
                                )
                              : teacher,
                          style: context.type.bodySmall,
                        ),
                    ],
                  ),
                ),
                if (!c.validSubject(row))
                  Icon(Icons.error_outline, color: context.colors.error)
                else if (!c.noLoads)
                  Text(
                    weekly == null
                        ? t('À préciser', 'Unset')
                        : t('$weekly / sem.', '$weekly / week'),
                  ),
                Icon(expanded ? Icons.expand_less : Icons.expand_more),
              ],
            ),
          ),
        ),
        if (expanded) ...[
          DeskGroup([
            for (final name in workloadKeys)
              _Number('$id.$name', switch (name) {
                'periodsPerWeek' => t(
                  'Périodes par semaine',
                  'Periods per week',
                ),
                'minPeriodSpan' => t('Durée minimale', 'Minimum length'),
                _ => t('Durée maximale', 'Maximum length'),
              }, hint: c.inherited(row, name)?.toString()),
            TextButton(
              onPressed: () => c.resetSubject(id),
              child: Text(t('Valeurs par défaut', 'Use defaults')),
            ),
          ]),
          Text(
            c.validSubject(row)
                ? t(
                    'En périodes. Laissez vide pour garder les valeurs par défaut.',
                    'Measured in periods. Leave blank to use defaults.',
                  )
                : t(
                    'Entrez des entiers positifs, avec un maximum au moins égal au minimum.',
                    'Use positive whole numbers and a maximum at least as large as the minimum.',
                  ),
            style: context.type.bodySmall?.copyWith(
              color: c.validSubject(row) ? null : context.colors.error,
            ),
          ),
        ],
      ],
    );
  }
}

class _Number extends LView<GenerationController> {
  const _Number(this.name, this.label, {this.hint});
  final String name, label;
  final String? hint;
  @override
  Widget buildView(BuildContext context, GenerationController controller) {
    final c = controller;
    return SizedBox(
      width: 196,
      child: TextField(
        key: ValueKey(name),
        controller: c.field(name),
        keyboardType: TextInputType.number,
        onChanged: (v) => c.change(name, v),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          floatingLabelBehavior: FloatingLabelBehavior.always,
        ),
      ),
    );
  }
}

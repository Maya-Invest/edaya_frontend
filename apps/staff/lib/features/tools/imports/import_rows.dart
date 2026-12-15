part of 'import_page.dart';

class _Review extends LView<ImportController> {
  const _Review();
  @override
  Widget buildView(BuildContext context, ImportController controller) {
    final c = controller, l = context.labels, t = l.t;
    final d = c.data;
    if (d == null) return const SizedBox.shrink();
    final execution = c.step == 'execution';
    final busy = c.busy;
    final counts = {
      for (final e in d.counts.entries)
        if (e.value != 0) e.key: e.value,
      if (c.warnings > 0) 'warnings': c.warnings,
    };
    final outcomes = {
      for (final e in counts.entries)
        if (importOutcomes.contains(e.key) || e.key == 'warnings')
          e.key: '${l.importWord(e.key)} · ${e.value}',
    };
    final results = d.validated || d.running || d.state == 'completed';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        if (d.state == 'draft')
          Text(
            t(
              'Vérifiez les fichiers avant de lancer l’import.',
              'Validate the files before starting the import.',
            ),
          )
        else if (d.running)
          Text(
            t(
              'Les compteurs sont actualisés automatiquement. Le détail des lignes sera disponible à la fin du traitement.',
              'Counts update automatically. Row details refresh when processing finishes.',
            ),
          )
        else if (d.validated)
          Text(
            t(
              'Seules les lignes prêtes seront traitées. Les autres resteront disponibles pour correction.',
              'Only ready rows will run. The other rows remain available for correction.',
            ),
          ),
        DeskCollectionToolbar(
          summary: l.resultCount(c.matched.length),
          filter: outcomes.isEmpty && c.filter.isEmpty
              ? null
              : DeskFilterMenu(
                  label: t('Filtrer', 'Filter'),
                  active: c.filter.isEmpty ? 0 : 1,
                  children: [
                    DeskFilterChoice(
                      label: t('Résultat', 'Result'),
                      value: c.filter,
                      values: {'': t('Tous', 'All'), ...outcomes},
                      onChanged: c.changeFilter,
                    ),
                  ],
                ),
          resetLabel: t('Réinitialiser les filtres', 'Reset filters'),
          reset: c.filter.isNotEmpty ? () => c.changeFilter('') : null,
          primary: execution
              ? (c.canRun
                    ? FilledButton(
                        onPressed: busy ? null : c.execute,
                        child: Text(
                          '${t("Importer", "Import")} (${d.ready}) · ${l.importWord(c.draft.mode)}',
                        ),
                      )
                    : null)
              : results
              ? FilledButton(
                  onPressed: busy || c.dirty ? null : () => c.show('execution'),
                  child: Text(
                    d.validated
                        ? t('Vérifier avant import', 'Review execution')
                        : t('Voir le résultat', 'View results'),
                  ),
                )
              : d.files.isEmpty
              ? FilledButton(
                  onPressed: busy ? null : () => c.show('files'),
                  child: Text(t('Ajouter un fichier', 'Add a file')),
                )
              : c.editable
              ? FilledButton(
                  onPressed: busy || !c.canValidate ? null : c.validate,
                  child: Text(t('Vérifier les fichiers', 'Validate files')),
                )
              : null,
          menu: _ImportMenu({
            if (!execution && results && c.editable && d.files.isNotEmpty)
              t('Vérifier les fichiers', 'Validate files'):
                  busy || !c.canValidate ? null : c.validate,
            if (execution && c.canStop && !c.confirmStop)
              t('Arrêter', 'Stop'): busy ? null : () => c.askStop(true),
            if (execution && c.editable && d.state == 'completed')
              t('Revérifier les échecs', 'Review failures'):
                  busy || !c.canValidate ? null : c.retry,
            if (execution && (d.state == 'draft' || d.state == 'cancelled'))
              l.importWord('preview'): busy ? null : () => c.show('preview'),
            if (d.files.isNotEmpty)
              t('Rapports par fichier', 'Per-file reports'): busy
                  ? null
                  : () => c.show('history'),
          }),
        ),
        if (execution && c.canStop && c.confirmStop)
          DeskGroup([
            Text(
              t(
                'Arrêter les lignes restantes ? Les modifications enregistrées sont conservées.',
                'Stop remaining rows? Saved changes will be kept.',
              ),
            ),
            OutlinedButton(
              onPressed: busy ? null : c.stop,
              child: Text(t('Confirmer l’arrêt', 'Confirm stop')),
            ),
            TextButton(
              onPressed: busy ? null : () => c.askStop(false),
              child: Text(t('Continuer', 'Keep running')),
            ),
          ]),
        for (final e in counts.entries)
          if (!outcomes.containsKey(e.key))
            Text('${l.importWord(e.key)} · ${e.value}'),
        if (c.visible.isEmpty)
          Text(t('Aucune ligne à afficher.', 'No rows to display.')),
        for (final row in c.visible) ...[
          const Divider(height: 1),
          _Row(row, key: ValueKey(row['id'])),
        ],
        if (c.lastPage > 0)
          DeskGroup([
            IconButton(
              onPressed: c.page == 0 ? null : () => c.move(-1),
              tooltip: t('Précédent', 'Previous page'),
              icon: const Icon(Icons.chevron_left),
            ),
            Text('${c.page + 1} / ${c.lastPage + 1}'),
            IconButton(
              onPressed: c.page >= c.lastPage ? null : () => c.move(1),
              tooltip: t('Suivant', 'Next page'),
              icon: const Icon(Icons.chevron_right),
            ),
          ]),
      ],
    );
  }
}

class _Row extends LView<ImportController> {
  const _Row(this.row, {super.key});
  final Json row;
  @override
  Widget buildView(BuildContext context, ImportController controller) {
    final c = controller, l = context.labels, t = l.t;
    final id = row['id'] as String;
    final open = c.focus == id;
    final file = c.data?.files[row['source']['fileId']];
    final changes = open ? c.changes(row) : const <FieldChange>[];
    final issues = rows(row['issues']);
    final choices = c.choices;
    String render(String? text) => text == null
        ? t('Non fourni', 'Omitted')
        : text.isEmpty
        ? t('Vide', 'Blank')
        : text;
    final compare = row['current'] != null && row['proposed'] != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.related,
      children: [
        DeskGroup([
          Text(
            '${file?["fileName"]} · ${t("Ligne", "Row")} ${row["source"]["row"]}',
            style: context.type.titleSmall,
          ),
          Text(l.dataKind(ImportKind.parse(row['type'])!)),
          Text(l.importWord(row['effectiveMode'])),
          Text(l.importWord(row['outcome']), style: context.type.labelLarge),
          TextButton.icon(
            onPressed: () => c.expand(id),
            icon: Icon(
              open ? Icons.expand_less : Icons.expand_more,
              size: Desk.icon,
            ),
            label: Text(open ? t('Masquer', 'Hide') : t('Examiner', 'Inspect')),
          ),
        ]),
        for (final issue in issues) ...[
          Text(
            [
              if (issue['severity'] == 'warning') t('Avertissement', 'Warning'),
              l.problemLabel(issue['code']),
              ?c.issueColumn(issue),
            ].join(' · '),
            style: context.type.bodySmall?.copyWith(
              color: issue['severity'] == 'warning'
                  ? context.colors.onSurfaceVariant
                  : context.colors.error,
            ),
          ),
          if (issue['replacementColumns'] case final List columns
              when columns.isNotEmpty)
            Text(
              '${t("Colonnes à utiliser", "Use columns")} · ${columns.join(" / ")}',
            ),
          if (c.resolvable(issue))
            if (choices != null &&
                choices.row == id &&
                choices.field == issue['column']) ...[
              if (choices.options.isNotEmpty)
                _choice(
                  t('Fiche correspondante', 'Matching record'),
                  c.selected ?? '',
                  {
                    '': t('Choisir', 'Choose'),
                    for (final option in choices.options)
                      option['id']: [
                        ?option['name'],
                        ?option['shortName'],
                        ?option['identifier'],
                        option['id'],
                      ].join(' · '),
                  },
                  c.busy ? null : c.choose,
                ),
              DeskGroup([
                if (c.selected != null)
                  FilledButton(
                    onPressed: c.busy || c.dirty ? null : c.resolve,
                    child: Text(
                      choices.field == 'target'
                          ? t('Mettre à jour', 'Update selected')
                          : t('Utiliser cette fiche', 'Use selection'),
                    ),
                  ),
                if (choices.field == 'target')
                  OutlinedButton(
                    onPressed: c.busy || c.dirty
                        ? null
                        : () => c.resolve(create: true),
                    child: Text(t('Créer une fiche', 'Create new')),
                  ),
              ]),
            ] else
              DeskGroup([
                TextButton(
                  onPressed: c.busy
                      ? null
                      : () => c.loadChoices(id, issue['column']),
                  child: Text(
                    t('Examiner les correspondances', 'Review matches'),
                  ),
                ),
              ]),
        ],
        if (open)
          DeskPanel(
            children: [
              Text(
                row['proposed'] == null
                    ? t('Détails de la ligne', 'Row details')
                    : row['current'] == null
                    ? t('Nouvelle fiche', 'New record')
                    : '${t("Fiche", "Record")} · ${row["targetId"]}',
                style: context.type.titleSmall,
              ),
              if (compare)
                Text(
                  t('Actuel → Proposé', 'Current → Proposed'),
                  style: context.type.bodySmall,
                ),
              for (final item in changes)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: Desk.micro,
                  children: [
                    Text(
                      l.importWord(item.field),
                      style: context.type.labelLarge,
                    ),
                    if (!compare || item.old == item.next)
                      Text(render(item.next ?? item.old))
                    else
                      Text('${render(item.old)} → ${render(item.next)}'),
                  ],
                ),
              DeskGroup([
                TextButton.icon(
                  icon: Icon(
                    c.showSource ? Icons.expand_less : Icons.expand_more,
                    size: Desk.icon,
                  ),
                  onPressed: c.toggleSource,
                  label: Text(t('Valeurs du fichier', 'Source values')),
                ),
              ]),
              if (c.showSource) ...[
                for (final issue in issues) Text(issue['code']),
                for (final e in c.raw(row).entries)
                  Text('${e.key} · ${render(e.value)}'),
              ],
            ],
          ),
      ],
    );
  }
}

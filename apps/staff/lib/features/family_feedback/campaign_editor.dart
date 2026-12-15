part of 'campaigns_page.dart';

class _Editor extends LScopedView<CampaignEditorController> {
  const _Editor({this.detail});
  final CampaignDetailController? detail;
  @override
  List<Object?> get args => [detail?.id];
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<CampaignEditorController>(
        () => CampaignEditorController(
          scope.find<CampaignsController>(),
          detail,
          confirmDiscard,
        ),
      );
  @override
  Widget buildView(BuildContext context, CampaignEditorController controller) {
    final c = controller, l = context.labels, t = context.t;
    return SingleChildScrollView(
      child: DeskPage(
        reading: true,
        title: detail == null
            ? l.feedback('create')
            : t('Modifier la campagne', 'Edit campaign'),
        primary: IconButton(
          tooltip: t('Fermer', 'Close'),
          onPressed: c.busy ? null : c.cancel,
          icon: const Icon(Icons.close),
        ),
        body: result(
          context,
          c,
          (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.inset,
            children: [
              Text(l.feedback('privacy')),
              TextField(
                controller: c.title,
                enabled: !c.busy,
                maxLength: 160,
                onChanged: c.name,
                decoration: InputDecoration(labelText: t('Titre', 'Title')),
              ),
              if (c.options.isEmpty && c.template == null)
                Text(t('Créez d’abord un modèle.', 'Create a template first.'))
              else
                _Select(
                  label: t('Questionnaire', 'Questionnaire'),
                  value: c.template,
                  items: {
                    if (c.initial != null)
                      c.initial!['templateId']: c.initial!['templateTitle'],
                    for (final opt in c.options)
                      opt['id']:
                          "${opt['title']} · ${opt['questionCount']} questions",
                  },
                  change: c.busy ? null : c.chooseTemplate,
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: c.busy ? null : c.templates,
                  child: Text(t('Gérer les modèles', 'Manage templates')),
                ),
              ),
              _Select(
                label: t('Période', 'Period'),
                value: c.period ?? '',
                items: {
                  '': l.wholeYear,
                  if (c.period != null) c.period!: c.period!,
                  for (final p in c.periods) p['id']: p['name'],
                },
                change: c.busy ? null : c.changePeriod,
              ),
              DeskGroup([
                Text(
                  'Classes · ${c.chosen.length}/${c.classes.length}',
                  style: context.type.titleMedium,
                ),
                TextButton(
                  onPressed: c.busy || c.classes.isEmpty ? null : c.toggleAll,
                  child: Text(
                    c.all
                        ? t('Tout désélectionner', 'Clear all')
                        : t('Tout sélectionner', 'Select all'),
                  ),
                ),
              ]),
              if (c.classes.isEmpty)
                Text(t('Aucune classe disponible.', 'No classes available.')),
              Column(
                children: [
                  for (final row in c.classes)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(row['name']),
                      subtitle: Text(
                        t(
                          "${row['activeStudentCount']} élèves · ${row['subjectTeacherCount']} enseignants",
                          "${row['activeStudentCount']} students · ${row['subjectTeacherCount']} teachers",
                        ),
                      ),
                      value: c.chosen.contains(row['id']),
                      onChanged: c.busy ? null : (_) => c.toggle(row['id']),
                    ),
                ],
              ),
              if (c.preview case final p?)
                _Projection(p)
              else if (c.failed)
                TextButton(
                  onPressed: c.project,
                  child: Text(t('Réessayer l’aperçu', 'Retry preview')),
                ),
              Text(
                t(
                  'Calendrier facultatif · heure locale',
                  'Optional schedule · local time',
                ),
                style: context.type.titleMedium,
              ),
              DeskGroup([
                for (final key in c.dates.keys)
                  SizedBox(
                    width: 290,
                    child: TextField(
                      controller: c.dates[key],
                      onChanged: (v) => c.date(key, v),
                      enabled: !c.busy,
                      decoration: InputDecoration(
                        labelText: l.feedback(key),
                        helperText: t('AAAA-MM-JJ HH:mm', 'YYYY-MM-DD HH:mm'),
                        suffixIcon: IconButton(
                          tooltip: t(
                            'Choisir la date et l’heure',
                            'Pick date and time',
                          ),
                          icon: const Icon(Icons.event_outlined),
                          onPressed: () async {
                            final value =
                                parseTime(c.value(key)) ?? DateTime.now();
                            final date = await showLevitDialog<DateTime>(
                              context: context,
                              builder: (_) => DatePickerDialog(
                                initialDate: value,
                                firstDate: DateTime(1),
                                lastDate: DateTime(9999, 12, 31),
                              ),
                            );
                            if (date == null || !context.mounted) return;
                            final time = await showLevitDialog<TimeOfDay>(
                              context: context,
                              builder: (_) => TimePickerDialog(
                                initialTime: TimeOfDay.fromDateTime(value),
                              ),
                            );
                            if (time != null) {
                              c.pick(
                                key,
                                DateTime(
                                  date.year,
                                  date.month,
                                  date.day,
                                  time.hour,
                                  time.minute,
                                ),
                              );
                            }
                          },
                        ),
                      ),
                    ),
                  ),
              ]),
              if (c.validation ?? c.error case final key?)
                Text(
                  l.feedback(key),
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
      ),
    );
  }
}

class _Select extends StatelessWidget {
  const _Select({
    required this.label,
    required this.value,
    required this.items,
    required this.change,
  });
  final String label;
  final String? value;
  final Map<String, String> items;
  final ValueChanged<String>? change;
  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
    key: ValueKey((label, value)),
    initialValue: value,
    isExpanded: true,
    itemHeight: null,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final e in items.entries)
        DropdownMenuItem(value: e.key, child: Text(e.value)),
    ],
    onChanged: change == null
        ? null
        : (v) {
            if (v != null) change!(v);
          },
  );
}

class _Projection extends StatelessWidget {
  const _Projection(this.row);
  final Json row;
  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Desk.related,
      children: [
        Text(
          t('Aperçu de l’audience', 'Audience preview'),
          style: context.type.titleMedium,
        ),
        DeskGroup([
          Text(
            t(
              "Classes · ${row['classCount']}",
              "Classes · ${row['classCount']}",
            ),
          ),
          Text(
            t(
              "Cibles · ${row['targetCount']}",
              "Targets · ${row['targetCount']}",
            ),
          ),
          Text(
            t(
              "Élèves éligibles · ${row['eligibleStudentCount']}",
              "Eligible students · ${row['eligibleStudentCount']}",
            ),
          ),
          Text(
            t("Réponses · ${progress(row)}", "Responses · ${progress(row)}"),
          ),
        ]),
        if (rows(row['warnings']).isNotEmpty) ...[
          Text(t('Matières sans enseignant', 'Subjects without a teacher')),
          for (final warning in rows(row['warnings']))
            Text("${warning['className']} · ${warning['subjectName']}"),
        ],
        for (final code in row['blockers'])
          Text(
            '${t("Blocage", "Blocked")} · $code',
            style: TextStyle(color: context.colors.error),
          ),
      ],
    );
  }
}

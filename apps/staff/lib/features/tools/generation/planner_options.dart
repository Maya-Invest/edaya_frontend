part of 'school_timetable_planner.dart';

class _Slots extends LView<GenerationController> {
  const _Slots();
  @override
  Widget buildView(BuildContext context, GenerationController controller) {
    final c = controller, t = context.t;
    final slots = c.data!.periods;
    final days = t(
      'Lundi Mardi Mercredi Jeudi Vendredi Samedi Dimanche',
      'Monday Tuesday Wednesday Thursday Friday Saturday Sunday',
    ).split(' ');
    if (slots.isEmpty) {
      return DeskEmpty(
        t(
          'Aucun créneau d’enseignement cette année.',
          'No teaching slots this year.',
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Desk.inset,
      children: [
        Text(
          t(
            'Favorisez certains créneaux ou laissez la sélection vide pour ne pas définir de préférence.',
            'Choose preferred teaching slots or leave all unselected for no preference.',
          ),
        ),
        DeskGroup([
          OutlinedButton(
            onPressed: () => c.presetSlots(true),
            child: Text(t('Privilégier les matins', 'Prefer mornings')),
          ),
          TextButton(
            onPressed: () => c.presetSlots(false),
            child: Text(t('Aucune préférence', 'No preference')),
          ),
        ]),
        if (c.stalePreferences)
          Text(
            t(
              'Certains créneaux enregistrés ne sont plus disponibles.',
              'Some saved slots are no longer available.',
            ),
          ),
        for (final day in Weekday.values)
          if (slots.any((s) => s.time.day == day)) ...[
            Text(days[day.index], style: context.type.titleSmall),
            DeskGroup([
              for (final s in slots)
                if (s.time.day == day)
                  FilterChip(
                    label: Text(
                      '${slotName(s.label, english: context.labels.language == "en")} · ${clock(s.time.start)}–${clock(s.time.end)}',
                    ),
                    selected: c.preferred(s.id),
                    onSelected: (_) => c.prefer(s.id),
                  ),
            ]),
          ],
      ],
    );
  }
}

class _Rules extends LView<GenerationController> {
  const _Rules();
  @override
  Widget buildView(BuildContext context, GenerationController controller) {
    final c = controller, t = context.t;
    final labels = {
      ScheduleRule.workload: t(
        'Exiger le nombre de périodes demandé',
        'Require the full workload for every subject',
      ),
      ScheduleRule.breaks: t('Exclure les pauses', 'Exclude breaks'),
      ScheduleRule.unassigned: t(
        'Accepter les cours sans enseignant',
        'Allow lessons without a teacher',
      ),
      ScheduleRule.homeroom: t(
        'Utiliser le professeur principal si nécessaire',
        'Use the homeroom teacher as a fallback',
      ),
    };
    return AbsorbPointer(
      absorbing: c.busy,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.related,
        children: [
          if (c.defaults) ...[
            Text(
              t('Valeurs par défaut de l’école', 'School defaults'),
              style: context.type.titleMedium,
            ),
            Text(
              t(
                'Les règles et les durées ci-dessous s’appliqueront aux prochaines générations.',
                'These rules and lengths will apply to future timetable runs.',
              ),
            ),
          ],
          for (final entry in labels.entries)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(entry.value),
              value: c.rule(entry.key),
              onChanged: (v) => c.change(entry.key.key, v),
            ),
          DeskGroup([
            _Number(
              Span.gap.key,
              t('Jours entre deux cours', 'Days between lessons'),
            ),
            if (c.defaults) ...[
              _Number(Span.minimum.key, t('Durée minimale', 'Minimum length')),
              _Number(Span.maximum.key, t('Durée maximale', 'Maximum length')),
            ],
          ]),
          Text(
            t(
              'L’écart concerne les cours d’une même matière.',
              'The gap applies to lessons in the same subject.',
            ),
            style: context.type.bodySmall,
          ),
          if (c.defaults) ...[
            if (!c.defaultsValid)
              Text(
                t(
                  'Renseignez un écart positif ou nul et des durées positives en ordre croissant.',
                  'Check the nonnegative gap and the minimum and maximum lengths in periods.',
                ),
                style: TextStyle(color: context.colors.error),
              ),
            if (c.busy) const LinearProgressIndicator(),
            DeskGroup([
              FilledButton(
                onPressed: c.defaultsValid ? c.saveDefaults : null,
                child: Text(t('Enregistrer pour l’école', 'Save for school')),
              ),
              TextButton(
                onPressed: () => c.toggleDefaults(false),
                child: Text(t('Annuler', 'Cancel')),
              ),
            ]),
          ] else if (c.saved)
            Text(
              t('Valeurs par défaut enregistrées.', 'School defaults saved.'),
            )
          else if (c.canSaveDefaults)
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                onPressed: () => c.toggleDefaults(true),
                child: Text(
                  t(
                    'Définir les valeurs par défaut de l’école',
                    'Set school defaults',
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

part of 'school_timetable_planner.dart';

class _Review extends LView<GenerationController> {
  const _Review();
  @override
  Widget buildView(BuildContext context, GenerationController controller) {
    final c = controller, t = context.t;
    String lessons(int n) => t('$n cours', n == 1 ? '1 lesson' : '$n lessons');
    final placements = c.count('placements'), unmet = c.count('unmetWorkloads');
    final failed = switch (c.issue) {
      GenerationIssue.missing => t(
        'Vérifiez les classes et les matières sélectionnées.',
        'Check the selected classes and subjects.',
      ),
      GenerationIssue.teacher => t(
        'Affectez un enseignant ou autorisez les cours sans enseignant.',
        'Assign a teacher or allow lessons without a teacher.',
      ),
      GenerationIssue.workload => t(
        'Des matières n’ont pas de volume hebdomadaire.',
        'Set a weekly workload for each subject.',
      ),
      GenerationIssue.unsatisfied => t(
        'La grille ne permet pas de placer tous les cours. Adaptez les volumes ou les règles.',
        'The grid cannot fit every lesson. Adjust workloads or rules.',
      ),
      GenerationIssue.range => t(
        'Vérifiez les dates de l’année scolaire.',
        'Check the academic year dates.',
      ),
      GenerationIssue.empty => t(
        'Ajoutez des créneaux d’enseignement pour ces dates.',
        'Add teaching slots for these dates.',
      ),
      GenerationIssue.denied => t(
        'Accès refusé. Vérifiez vos autorisations.',
        'Access denied. Check your permissions.',
      ),
      GenerationIssue.conflict => t(
        'La grille a changé. Vérifiez les horaires actuels.',
        'The grid has changed. Check the current schedule.',
      ),
      GenerationIssue.failed => t(
        'Résultat non confirmé. Vérifiez les données avant de réessayer.',
        'Result unconfirmed. Check the data before retrying.',
      ),
      null => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        if (c.review) ...[
          Text(
            t('Confirmer la génération', 'Confirm generation'),
            style: context.type.titleMedium,
          ),
          Text(
            [
              SchoolDates.displayDate(c.start, context.labels.language),
              SchoolDates.displayDate(c.end, context.labels.language),
            ].join(' — '),
          ),
          Text(c.selected.map((item) => item['name']).join(', ')),
          Text(
            t(
              'Les cours générés en attente sur cette période pourront être remplacés. Les cours manuels et protégés seront conservés.',
              'Eligible pending generated lessons in this range may be replaced. Manual and protected lessons will stay in place.',
            ),
          ),
          if (c.busy) ...[
            const LinearProgressIndicator(),
            Text(
              t(
                'Génération en cours · ${c.elapsed} s',
                'Generating · ${c.elapsed} s',
              ),
            ),
          ],
          DeskGroup([
            FilledButton(
              onPressed: c.ready ? c.generate : null,
              child: Text(t('Générer', 'Generate')),
            ),
            TextButton(
              onPressed: c.busy ? null : () => c.preview(false),
              child: Text(t('Modifier', 'Edit')),
            ),
          ]),
        ] else ...[
          if (c.stale)
            Text(
              t(
                'Ce résultat n’est plus disponible. Consultez les emplois du temps avant de relancer la génération.',
                'This result is no longer available. Check the timetables before running again.',
              ),
            )
          else if (failed != null)
            Text(failed, style: TextStyle(color: context.colors.error))
          else ...[
            DeskCollectionToolbar(
              heading: t('Résultats de la génération', 'Generation results'),
              summary: [
                if (c.classReports.length > 1)
                  t(
                    '${c.classReports.length} classes · ${c.count('sessions')} cours',
                    '${c.classReports.length} classes · ${lessons(c.count('sessions'))}',
                  ),
                placements == 1 ? '1 placement' : '$placements placements',
                unmet == 0
                    ? t('Volume respecté', 'No shortfalls')
                    : unmet == 1
                    ? t('1 volume incomplet', '1 shortfall')
                    : t('$unmet volumes incomplets', '$unmet shortfalls'),
              ].join(' · '),
              primary: OutlinedButton(
                onPressed: c.reset,
                child: Text(t('Revoir les paramètres', 'Review setup')),
              ),
            ),
            for (final g in c.classReports) ...[
              const Divider(height: 1),
              DeskGroup([
                Text(
                  c.label(g['classGroupId']),
                  style: context.type.titleSmall,
                ),
                Text(lessons(g['sessions'].length)),
                if (c.canOpen(g['classGroupId']))
                  TextButton(
                    onPressed: () => c.open(g['classGroupId']),
                    child: Text(t('Voir l’emploi du temps', 'View timetable')),
                  ),
              ]),
              for (final item in rows(g['unmetWorkloads']))
                Text(
                  '${catalogLabel(c.subject(item['classSubjectId']), context.labels.language)} · ${item['weekKey']} · ${item['placed']}/${item['required']} ${t('périodes placées', 'periods placed')}',
                ),
            ],
            if (c.skipped.isNotEmpty)
              Text(
                '${t('Classes ignorées', 'Skipped classes')} · ${c.skipped.map(c.label).join(', ')}',
              ),
          ],
          if (c.stale || failed != null)
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                onPressed: c.reset,
                child: Text(t('Revoir les paramètres', 'Review setup')),
              ),
            ),
        ],
      ],
    );
  }
}

part of 'class_reports_page.dart';

class ReportPage extends LScopedView<ReportController> {
  const ReportPage.student({super.key}) : group = null, id = null;
  const ReportPage(this.group, this.id, {super.key});
  final String? group, id;
  @override
  List<Object?> get args => [group, id];
  @override
  void onConfigureScope(LevitScope scope) => scope.put<ReportController>(
    () => ReportController(
      scope.find<AppShellController>(),
      profile: group == null ? scope.find<StudentProfileController>() : null,
      classId: group,
      resultId: id,
    ),
  );
  @override
  Widget buildView(BuildContext context, ReportController controller) {
    final c = controller, t = context.t, r = context.labels.report;
    final body = !c.canLoad
        ? DeskEmpty(t('Bulletin indisponible.', 'Report unavailable.'))
        : result(
            context,
            c,
            (data) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _Report(),
                if (c.profile?.action == 'annual-report-card')
                  StaffDialog(
                    assistant: true,
                    scroll: true,
                    onDismiss: c.profile!.close,
                    child: const AnnualReportForm(),
                  )
                else if (c.editor != null)
                  StaffDialog(
                    scroll: true,
                    onDismiss: c.edit,
                    child: _Comments(
                      key: ValueKey((
                        c.editor,
                        c.params['modalTarget'],
                        c.card?['version'],
                      )),
                    ),
                  ),
              ],
            ),
          );
    if (!c.detail) return body;
    return StaffScrollPage(
      key: ValueKey(id),
      child: DeskPage(
        title: c.data?.student.isNotEmpty == true
            ? c.data!.student
            : t('Bulletin', 'Report card'),
        reading: true,
        refresh: IconButton(
          icon: const Icon(Icons.close),
          tooltip: r('back'),
          onPressed: c.busy ? null : c.back,
        ),
        body: body,
      ),
    );
  }
}

class _Report extends LView<ReportController> {
  const _Report();
  @override
  Widget buildView(BuildContext context, ReportController controller) {
    final c = controller,
        t = context.t,
        l = context.labels,
        r = l.report,
        s = c.selection,
        card = s.visible;
    final publications = rows(s.stored?['publicationHistory'] ?? []);
    final frozen = card?['status'] == 'published';
    final working = c.busy || c.confirmation != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        DeskGroup([
          if (!c.detail) ...[
            SizedBox(
              width: 180,
              child: _Select(r('period'), s.annual ? 'annual' : s.period, {
                for (final p in s.periods)
                  if (!s.annualTargets.contains(p['id'])) p['id']: p['name'],
                'annual': r('annual'),
              }, working ? null : c.select),
            ),
            if (s.annual && s.annualTargets.length > 1)
              _Select(
                t('Période annuelle', 'Annual period'),
                s.period,
                {for (final v in s.annualTargets) v: s.label(v) ?? v},
                working ? null : c.annualTarget,
              ),
          ] else ...[
            Text(c.data!.group!.name, style: context.type.titleMedium),
            if (s.label(s.period) != null) Text(s.label(s.period)!),
          ],
          if (card != null)
            DeskStatus(
              s.reviewing
                  ? t('Version révisée', 'Revised draft')
                  : r(card['status']),
              tone: DeskTone.neutral,
            ),
          if (s.stored?['revisedDraft'] != null)
            OutlinedButton(
              onPressed: working ? null : c.toggleVersion,
              child: Text(
                s.reviewing
                    ? t('Voir la publication', 'View published')
                    : t('Vérifier la révision', 'Review draft'),
              ),
            ),
          IconButton(
            onPressed: working ? null : c.refresh,
            tooltip: r('refresh'),
            icon: const Icon(Icons.refresh),
          ),
        ]),
        if (c.notice case final String issue) Text(r(issue)),
        if (c.confirmation case final String action)
          StaffDialog(
            scroll: true,
            onDismiss: c.prepare,
            child: DeskPanel(
              children: [
                Text(switch (action) {
                  'publish' => t(
                    'Publier cette version vérifiée ?',
                    'Publish this reviewed version?',
                  ),
                  'generate' => t(
                    'Préparer une nouvelle version pour cette période ?',
                    'Prepare a new version for this period?',
                  ),
                  _ => t(
                    'Créer le document à partir de la version publiée ?',
                    'Create a PDF from the published version?',
                  ),
                }, style: context.type.titleMedium),
                DeskGroup([
                  FilledButton(
                    onPressed: c.busy ? null : () => c.confirm(l.language),
                    child: Text(r(action)),
                  ),
                  TextButton(
                    onPressed: c.busy ? null : c.prepare,
                    child: Text(r('back')),
                  ),
                ]),
              ],
            ),
          ),
        DeskGroup([
          if (c.canGenerate)
            OutlinedButton(
              onPressed: () => c.prepare('generate'),
              child: Text(
                s.annual
                    ? t('Préparer le bulletin annuel', 'Prepare annual report')
                    : card == null
                    ? r('generate')
                    : t('Régénérer', 'Regenerate'),
              ),
            ),
          if (c.canPublish)
            FilledButton(
              onPressed: () => c.prepare('publish'),
              child: Text(r('publish')),
            ),
          if (c.canIssue)
            OutlinedButton.icon(
              onPressed: () => c.prepare('pdf'),
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: Text(r('pdf')),
            ),
          if (c.canComment) ...[
            for (final key in [
              'homeroom-comment',
              if (sections(card!).isNotEmpty) 'report-comments',
            ])
              TextButton(onPressed: () => c.edit(key), child: Text(r(key))),
          ],
        ]),
        if (s.ambiguous)
          Text(
            t(
              'Plusieurs bulletins correspondent à cette période.',
              'More than one report matches this period.',
            ),
          )
        else if (card == null)
          DeskEmpty(
            t(
              'Aucun bulletin pour cette période.',
              'No report for this period.',
            ),
          )
        else ...[
          if (s.reviewing)
            Text(
              t(
                'La version publiée reste disponible.',
                'The published version remains available.',
              ),
            ),
          if (!frozen) ...[
            if (card['calculationStale'] == true)
              Text(
                t(
                  'Notes modifiées. Régénérez ce bulletin.',
                  'Grades changed. Regenerate this report.',
                ),
              ),
            if ((card['pendingAssessmentIds'] ?? []).isNotEmpty)
              Text(
                t(
                  "Évaluations non soumises · ${card['pendingAssessmentIds'].length}",
                  "Unsubmitted assessments · ${card['pendingAssessmentIds'].length}",
                ),
              ),
            if ((card['pendingCorrectionIds'] ?? []).isNotEmpty)
              DeskGroup([
                Text(
                  t(
                    "Corrections en attente · ${card['pendingCorrectionIds'].length}",
                    "Pending corrections · ${card['pendingCorrectionIds'].length}",
                  ),
                ),
                if (c.corrections)
                  TextButton(
                    onPressed: c.reviewQueue,
                    child: Text(
                      t('Voir les corrections', 'Review corrections'),
                    ),
                  ),
              ]),
          ],
          const Divider(height: 1),
          DeskGroup([
            Text(r('average')),
            Text(reportedGrade(card), style: context.type.titleLarge),
            if (card['grading']?['mention'] case final Json mention)
              Text([mention['code'], mention['label']].nonNulls.join(' · ')),
            Text("${r('rank')} · ${rank(card)}"),
          ]),
          if (rank(card) == '—' || card['grading'] == null) Text(r('missing')),
          for (final section in sections(card)) _Section(section),
          for (final (key, label) in [
            ('teacherComment', r('homeroom-comment')),
            (
              'principalComment',
              t('Appréciation de la direction', 'Principal comment'),
            ),
          ])
            if (card[key] is String && card[key].trim().isNotEmpty) ...[
              const Divider(height: 1),
              Text(label, style: context.type.titleSmall),
              Text(card[key]),
            ],
          const Divider(height: 1),
          DeskCollectionToolbar(
            heading: r('history'),
            expanded: c.history,
            onToggle: c.toggleHistory,
            summary: publications.isEmpty
                ? null
                : l.resultCount(publications.length),
          ),
          if (c.history) ...[
            Text("Version ${card['version'] ?? '—'}"),
            if (card['generatedAt'] != null)
              Text(
                "${t('Généré le', 'Generated')} · ${l.timestamp(card['generatedAt'])}",
              ),
            if (card['publishedAt'] != null)
              Text(
                "${t('Publié le', 'Published')} · ${l.timestamp(card['publishedAt'])}",
              ),
            for (final v in publications)
              Text(
                [
                  "Version ${v['version']}",
                  l.timestamp(v['publishedAt']),
                  reportedGrade(v),
                  v['teacherComment'],
                  v['principalComment'],
                ].nonNulls.join(' · '),
              ),
          ],
        ],
      ],
    );
  }
}

class _Section extends LView<ReportController> {
  const _Section(this.row);
  final Json row;
  @override
  Widget buildView(BuildContext context, ReportController controller) {
    final c = controller, t = context.t, l = context.labels;
    final module = row['sectionKind'] == 'module';
    final String label = row['name'] ?? row['sectionId'];
    final mention = row['grading']?['mention'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.micro,
      children: [
        if (module) const Divider(height: 1),
        DeskGroup([
          Text(
            catalogLabel(label, l.language),
            style: module ? context.type.titleMedium : context.type.titleSmall,
          ),
          Text(reportedGrade(row)),
          if (mention != null)
            Text([mention['code'], mention['label']].nonNulls.join(' · ')),
          if (c.canComment && !module)
            IconButton(
              tooltip: l.report('report-comments'),
              onPressed: c.confirmation != null
                  ? null
                  : () => c.edit('report-comments', row['sectionId']),
              icon: const Icon(Icons.edit_note),
            ),
        ]),
        DeskGroup([
          if (module && row['weight'] != null)
            Text(
              "${t('Poids', 'Weight')} · ${row['weight']} · ${row['weightingMode'] == 'explicit' ? t('Explicite', 'Explicit') : t('Somme des coefficients', 'Sum of coefficients')}",
            ),
          if (!module && row['coefficient'] != null)
            Text("Coefficient · ${row['coefficient']}"),
          if (!module) Text("${l.report('rank')} · ${rank(row)}"),
          if (c.data!.teachers[row['classSubjectId']] case final String teacher)
            Text(teacher),
        ]),
        if (row['comment'] case final String comment when comment.isNotEmpty)
          Text(comment),
      ],
    );
  }
}

class _Comments extends LScopedView<ReportCommentsController> {
  const _Comments({super.key});
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<ReportCommentsController>(
        () => ReportCommentsController(scope.find<ReportController>()),
      );
  @override
  Widget buildView(BuildContext context, ReportCommentsController controller) {
    final c = controller, r = context.labels.report, t = context.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        Text(
          r(c.homeroom ? 'homeroom-comment' : 'report-comments'),
          style: context.type.titleMedium,
        ),
        if (c.inputs.isEmpty)
          Text(t('Rubrique indisponible.', 'Section unavailable.')),
        for (final e in c.inputs.entries)
          TextField(
            controller: e.value,
            onChanged: c.change,
            enabled: !c.busy,
            minLines: 2,
            maxLines: 6,
            decoration: InputDecoration(
              labelText: c.labels[e.key] ?? t('Commentaire', 'Comment'),
            ),
          ),
        if (c.issue != null) Text(r(c.issue!)),
        DeskGroup([
          FilledButton(
            onPressed: c.busy || !c.dirty || c.issue == 'stale' ? null : c.save,
            child: Text(t('Enregistrer', 'Save')),
          ),
          TextButton(
            onPressed: c.busy ? null : c.cancel,
            child: Text(r('back')),
          ),
        ]),
      ],
    );
  }
}

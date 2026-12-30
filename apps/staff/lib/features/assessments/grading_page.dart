part of 'assessments_page.dart';

extension _GradeText on StaffLabels {
  String mark(Json? item) {
    if (item == null) return '—';
    final raw = item['originalEntry'];
    if (item['designation'] == 'absent' || item['designation'] == 'exempt') {
      return assessment(item['designation']);
    }
    return [
      if (raw?['kind'] == 'numeric')
        "${raw['value']} / ${raw['maximum']}"
      else
        item['score']?.toString() ?? '—',
      if (item['notes'] != null) item['notes'],
    ].join(' · ');
  }
}

class _Grading extends LScopedView<GradingController> {
  const _Grading(this.detail);
  final AssessmentDetailController detail;
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<GradingController>(() => GradingController(detail));
  @override
  Widget buildView(BuildContext context, GradingController controller) {
    final c = controller, t = context.t, l = context.labels;
    return result(context, c, (r) {
      final editing = c.mode != null && c.mode != 'account-profile';
      final entry = _Entry(key: ValueKey((c.mode, c.target, c.page.panel)));
      if (editing && c.page.task) return entry;
      final homework = detail.item.homework;
      final history = rows(r.assessment['marksReview']?['history'] ?? []);
      final submit = c.enter && !homework && r.draft;
      final correction = c.enter && r.allowed('requestCorrection');
      final canSubmit = submit && r.allowed('submit');
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.inset,
        children: [
          if (editing)
            StaffDialog(scroll: true, onDismiss: c.dismiss, child: entry),
          DeskCollectionToolbar(
            heading: homework
                ? l.assessment('submissions')
                : l.assessment(r.status),
            summary: detail.item.completion ?? l.resultCount(r.students.length),
            primary: canSubmit
                ? FilledButton(
                    onPressed: () => c.action('submit-marks'),
                    child: Text(l.assessment('submit-marks')),
                  )
                : detail.entry
                ? FilledButton(
                    onPressed: () => detail.action('grade-entry'),
                    child: Text(l.assessment('grade-entry')),
                  )
                : correction
                ? FilledButton(
                    onPressed: () =>
                        c.action('grade-entry', id: r.id, panel: 'correction'),
                    child: Text(l.assessment('request-correction')),
                  )
                : null,
            menu: DeskCollectionMenu(
              label: t('Actions des notes', 'Grade actions'),
              commands: {
                if (canSubmit && detail.entry)
                  l.assessment('grade-entry'): () =>
                      detail.action('grade-entry'),
                if (submit && !canSubmit) l.assessment('submit-marks'): null,
                if (correction && (canSubmit || detail.entry))
                  l.assessment('request-correction'): () =>
                      c.action('grade-entry', id: r.id, panel: 'correction'),
                if (detail.manage)
                  for (final key in [
                    'edit',
                    if (detail.item.row['completedAt'] == null) 'complete',
                    'delete',
                  ])
                    l.assessment(key): () => detail.action(key),
              },
            ),
          ),
          if (!homework)
            Text(t('Révision ${r.revision}', 'Revision ${r.revision}')),
          if (!homework && !r.completed) Text(l.assessment('lockedGrade')),
          if (r.students.isEmpty)
            Text(t('Aucun élève inscrit.', 'No enrolled students.')),
          for (final s in r.students) _StudentGrade(r, s),
          if (!homework) ...[
            DeskCollectionToolbar(
              heading: t('Historique des soumissions', 'Submission history'),
              summary: context.labels.resultCount(history.length),
            ),
            if (history.isEmpty)
              Text(t('Aucune soumission.', 'No submissions.')),
            for (final event in history)
              Text(
                [
                  event['revision'],
                  event['subjectId'],
                  l.timestamp(event['at']),
                  event['reason'],
                ].nonNulls.join(' · '),
              ),
            DeskCollectionToolbar(
              heading: 'Corrections',
              summary: context.labels.resultCount(r.corrections.length),
            ),
            if (r.corrections.isEmpty)
              Text(t('Aucune correction.', 'No corrections.')),
            for (final correction in r.corrections) ...[
              const Divider(height: 1),
              Text(
                "${l.assessment(correction['status'])} · ${correction['reason']}",
                style: context.type.titleSmall,
              ),
              Text(
                "${correction['authorSubjectId']} · ${l.timestamp(correction['createdAt'])}",
              ),
              _Changes(c, correction),
              if (correction['rejectionReason'] != null)
                Text(correction['rejectionReason']),
              if (correction['decidedBy'] != null ||
                  correction['decidedAt'] != null)
                Text(
                  [
                    correction['decidedBy'],
                    l.timestamp(correction['decidedAt']),
                  ].nonNulls.join(' · '),
                ),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(t('Historique', 'History')),
                children: [
                  Text(
                    t(
                      "Révision ${correction['baseRevision']} · Barème ${correction['baseGradingRevision'] ?? '—'}",
                      "Revision ${correction['baseRevision']} · Scale ${correction['baseGradingRevision'] ?? '—'}",
                    ),
                  ),
                  for (final version in rows(
                    correction['revisions'] ?? [],
                  )) ...[
                    Text(
                      "${version['version']} · ${l.timestamp(version['at'])} · ${version['reason']}",
                    ),
                    _Changes(c, version),
                  ],
                ],
              ),
              DeskGroup([
                for (final k in ['approve', 'reject', 'withdraw'])
                  if (c.decision(k, correction))
                    OutlinedButton(
                      onPressed: () =>
                          c.action('$k-correction', id: correction['id']),
                      child: Text(l.assessment('$k-correction')),
                    ),
              ]),
            ],
          ],
        ],
      );
    });
  }
}

class _Changes extends StatelessWidget {
  const _Changes(this.c, this.value);
  final GradingController c;
  final Json value;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final change in rows(value['changes'] ?? []))
        Text(
          "${c.studentName(change['studentId'])} · ${context.labels.mark(change['before'])} → ${context.labels.mark(change['proposed'])}",
        ),
    ],
  );
}

class _StudentGrade extends LView<GradingController> {
  const _StudentGrade(this.review, this.student);
  final MarksReview review;
  final Json student;
  @override
  Widget buildView(BuildContext context, GradingController controller) {
    final c = controller, l = context.labels;
    final String id = student['id'];
    final mark = review.result(id);
    final homework = c.detail.item.homework;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.related,
      children: [
        const Divider(height: 1),
        DeskGroup([
          Text(name(student), style: context.type.titleSmall),
          if (homework) ...[
            Text(l.assessment(mark == null ? 'missing' : submission(mark))),
            if (mark?['createdAt'] != null)
              Text(l.formatDay(mark!['createdAt'])),
          ] else ...[
            Text(l.mark(mark)),
            if (review.conversion(mark) case final Json calc)
              Text(
                "${context.t('Note calculée', 'Calculated grade')} · ${calc['value']} / ${calc['maximum']}",
              ),
            if (c.enter && review.editable(id))
              TextButton(
                onPressed: () => c.action('grade-entry', id: id),
                child: Text(l.assessment('edit')),
              ),
            if (c.enter && review.correctable(id))
              TextButton(
                onPressed: () => c.action('correct-mark', id: mark!['id']),
                child: Text(l.assessment('correct-mark')),
              ),
            if (review.published.contains(mark?['id']))
              const Icon(Icons.lock_outline, size: Desk.icon),
          ],
        ]),
      ],
    );
  }
}

class _Entry extends LScopedView<GradeEntryController> {
  const _Entry({super.key});
  @override
  void onConfigureScope(LevitScope scope) => scope.put<GradeEntryController>(
    () => GradeEntryController(scope.find<GradingController>(), confirmDiscard),
  );
  @override
  Widget buildView(BuildContext context, GradeEntryController controller) {
    final c = controller, t = context.t, l = context.labels;
    final title = l.assessment(c.correcting ? 'request-correction' : c.mode);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        if (!c.available)
          Text(l.assessment('lockedGrade'))
        else ...[
          Text(title, style: context.type.titleMedium),
          if (c.entry) ...[
            Text(
              t(
                "Maximum ${c.review.assessment['maxScore']} · Révision ${c.review.revision}",
                "Maximum ${c.review.assessment['maxScore']} · Revision ${c.review.revision}",
              ),
            ),
            for (final s in c.roster) _GradeRow(s, key: ValueKey(s['id'])),
            LWatch.value(
              c.progress,
              (progress) => Text(
                t(
                  '${progress.saved} enregistrées · ${progress.pending.length} en attente',
                  '${progress.saved} saved · ${progress.pending.length} pending',
                ),
              ),
            ),
          ] else if (c.decision case final row?) ...[
            Text(row['reason']),
            _Changes(c.owner, row),
          ] else
            Text(
              t(
                'La soumission verrouille les notes de cette évaluation.',
                'Submitting locks the grades for this assessment.',
              ),
            ),
          if (c.reasonNeeded)
            TextField(
              controller: c.reason,
              enabled: !c.busy,
              minLines: 2,
              maxLines: 5,
              onChanged: c.explain,
              decoration: InputDecoration(labelText: l.assessment('reason')),
            ),
          if (c.issue != null)
            Text(
              l.assessment(c.issue!),
              style: TextStyle(color: context.colors.error),
            ),
        ],
        DeskGroup([
          if (c.available && c.issue == 'verify')
            FilledButton(
              onPressed: c.busy ? null : c.verify,
              child: Text(t('Vérifier la version', 'Verify revision')),
            )
          else if (c.available)
            LWatch.select(
              () => c.ready,
              (ready) => FilledButton(
                onPressed: ready ? c.save : null,
                child: Text(
                  c.entry && !c.correcting ? t('Enregistrer', 'Save') : title,
                ),
              ),
            ),
          TextButton(
            onPressed: c.busy ? null : c.dismiss,
            child: Text(t('Retour', 'Back')),
          ),
        ]),
      ],
    );
  }
}

class _GradeRow extends LView<GradeEntryController> {
  const _GradeRow(this.student, {super.key});
  final Json student;
  @override
  Widget buildView(BuildContext context, GradeEntryController controller) {
    final c = controller, l = context.labels;
    final String id = student['id'];
    final fields = c.fields(id), draft = c.draft(id);
    final locked = c.busy || c.halted;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.related,
      children: [
        const Divider(height: 1),
        Text(name(student), style: context.type.titleSmall),
        if (c.correcting)
          Text(
            '${context.t("Note officielle", "Official grade")} · ${l.mark(c.review.result(id))}',
          ),
        DeskGroup([
          _Pick(
            context.t('Statut', 'Status'),
            draft.designation,
            {
              for (final key in ['scored', 'absent', 'exempt'])
                key: l.assessment(key),
            },
            locked ? null : (v) => c.change(id, designation: v),
          ),
          if (draft.designation == 'scored')
            SizedBox(
              width: 160,
              child: TextField(
                controller: fields.score,
                focusNode: fields.focus,
                enabled: !locked,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.next,
                onChanged: (v) => c.change(id, score: v),
                onSubmitted: (_) => c.next(id),
                decoration: InputDecoration(
                  labelText: context.t('Note', 'Score'),
                  errorText: c.changed(id) && !c.valid(id)
                      ? context.t('Note invalide', 'Invalid score')
                      : null,
                ),
              ),
            ),
        ]),
        if (c.correcting)
          TextField(
            controller: fields.notes,
            enabled: !locked,
            onChanged: (v) => c.comment(id, v),
            decoration: InputDecoration(
              labelText: context.t('Commentaire', 'Comment'),
            ),
          ),
      ],
    );
  }
}

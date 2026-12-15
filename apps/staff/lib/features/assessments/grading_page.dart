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
      if (c.mode != null && c.mode != 'account-profile') {
        return _Entry(key: ValueKey((c.mode, c.target, c.page.panel)));
      }
      final homework = detail.item.homework;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.inset,
        children: [
          DeskGroup([
            Text(
              homework ? l.assessment('submissions') : l.assessment(r.status),
              style: context.type.titleMedium,
            ),
            if (detail.item.completion != null) Text(detail.item.completion!),
            if (!homework)
              Text(t('Révision ${r.revision}', 'Revision ${r.revision}')),
            if (c.enter && !homework && r.draft)
              OutlinedButton(
                onPressed: r.allowed('submit')
                    ? () => c.action('submit-marks')
                    : null,
                child: Text(l.assessment('submit-marks')),
              ),
            if (c.enter && r.allowed('requestCorrection'))
              OutlinedButton(
                onPressed: () =>
                    c.action('grade-entry', id: r.id, panel: 'correction'),
                child: Text(l.assessment('request-correction')),
              ),
          ]),
          if (!homework && !r.completed) Text(l.assessment('lockedGrade')),
          if (r.students.isEmpty)
            Text(t('Aucun élève inscrit.', 'No enrolled students.')),
          for (final s in r.students) _StudentGrade(r, s),
          if (!homework) ...[
            Text(
              t('Historique des soumissions', 'Submission history'),
              style: context.type.titleMedium,
            ),
            if (rows(r.assessment['marksReview']?['history'] ?? []).isEmpty)
              Text(t('Aucune soumission.', 'No submissions.')),
            for (final event in rows(
              r.assessment['marksReview']?['history'] ?? [],
            ))
              Text(
                [
                  event['revision'],
                  event['subjectId'],
                  l.timestamp(event['at']),
                  event['reason'],
                ].nonNulls.join(' · '),
              ),
            Text('Corrections', style: context.type.titleMedium),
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
            Text(
              t(
                '${c.saved} enregistrées · ${c.pending.length} en attente',
                '${c.saved} saved · ${c.pending.length} pending',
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
            FilledButton(
              onPressed: c.ready ? c.save : null,
              child: Text(
                c.entry && !c.correcting ? t('Enregistrer', 'Save') : title,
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

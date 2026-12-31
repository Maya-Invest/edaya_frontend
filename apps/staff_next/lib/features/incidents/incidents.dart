import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import '../shared/peeks.dart';
import 'incident.dart';
import 'incident_forms.dart';

class IncidentsPage extends StatelessWidget {
  const IncidentsPage({super.key});

  Future<ListPage> _load(BuildContext context, ListQuery query) async {
    final work = context.work;
    final incidents = await loadIncidents(work);
    var students = const <String, Json>{};
    if (work.can('STUDENT_READ')) {
      students = await studentsOf(work, [
        for (final row in incidents)
          for (final p in row.list('people')) p.s('studentId'),
      ]);
    }
    final all = [
      for (final row in incidents)
        {
          ...row,
          'students': {for (final p in row.list('people')) ?students[p['studentId']]}.toList(),
          'names': {
            for (final p in row.list('people'))
              if (students[p['studentId']] case final s?) personName(s),
          }.join(', '),
        },
    ];
    return ListPage.all(
      all,
      query,
      search: (row) => [row['title'], row['description'], row['names']],
      where: (row) =>
          (query['status'] == null || row['status'] == query['status']) &&
          (query['kind'] == null || row['kind'] == query['kind']) &&
          (query['class'] == null ||
              row['classGroupId'] == query['class'] ||
              row.list('students').any((s) => s['classId'] == query['class'])),
    );
  }

  static bool _can(Workspace work, Json row, String permission) {
    final people = row.list('people');
    if (people.isEmpty) return work.forStudent(permission, '', row.opt('classGroupId'));
    final classes = {for (final s in row.list('students')) s.id: s.opt('classId')};
    return people.every(
      (p) => work.forStudent(
        permission,
        p.s('studentId'),
        row.opt('classGroupId') ?? classes[p['studentId']],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    return ListBench(
      base: '/school/events',
      title: t('Incidents', 'Incidents'),
      byPath: true,
      panelWidth: 520,
      topics: const ['incidents'],
      load: (query) => _load(context, query),
      search: t('Student or what happened', 'Élève ou faits'),
      labelOf: incidentTitle,
      emptyTitle: t('No incident recorded', 'Aucun incident enregistré'),
      emptyIcon: Icons.sentiment_satisfied_outlined,
      actions: (context, bench, _) => [
        if (work.can('DISCIPLINE_CREATE'))
          FilledButton.icon(
            onPressed: bench.create,
            icon: const Icon(Icons.add, size: 18),
            label: Text(t('Report an incident', 'Signaler un incident')),
          ),
      ],
      filters: (context, bench) => [
        ChoiceFilter<String>(
          label: t('Status', 'Statut'),
          value: bench.filterOrNull('status'),
          options: {
            for (final s in const ['open', 'resolved', 'cancelled']) s: IncidentStatus.name(s, t),
          },
          onChanged: (value) => bench.setFilter({'status': value}),
        ),
        ChoiceFilter<String>(
          label: t('Kind', 'Nature'),
          value: bench.filterOrNull('kind'),
          options: {for (final kind in incidentKinds) kind: incidentKind(kind, t)},
          onChanged: (value) => bench.setFilter({'kind': value}),
        ),
        ClassFilter(bench),
      ],
      columns: [
        Col(
          label: t('What happened', 'Faits'),
          flex: 3,
          cell: (_, row) => TwoLine(incidentTitle(row), row.opt('names')),
        ),
        Col(
          label: t('Date', 'Date'),
          width: 120,
          from: 560,
          cell: (_, row) => Cell(lang.date(row.day('date'))),
        ),
        Col(
          label: t('Kind', 'Nature'),
          width: 110,
          cell: (_, row) =>
              StatusPill(incidentKind(row.opt('kind'), t), tone: incidentTone(row.opt('kind'))),
        ),
        Col(
          label: t('Status', 'Statut'),
          width: 110,
          from: 480,
          cell: (_, row) => IncidentStatus(row.opt('status')),
        ),
      ],
      csvName: 'incidents',
      csv: [
        (t('Date', 'Date'), (r) => r.day('date')),
        (t('Students', 'Élèves'), (r) => r['names']),
        (t('Kind', 'Nature'), (r) => incidentKind(r.opt('kind'), t)),
        (t('Status', 'Statut'), (r) => IncidentStatus.name(r.opt('status'), t)),
        (t('What happened', 'Faits'), incidentTitle),
      ],
      panel: (context, bench, id, row) {
        if (id == null) return bench.action == 'new' ? incidentForm(context, bench) : null;
        if (row == null) return MissingRecord(bench);
        final open = row['status'] == 'open';
        return switch (bench.action) {
              'edit' when _can(work, row, 'DISCIPLINE_MANAGE') => incidentForm(
                context,
                bench,
                incident: row,
              ),
              'resolve' when open && _can(work, row, 'DISCIPLINE_VALIDATE') => ResolveIncident(
                bench,
                row,
                {for (final s in row.list('students')) s.id: personName(s)},
              ),
              _ => null,
            } ??
            _Incident(bench, row, can: (permission) => _can(work, row, permission));
      },
    );
  }
}

/// Classes to narrow a list with. Nothing shows without the right to see them.
class ClassFilter extends StatelessWidget {
  const ClassFilter(this.bench, {super.key, this.field = 'class'});
  final Bench bench;
  final String field;

  @override
  Widget build(BuildContext context) => !context.can('CLASS_READ')
      ? const SizedBox.shrink()
      : Reads<List<Json>>(
          topics: const ['classes'],
          load: context.book.classes,
          waiting: const SizedBox.shrink(),
          failed: (_, _, _) => const SizedBox.shrink(),
          builder: (context, classes) => ChoiceFilter<String>(
            label: context.t('Class', 'Classe'),
            value: bench.filterOrNull(field),
            options: {for (final c in classes) c.id: c.s('name')},
            onChanged: (value) => bench.setFilter({field: value}),
          ),
        );
}

class _Incident extends StatelessWidget {
  const _Incident(this.bench, this.row, {required this.can});
  final Bench bench;
  final Json row;
  final bool Function(String permission) can;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = context.lang;
    final work = context.work;
    final open = row['status'] == 'open';
    final students = {for (final s in row.list('students')) s.id: s};
    return Inspector(
      cards: true,
      title: incidentTitle(row),
      subtitle: Text(lang.longDay(row.day('date'))),
      status: [
        StatusPill(incidentKind(row.opt('kind'), t), tone: incidentTone(row.opt('kind'))),
        IncidentStatus(row.opt('status')),
      ],
      onClose: bench.close,
      actions: [
        if (open && can('DISCIPLINE_VALIDATE'))
          FilledButton(
            onPressed: () => bench.act('resolve'),
            child: Text(t('Close incident', 'Clore')),
          ),
        if (can('DISCIPLINE_MANAGE')) ...[
          OutlinedButton(onPressed: () => bench.act('edit'), child: Text(t('Edit', 'Modifier'))),
          TextButton(onPressed: () => _remove(context), child: Text(t('Delete', 'Supprimer'))),
        ],
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionCard(
            t('What happened', 'Les faits'),
            children: [
              SelectableText(row.s('description')),
              if (row.opt('reporterId') case final reporter? when work.can('STAFF_READ'))
                Reads<Json>(
                  key: ValueKey(('reporter', reporter)),
                  load: () => work.client.staffMembers.get(reporter),
                  waiting: const SizedBox.shrink(),
                  failed: (_, _, _) => const SizedBox.shrink(),
                  builder: (context, person) => Padding(
                    padding: const EdgeInsets.only(top: Gap.md),
                    child: Text(
                      t('Reported by ${personName(person)}', 'Signalé par ${personName(person)}'),
                      style: context.type.bodySmall,
                    ),
                  ),
                ),
            ],
          ),
          SectionCard(
            t('Students', 'Élèves'),
            children: [
              if (row.list('people').isEmpty)
                Text(t('Nobody is linked.', 'Personne n’est lié.'))
              else
                Ruled(gap: 0, [
                  for (final p in row.list('people'))
                    if (students[p['studentId']] case final student?)
                      PersonLink(
                        student,
                        kind: 'student',
                        detail: [incidentRole(p.opt('role'), t), ?p.opt('notes')].join(' · '),
                      )
                    else
                      Text(t('A student you cannot open', 'Un élève hors de votre accès')),
                ]),
            ],
          ),
          Reads<Json>(
            key: ValueKey(row.id),
            topics: const ['incidents'],
            load: () => work.client.runQuery('get-incident-sanctions', {'incidentId': row.id}),
            waiting: const SizedBox.shrink(),
            builder: (context, data) {
              final names = namesOf(data.list('actions'));
              final given = data.list('sanctions');
              if (given.isEmpty) return const SizedBox.shrink();
              return SectionCard(
                t('Measures', 'Mesures'),
                children: [
                  Ruled(gap: 4, [
                    for (final s in given)
                      Row(
                        children: [
                          Expanded(
                            child: TwoLine(
                              names[s['disciplinaryActionId']] ?? t('Measure', 'Mesure'),
                              [
                                if (students[s['studentId']] case final p?) personName(p),
                                if (s['startsAt'] != null) lang.date(s.day('startsAt')),
                                if (s['endsAt'] != null) '→ ${lang.date(s.day('endsAt'))}',
                                ?s.opt('notes'),
                              ].join(' · '),
                            ),
                          ),
                          if (can('DISCIPLINE_VALIDATE') &&
                              (s.opt('status') ?? 'active') == 'active')
                            Popover(
                              width: 240,
                              anchor: (context, toggle, _) => TextButton(
                                onPressed: toggle,
                                child: Text(t('Under way', 'En cours')),
                              ),
                              content: (context, close) => Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (final (status, label) in [
                                    ('completed', t('Mark as done', 'Marquer comme effectuée')),
                                    ('cancelled', t('Cancel it', 'L’annuler')),
                                  ])
                                    PopoverOption(
                                      label: label,
                                      onTap: () {
                                        close();
                                        _measure(context, s.id, status);
                                      },
                                    ),
                                ],
                              ),
                            )
                          else
                            StatusPill(switch (s['status']) {
                              'completed' => t('Done', 'Effectuée'),
                              'cancelled' => t('Cancelled', 'Annulée'),
                              _ => t('Under way', 'En cours'),
                            }),
                        ],
                      ),
                  ]),
                ],
              );
            },
          ),

          if (row.opt('resolutionNotes') case final note?)
            SectionCard(t('Decision', 'Décision'), children: [SelectableText(note)]),
          if (open && can('DISCIPLINE_VALIDATE'))
            SectionCard(
              t('Reported by a teacher?', 'Signalé par un enseignant ?'),
              children: [
                Text(
                  t(
                    'Taking it over stops the teacher from changing it while you handle it.',
                    'La prise en charge empêche l’enseignant de le modifier pendant que vous le traitez.',
                  ),
                  style: context.type.bodySmall,
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: AsyncButton(
                    label: t('Take over', 'Prendre en charge'),
                    onPressed: () => runNow(context, () async {
                      try {
                        await context.session.run('take-over-teacher-incident', {
                          'incidentId': row.id,
                        }, touches: incidentTouches);
                      } catch (error) {
                        if (!missing(error)) rethrow;
                        throw Refusal(
                          t(
                            'This incident was not reported by a teacher.',
                            'Cet incident n’a pas été signalé par un enseignant.',
                          ),
                        );
                      }
                    }, done: t('You are handling it.', 'Vous le prenez en charge.')),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  static void _measure(BuildContext context, String id, String status) => runNow(
    context,
    () => context.session.run('update-student-disciplinary-action-status', {
      'studentDisciplinaryActionId': id,
      'status': status,
    }, touches: incidentTouches),
    done: context.t('Measure updated.', 'Mesure mise à jour.'),
  );

  Future<void> _remove(BuildContext context) async {
    final t = context.t;
    final sure = await confirm(
      context,
      title: t('Delete this incident?', 'Supprimer cet incident ?'),
      detail: t(
        'It disappears from every student’s file, with its measures. This cannot be undone.',
        'Il disparaît de la fiche de chaque élève, avec ses mesures. C’est irréversible.',
      ),
      action: t('Delete', 'Supprimer'),
      danger: true,
    );
    if (!sure || !context.mounted) return;
    final gone = await runNow(
      context,
      () =>
          context.session.run('remove-incident', {'incidentId': row.id}, touches: incidentTouches),
      done: t('Incident deleted.', 'Incident supprimé.'),
    );
    if (gone) bench.close();
  }
}

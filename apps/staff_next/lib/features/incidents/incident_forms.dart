import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import '../shared/lookups.dart';
import 'incident.dart';

const incidentTouches = ['incidents'];

/// What happened. The same form records and corrects an incident.
Widget incidentForm(
  BuildContext context,
  Bench bench, {
  Json? incident,

  /// Set when it is written from a student's own file.
  Json? student,
  String? classId,
}) {
  final t = context.t;
  final lang = context.lang;
  final work = context.work;
  final session = context.session;
  final today = schoolToday(work);
  // The class of each student found, so a lesson can be named.
  final placed = <String, String?>{if (student != null) student.id: classId};

  String? groupOf(FormValues values) {
    if (incident != null) return incident.opt('classGroupId');
    if (student != null) return classId;
    final picked = values['students'];
    return picked is Map && picked.isNotEmpty ? placed[picked.keys.first] : null;
  }

  return FormPanel.on(
    bench,
    title: incident == null
        ? t('Report an incident', 'Signaler un incident')
        : t('Edit incident', 'Modifier l’incident'),
    subtitle: student == null ? null : Text(personName(student)),
    submit: incident == null ? t('Report', 'Signaler') : t('Save', 'Enregistrer'),
    done: incident == null
        ? t('Incident recorded.', 'Incident enregistré.')
        : t('Saved.', 'Enregistré.'),
    draft: 'incident-${incident?.id ?? student?.id ?? 'new'}',
    allowUnchanged: incident == null,
    items: [
      if (incident == null && student == null)
        ManyItem(
          'students',
          t('Students involved', 'Élèves concernés'),
          min: 1,
          search: (text) async {
            final data = await work.client.runGetQuery('/core/directory/students', {
              'q': text.trim().isEmpty ? null : text.trim(),
              'offset': 0,
              'limit': 30,
            });
            return [
              for (final row in data.list('rows'))
                if (work.forStudent('DISCIPLINE_CREATE', row.id, row.opt('classId')))
                  () {
                    placed[row.id] = row.opt('classId');
                    return Pick(row.id, personName(row), row.opt('identifier'));
                  }(),
            ];
          },
        ),
      ChoiceItem(
        'kind',
        t('Kind', 'Nature'),
        initial: incident?.opt('kind') ?? 'minor_infraction',
        options: {for (final kind in incidentKinds) kind: incidentKind(kind, t)},
      ),
      TextItem(
        'title',
        t('In a few words', 'En quelques mots'),
        initial: incident?.s('title') ?? '',
        max: 200,
      ),
      TextItem(
        'description',
        t('What happened', 'Ce qui s’est passé'),
        initial: incident?.s('description') ?? '',
        lines: 6,
        max: 5000,
      ),
      DateItem('date', t('Date', 'Date'), initial: incident?.day('date') ?? today, last: today),
      PickItem(
        'lesson',
        t('During a lesson', 'Pendant un cours'),
        required: false,
        initial: incident?.s('lessonSessionId') ?? '',
        initialLabel: incident?.opt('lessonSessionId') == null
            ? null
            : t('The lesson recorded', 'Le cours enregistré'),
        placeholder: t('Not during a lesson', 'Hors cours'),
        when: (v) => groupOf(v) != null,
        search: (text) async {
          final group =
              incident?.opt('classGroupId') ?? classId ?? placed.values.nonNulls.firstOrNull;
          if (group == null) return const [];
          final data = await work.client.runGetQuery('/core/staff/incidents/lesson-options', {
            'classGroupId': group,
            'q': text.trim().isEmpty ? null : text.trim(),
            'selectedId': incident?.opt('lessonSessionId'),
          });
          return [
            for (final row in data.list('items'))
              Pick(
                row.id,
                row.s('displayLabel'),
                lang.dateTime(schoolTime(work, row.opt('startsAt'))),
              ),
          ];
        },
      ),
    ],
    onSubmit: (values) async {
      final fields = {
        'title': values.s('title'),
        'description': values.s('description'),
        'kind': values['kind'],
        'date': values.s('date'),
        'lessonSessionId': values.opt('lesson'),
      };
      if (incident != null) {
        await session.run('update-incident', {
          'incidentId': incident.id,
          ...fields,
        }, touches: incidentTouches);
        return;
      }
      final id = values.s(PanelForm.identity);
      if (student == null) bench.opensNext(id);
      final people = student != null
          ? [student.id]
          : [...(values['students']! as Map).keys.cast<String>()];
      final at = session.momentOf(id);
      await session.once('incident-$id', () async {
        await session.run('record-incident', {
          'id': id,
          'schoolId': work.schoolId,
          'classGroupId': ?groupOf(values),
          ...fields,
          'createdAt': at,
        }, touches: incidentTouches);
      });
      try {
        for (final person in people) {
          await session.once('incident-$id-$person', () async {
            await session.run('add-student-involvement', {
              'id': 'involv-$id-$person',
              'incidentId': id,
              'studentId': person,
              'role': 'subject',
              'createdAt': at,
            }, touches: incidentTouches);
          });
        }
      } catch (error) {
        throw Refusal(
          t(
            'The incident is recorded but not every student is linked to it yet. Send again to finish. ${describeError(error, t)}',
            'L’incident est enregistré mais tous les élèves n’y sont pas encore liés. Envoyez à nouveau pour terminer. ${describeError(error, t)}',
          ),
        );
      }
    },
  );
}

/// The decision: who was involved and how, and what follows for each.
class ResolveIncident extends StatelessWidget {
  const ResolveIncident(this.bench, this.incident, this.names, {super.key});
  final Bench bench;
  final Json incident;
  final Map<String, String> names;

  @override
  Widget build(BuildContext context) {
    final work = context.work;
    return FormRead<List<Json>>(
      bench,
      load: () => work.client.disciplinaryActions.listAll({'schoolId': work.schoolId}),
      builder: (context, measures) {
        final t = context.t;
        final positive = incident['kind'] == 'positive';
        final usable = [
          for (final m in measures)
            if ((m['kind'] == 'reward') == positive) m,
        ];
        final adds = work.can('DISCIPLINE_CREATE');
        return FormPanel.on(
          bench,
          title: t('Close the incident', 'Clore l’incident'),
          subtitle: Text(incidentTitle(incident)),
          submit: t('Close incident', 'Clore'),
          done: t('Incident closed.', 'Incident clos.'),
          draft: 'resolve-${incident.id}',
          items: [
            CustomItem(
              'people',
              t('Students and outcome', 'Élèves et suites'),
              initial: [
                for (final link in incident.list('people'))
                  {
                    'id': link.id,
                    'studentId': link['studentId'],
                    'name': names[link['studentId']] ?? '',
                    'role': link.opt('role') ?? 'subject',
                    'notes': link.s('notes'),
                  },
              ],
              check: (value) {
                final people = rows(value);
                if (people.isEmpty) {
                  return t('Add at least one student.', 'Ajoutez au moins un élève.');
                }
                for (final row in people) {
                  final from = row.opt('from'), to = row.opt('to');
                  if (from != null && to != null && from.compareTo(to) > 0) {
                    return t(
                      'For ${row['name']}, the end comes before the start.',
                      'Pour ${row['name']}, la fin précède le début.',
                    );
                  }
                }
                return null;
              },
              builder: (context, value, onChanged, _) => _People(
                rows(value),
                measures: {for (final m in usable) m.id: m},
                mayAdd: adds,
                mayEdit: work.can('DISCIPLINE_MANAGE'),
                onChanged: onChanged,
              ),
            ),
            TextItem(
              'resolution',
              t('What was decided', 'Ce qui a été décidé'),
              initial: incident.s('resolutionNotes'),
              required: false,
              lines: 4,
              max: 5000,
            ),
          ],
          onSubmit: (values) {
            final session = context.session;
            final at = session.momentOf(values.s(PanelForm.identity));
            final people = rows(values['people']);
            return session.run('resolve-incident-with-outcomes', {
              'incidentId': incident.id,
              'resolutionNotes': ?values.opt('resolution'),
              'involvedStudents': [
                for (final row in people)
                  {
                    'id': row.opt('id') ?? 'involv-${incident.id}-${row['studentId']}',
                    'studentId': row['studentId'],
                    'role': row['role'],
                    'notes': row.opt('notes'),
                    'createdAt': at,
                  },
              ],
              if (people.any((row) => row.opt('measure') != null))
                'sanctions': [
                  for (final (i, row) in people.where((r) => r.opt('measure') != null).indexed)
                    {
                      'id': 'sda-${incident.id}-${row['studentId']}-$i',
                      'studentId': row['studentId'],
                      'disciplinaryActionId': row['measure'],
                      'startsAt': ?row.midnight('from'),
                      'endsAt': ?row.midnight('to'),
                      'notes': row.opt('measureNotes'),
                      'createdAt': at,
                    },
                ],
            }, touches: incidentTouches);
          },
        );
      },
    );
  }
}

class _People extends StatelessWidget {
  const _People(
    this.people, {
    required this.measures,
    required this.mayAdd,
    required this.mayEdit,
    required this.onChanged,
  });
  final List<Json> people;
  final Map<String, Json> measures;
  final bool mayAdd, mayEdit;
  final ValueChanged<Object?> onChanged;

  void _set(int at, Json change) => onChanged([
    for (final (i, row) in people.indexed) i == at ? {...row, ...change} : row,
  ]);

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final work = context.work;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, row) in people.indexed)
          Padding(
            key: ValueKey(row['studentId']),
            padding: const EdgeInsets.only(bottom: Gap.md),
            child: Surface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(row.s('name'), style: context.type.titleSmall)),
                      if (row.opt('id') == null)
                        IconButton(
                          tooltip: t('Remove ${row['name']}', 'Retirer ${row['name']}'),
                          onPressed: () => onChanged([
                            for (final (j, r) in people.indexed)
                              if (j != i) r,
                          ]),
                          icon: const Icon(Icons.close, size: 18),
                        ),
                    ],
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Segmented<String>(
                      value: row.s('role'),
                      options: {
                        for (final role in const ['subject', 'witness', 'victim'])
                          role: incidentRole(role, t),
                      },
                      onChanged: row.opt('id') != null && !mayEdit
                          ? null
                          : (role) => _set(i, {'role': role}),
                    ),
                  ),
                  const SizedBox(height: Gap.sm),
                  _Text(
                    label: t('About this student', 'À propos de cet élève'),
                    value: row.s('notes'),
                    enabled: row.opt('id') == null || mayEdit,
                    onChanged: (value) => _set(i, {'notes': value}),
                  ),
                  if (measures.isNotEmpty) ...[
                    const SizedBox(height: Gap.sm),
                    PickField(
                      label: t('Measure', 'Mesure'),
                      placeholder: t('None', 'Aucune'),
                      value: measures[row['measure']]?.s('name'),
                      search: searchIn([for (final m in measures.values) Pick(m.id, m.s('name'))]),
                      onChanged: (pick) => _set(i, {'measure': pick?.id}),
                    ),
                    if (row.opt('measure') != null) ...[
                      const SizedBox(height: Gap.sm),
                      Row(
                        children: [
                          Expanded(
                            child: _Day(
                              t('From', 'Du'),
                              row.s('from'),
                              (value) => _set(i, {'from': value}),
                            ),
                          ),
                          const SizedBox(width: Gap.md),
                          Expanded(
                            child: _Day(
                              t('To', 'Au'),
                              row.s('to'),
                              (value) => _set(i, {'to': value}),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: Gap.sm),
                      _Text(
                        label: t('Details of the measure', 'Précisions sur la mesure'),
                        value: row.s('measureNotes'),
                        onChanged: (value) => _set(i, {'measureNotes': value}),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        if (measures.isEmpty)
          Text(
            t(
              'To give a reward or a sanction, add it first in Set-up.',
              'Pour donner une récompense ou une sanction, créez-la d’abord dans Configuration.',
            ),
            style: context.type.bodySmall,
          ),
        if (mayAdd)
          PickField(
            placeholder: t('Add a student', 'Ajouter un élève'),
            search: (text) => findStudents(
              work,
              text,
              where: (row) =>
                  !people.any((p) => p['studentId'] == row.id) &&
                  work.forStudent('DISCIPLINE_CREATE', row.id, row.opt('classId')),
            ),
            onChanged: (pick) {
              if (pick == null) return;
              onChanged([
                ...people,
                {'studentId': pick.id, 'name': pick.label, 'role': 'subject', 'notes': ''},
              ]);
            },
          ),
      ],
    );
  }
}

class _Text extends StatefulWidget {
  const _Text({
    required this.label,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });
  final String label, value;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  State<_Text> createState() => _TextState();
}

class _TextState extends State<_Text> with LevitStateMixin {
  late final _text = own(TextEditingController(text: widget.value));

  @override
  Widget build(BuildContext context) => TextField(
    controller: _text,
    enabled: widget.enabled,
    minLines: 1,
    maxLines: 4,
    decoration: InputDecoration(labelText: widget.label),
    onChanged: widget.onChanged,
  );
}

class _Day extends StatelessWidget {
  const _Day(this.label, this.value, this.onChanged);
  final String label, value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: context.type.labelMedium),
      const SizedBox(height: 4),
      Semantics(
        label: label,
        child: DateField(value: value, onChanged: onChanged),
      ),
    ],
  );
}

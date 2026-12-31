import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/widgets.dart';

import '../../core/scope.dart';

const incidentKinds = ['positive', 'minor_infraction', 'major_infraction', 'emergency'];

String incidentKind(String? kind, String Function(String, String) t) => switch (kind) {
  'positive' => t('Positive', 'Positif'),
  'minor_infraction' => t('Minor', 'Mineur'),
  'major_infraction' => t('Serious', 'Grave'),
  'emergency' => t('Emergency', 'Urgence'),
  _ => kind ?? '—',
};

Tone incidentTone(String? kind) => switch (kind) {
  'positive' => Tone.ok,
  'major_infraction' => Tone.warn,
  'emergency' => Tone.danger,
  _ => Tone.neutral,
};

String incidentRole(String? role, String Function(String, String) t) => switch (role) {
  'witness' => t('Witness', 'Témoin'),
  'victim' => t('Victim', 'Victime'),
  _ => t('Involved', 'Concerné'),
};

String incidentTitle(Json row) => row.opt('title') ?? row.s('description').split('\n').first;

class IncidentStatus extends StatelessWidget {
  const IncidentStatus(this.status, {super.key});
  final String? status;

  static String name(String? status, String Function(String, String) t) => switch (status) {
    'resolved' => t('Closed', 'Clos'),
    'cancelled' => t('Cancelled', 'Annulé'),
    _ => t('Open', 'Ouvert'),
  };

  @override
  Widget build(BuildContext context) => StatusPill(
    name(status, context.t),
    tone: switch (status) {
      'resolved' || 'cancelled' => Tone.neutral,
      _ => Tone.warn,
    },
  );
}

/// Reads linked records in groups the server accepts.
Future<List<Json>> inBatches(
  Iterable<String> ids,
  Future<List<Json>> Function(List<String> ids) read,
) async {
  final wanted = ids.toSet().toList();
  final found = <Json>[];
  for (var i = 0; i < wanted.length; i += 70) {
    found.addAll(await read(wanted.skip(i).take(70).toList()));
  }
  return found;
}

/// Incidents with who took part. For one student, only theirs.
Future<List<Json>> loadIncidents(Workspace work, {String? studentId}) async {
  final client = work.client;
  final List<Json> incidents, links;
  if (studentId != null) {
    links = await client.studentIncidentInvolvements.listAll({'studentId': studentId});
    incidents = await inBatches(
      links.map((l) => l.s('incidentId')),
      (ids) => client.incidents.listAll({
        'schoolId': work.schoolId,
        'id': {r'$in': ids},
      }),
    );
  } else {
    incidents = await client.incidents.listAll({'schoolId': work.schoolId});
    links = await inBatches(
      incidents.map((r) => r.id),
      (ids) => client.studentIncidentInvolvements.listAll({
        'incidentId': {r'$in': ids},
      }),
    );
  }
  final people = <String, List<Json>>{};
  for (final link in links) {
    (people[link.s('incidentId')] ??= []).add(link);
  }
  return [
    for (final row in incidents)
      {...row, 'status': row.opt('status') ?? 'open', 'people': people[row.id] ?? const <Json>[]},
  ]..sort((a, b) => b.day('date').compareTo(a.day('date')));
}

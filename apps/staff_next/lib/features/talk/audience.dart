import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/book.dart';
import '../../core/errors.dart';
import '../../core/scope.dart';
import '../shared/lookups.dart';

/// Who an announcement goes to. The key is the kind alone for a whole group,
/// or `kind:id` for one class, level or person.
typedef Audience = Map<String, String>;

const groupKinds = ['school', 'all_guardians', 'all_staff', 'all_students'];

String groupName(String kind, Translate t) => switch (kind) {
  'school' => t('The whole school', 'Toute l’école'),
  'all_guardians' => t('All families', 'Toutes les familles'),
  'all_staff' => t('All staff', 'Tout le personnel'),
  'all_students' => t('All students', 'Tous les élèves'),
  'class_group' => t('Class', 'Classe'),
  'grade_level' => t('Level', 'Niveau'),
  'staff_member' => t('Staff member', 'Membre du personnel'),
  'guardian' => t('Guardian', 'Responsable'),
  'student' => t('Student', 'Élève'),
  _ => kind,
};

String audienceKey(Json target) => switch (target.opt('targetId')) {
  final id? => '${target.s('targetKind')}:$id',
  _ => target.s('targetKind'),
};

({String kind, String? id}) audienceTarget(String key) {
  final at = key.indexOf(':');
  return at < 0 ? (kind: key, id: null) : (kind: key.substring(0, at), id: key.substring(at + 1));
}

/// Whether this person may send to everyone chosen. Classes and levels are
/// checked again by the server against the open year.
bool maySend(Workspace work, Iterable<String> keys) => keys.every((key) {
  final broadcast = work
      .scopes('COMMUNICATION_SEND_BROADCAST')
      .any((scope) => scope is SchoolGrantScope);
  return switch (audienceTarget(key).kind) {
    'class_group' || 'grade_level' => work.can('COMMUNICATION_SEND'),
    _ => broadcast,
  };
});

/// The names behind saved recipients. Those this person may not read keep
/// their kind.
Future<Audience> nameAudience(Workspace work, Book book, List<Json> targets, Translate t) async {
  final people = <String, Set<String>>{};
  for (final row in targets) {
    final id = row.opt('targetId');
    final kind = row.s('targetKind');
    if (id != null && !const {'class_group', 'grade_level'}.contains(kind)) {
      people.putIfAbsent(kind, () => {}).add(id);
    }
  }
  final places = targets.any((row) => row['targetKind'] == 'class_group');
  final levels = targets.any((row) => row['targetKind'] == 'grade_level');
  final names = <String, String>{
    if (places)
      for (final row in await _allowed(book.classes)) 'class_group:${row.id}': row.s('name'),
    if (levels)
      for (final row in await _allowed(book.levels)) 'grade_level:${row.id}': row.s('name'),
    for (final entry in people.entries)
      for (final person in (await peopleOf(work, entry.key, entry.value)).entries)
        '${entry.key}:${person.key}': person.value,
  };
  return {
    for (final row in targets)
      audienceKey(row): names[audienceKey(row)] ?? groupName(row.s('targetKind'), t),
  };
}

/// Names by id. `staff` and `teacher` are the recipient kinds of a delivery.
Future<Map<String, String>> peopleOf(Workspace work, String kind, Iterable<String> ids) async {
  final source = switch (kind) {
    'guardian' => work.client.guardians,
    'student' => work.client.students,
    _ => work.client.staffMembers,
  };
  final wanted = ids.toSet().toList();
  final names = <String, String>{};
  for (var i = 0; i < wanted.length; i += 50) {
    final batch = wanted.skip(i).take(50).toList();
    for (final row in await _allowed(
      () => source.listAll({
        'id': {r'$in': batch},
      }),
    )) {
      names[row.id] = personName(row);
    }
  }
  return names;
}

Future<List<Json>> _allowed(Future<List<Json>> Function() read) async {
  try {
    return await read();
  } on ApiError catch (error) {
    if (error.status != 403) rethrow;
    return const [];
  }
}

/// Chooses whole groups with one click, and classes, levels or people through
/// one search.
class AudienceField extends StatefulWidget {
  const AudienceField({super.key, required this.value, required this.onChanged});
  final Audience value;
  final ValueChanged<Audience> onChanged;

  @override
  State<AudienceField> createState() => _AudienceFieldState();
}

class _AudienceFieldState extends State<AudienceField> {
  Future<List<Json>>? _staff;

  /// Read once. A failed read is tried again at the next search.
  Future<List<Json>> _colleagues(Workspace work) async {
    try {
      return await (_staff ??= _allowed(
        () => work.client.staffMembers.listAll({'schoolId': work.schoolId, 'accountKind': 'human'}),
      ));
    } catch (_) {
      _staff = null;
      rethrow;
    }
  }

  Future<List<Pick>> _find(String text) async {
    final t = context.lang.t;
    final work = context.work;
    final book = context.book;
    bool fits(String name) => plain(name).contains(plain(text.trim()));
    final (levels, classes, staff, guardians, students) = await (
      _allowed(book.levels),
      _allowed(book.classes),
      _colleagues(work),
      _people(() => findGuardians(work, text), text),
      _people(() => findStudents(work, text), text),
    ).wait;
    Iterable<Pick> of(String kind, Iterable<(String, String)> rows) => [
      for (final (id, name) in rows)
        if (!widget.value.containsKey('$kind:$id')) Pick('$kind:$id', name, groupName(kind, t)),
    ];
    return [
      ...of('grade_level', [
        for (final row in levels)
          if (fits(row.s('name'))) (row.id, row.s('name')),
      ]),
      ...of('class_group', [
        for (final row in classes)
          if (fits(row.s('name'))) (row.id, row.s('name')),
      ]),
      if (text.trim().isNotEmpty) ...[
        ...of('staff_member', [
          for (final row in staff)
            if (fits(personName(row))) (row.id, personName(row)),
        ]),
        ...of('guardian', [for (final pick in guardians) (pick.id, pick.label)]),
        ...of('student', [for (final pick in students) (pick.id, pick.label)]),
      ],
    ].take(40).toList();
  }

  static Future<List<Pick>> _people(Future<List<Pick>> Function() read, String text) async {
    if (text.trim().isEmpty) return const [];
    try {
      return await read();
    } on ApiError catch (error) {
      if (error.status != 403) rethrow;
      return const [];
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final value = widget.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final kind in groupKinds)
              FilterChip(
                label: Text(groupName(kind, t)),
                selected: value.containsKey(kind),
                onSelected: (on) => widget.onChanged(
                  on ? {...value, kind: groupName(kind, t)} : ({...value}..remove(kind)),
                ),
              ),
          ],
        ),
        const SizedBox(height: Gap.sm),
        ManyField(
          search: _find,
          value: {
            for (final e in value.entries)
              if (e.key.contains(':')) e.key: e.value,
          },
          onChanged: (picked) => widget.onChanged({
            for (final e in value.entries)
              if (!e.key.contains(':')) e.key: e.value,
            ...picked,
          }),
        ),
      ],
    );
  }
}

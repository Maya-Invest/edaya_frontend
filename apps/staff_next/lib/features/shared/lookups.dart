import 'package:edaya_workbench/edaya_workbench.dart';

import '../../core/scope.dart';

/// Searches used by forms that link people together.

Future<List<Pick>> findStudents(
  Workspace work,
  String text, {
  String? classId,
  Map<String, String> classes = const {},
  bool Function(Json row)? where,
}) async {
  final data = await work.client.runGetQuery('/core/directory/students', {
    'q': text.trim().isEmpty ? null : text.trim(),
    'classGroupId': classId,
    'limit': 30,
    'offset': 0,
  });
  return [
    for (final row in data.list('rows'))
      if (where?.call(row) ?? true)
        Pick(
          row.id,
          personName(row),
          [?row.opt('identifier'), ?classes[row['classId']]].join(' · '),
        ),
  ];
}

Future<List<Pick>> findGuardians(
  Workspace work,
  String text, {
  Set<String> without = const {},
}) async {
  final data = await work.client.runGetQuery('/core/directory/guardians', {
    'q': text.trim().isEmpty ? null : text.trim(),
    'limit': 30,
    'offset': 0,
  });
  return [
    for (final row in data.list('guardiansRaw'))
      if (!without.contains(row.id))
        Pick(row.id, personName(row), row.opt('phone') ?? row.opt('email')),
  ];
}

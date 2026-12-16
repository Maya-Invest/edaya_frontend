import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/features/permission_profiles/permission_profile_service.dart';
import 'staff_records.dart';

const resourceKinds = {'grade_level', 'class_group', 'student', 'subject'};

String scopeKey(Json row) => [
  'kind',
  'grain',
  'gradeLevelId',
  'classGroupId',
  'subjectId',
  'studentId',
].map((k) => row[k] ?? '').join('|');

class ScopePolicy {
  ScopePolicy(this.grains, this.requireClass);
  final Set<String> grains;
  final bool requireClass;
  static String grain(Json row) =>
      row['kind'] == 'all' ? row['grain'] : row['kind'];
  bool valid(List<Json> selections) {
    final seen = <String>{};
    final all = <String>{};
    final individuals = <String>{};
    for (final row in selections) {
      final key = grain(row);
      if (!grains.contains(key)) return false;
      if (row['kind'] == 'all') {
        if (!all.add(key) || key == 'subject' && requireClass) return false;
        continue;
      }
      individuals.add(key);
      bool has(String k) => row[k] is String && (row[k] as String).isNotEmpty;
      final valid = switch (key) {
        'grade_level' => has('gradeLevelId'),
        'class_group' => has('classGroupId'),
        'student' => has('studentId'),
        'subject' =>
          has('gradeLevelId') &&
              (!requireClass || has('classGroupId')) &&
              row['classGroupId'] != '' &&
              row['subjectId'] != '',
        _ => false,
      };
      if (!valid ||
          !seen.add(
            [
              key,
              row['gradeLevelId'],
              row['classGroupId'],
              row['subjectId'],
              row['studentId'],
            ].join('|'),
          )) {
        return false;
      }
    }
    return all.intersection(individuals).isEmpty;
  }
}

class StaffAccess {
  StaffAccess(this.profiles, this.policies, [this.assignable = const {}]);
  final Set<String> assignable;
  final Map<String, PermissionProfile> profiles;
  final Map<String, Json> policies;
  ScopePolicy policy(Iterable<String> permissions) {
    final resources = [
      for (final code in permissions)
        if (policies[code]?['mode'] == 'resources') policies[code]!,
    ];
    final grains = resources
        .expand((row) => (row['allowedKinds'] as List).cast<String>())
        .where(resourceKinds.contains)
        .toSet();
    final subjects = resources.where(
      (row) => (row['allowedKinds'] as List).contains('subject'),
    );
    return ScopePolicy(
      grains,
      subjects.isNotEmpty &&
          subjects.every((row) => row['subjectClassRequired'] == true),
    );
  }

  static Future<StaffAccess> load(Workspace work) async {
    final (records, catalog) = await (
      work.client.staffPermissionProfiles.listAll({'schoolId': work.schoolId}),
      work.client.requestRoute<Json>(
        'GET',
        '/core/authorization/permission-catalog',
      ),
    ).wait;
    return StaffAccess(
      {
        for (final row in records)
          row['id']: PermissionProfile(row, work.schoolId),
      },
      {
        for (final row in rows(catalog['items']))
          row['permission']: row['scopePolicy'] as Json,
      },
      {
        for (final row in rows(catalog['items']))
          if (row['staffAssignable'] == true) row['permission'] as String,
      },
    );
  }

  static Future<List<String>> roles(Workspace work) async {
    try {
      final records = await work.client.staffRoles.listAll({
        'schoolId': work.schoolId,
      });
      final roles = {
        for (final role in records)
          if (role['schoolId'] == work.schoolId && role['isActive'] == true)
            (standardRoles.contains(role['shortName'])
                    ? role['shortName']
                    : role['name'])
                as String,
      };
      if (roles.isNotEmpty) return roles.toList();
    } on ApiError catch (error) {
      if (error.status != 403) rethrow;
    }
    return standardRoles;
  }
}

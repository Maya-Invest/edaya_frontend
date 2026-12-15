import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/common/models/class_context.dart';
export 'package:edaya_staff/common/models/class_context.dart';

class TeachingSubject {
  TeachingSubject(
    Json row,
    Json subject,
    this.category,
    this.instructors,
    num estimated,
  ) : id = row['id'],
      subjectId = subject['id'],
      title = subject['name'],
      code = subject['shortName'] ?? '',
      optional = subject['isOptional'] == true,
      offered = row['isOffered'] ?? true,
      revision = row['participationRevision'] ?? 0,
      percentage = ((row['completedPercentage'] as num?) ?? 0).clamp(0, 100),
      hours = (row['periodsPerWeek'] ?? 0) > 0
          ? row['periodsPerWeek']
          : estimated;
  final String id, subjectId, title, category, code, instructors;
  final num percentage, hours;
  final bool offered, optional;
  final int revision;
  bool matches(String query, String language) => [
    title,
    code,
    category,
    instructors,
    catalogLabel(title, language),
    catalogLabel(category, language),
  ].join(' ').toLowerCase().contains(query.trim().toLowerCase());
}

typedef TeachingData = ({ClassContext group, List<TeachingSubject> subjects});

class ClassTeachingService {
  ClassTeachingService(this.group);
  final ClassContext group;
  Workspace get work => group.work;
  Future<List<Json>> _optional(Future<List<Json>> future) async {
    try {
      return await future;
    } on ApiError catch (e) {
      if (e.status == 403) return [];
      rethrow;
    }
  }

  bool read(String? subjectId) =>
      ['ACADEMIC_PROGRAM_READ', 'CLASS_LOGBOOK_READ'].any(
        (key) => group.allows(
          key,
          subject: subjectId,
          anySubject: subjectId == null,
        ),
      );
  Future<List<TeachingSubject>> load() async {
    if (!read(null)) throw ApiError(403, null);
    final api = work.client;
    final offerings = await api.classSubjects.listAll({
      'classGroupId': group.id,
    });
    final visible = offerings
        .where((r) => r['classGroupId'] == group.id && read(r['subjectId']))
        .toList();
    if (visible.isEmpty) return [];
    final ids = visible.map((r) => r['subjectId'] as String).toSet().toList();
    final keys = visible.map((r) => r['id'] as String).toList();
    final staff = work.can('STAFF_READ') || work.can('ACCESS_CONTROL_READ');
    final (subjects, categories, chapters, assignments) = await (
      api.subjects.listAll({
        'id': {r'$in': ids},
      }),
      _optional(api.subjectCategories.listAll({'schoolId': work.schoolId})),
      _optional(
        api.subjectMatters.listAll({
          'subjectId': {r'$in': ids},
        }),
      ),
      staff
          ? _optional(
              api.teacherAssignments.listAll({
                'classSubjectId': {r'$in': keys},
                'academicYearId': work.yearId,
                'status': 'active',
              }),
            )
          : Future.value(<Json>[]),
    ).wait;
    final now = DateTime.now();
    bool valid(Json r) {
      final start = DateTime.tryParse(r['startsAt'] ?? ''),
          end = DateTime.tryParse(r['endsAt'] ?? '');
      return r['kind'] == 'subject' &&
          r['status'] == 'active' &&
          r['academicYearId'] == work.yearId &&
          keys.contains(r['classSubjectId']) &&
          (r['startsAt'] == null || start != null && !now.isBefore(start)) &&
          (r['endsAt'] == null || end != null && now.isBefore(end));
    }

    final active = assignments.where(valid).toList();
    final teacherIds = active.map((r) => r['teacherId']).toSet();
    final teachers = teacherIds.isEmpty
        ? <Json>[]
        : await _optional(
            api.teachers.listAll({
              'schoolId': work.schoolId,
              'id': {r'$in': teacherIds.toList()},
            }),
          );
    final names = {
      for (final row in teachers)
        if (row['schoolId'] == work.schoolId && row['isActive'] == true)
          row['id']: name(row),
    };
    final labels = {
      for (final row in categories)
        if (row['schoolId'] == work.schoolId) row['id']: row['name'],
    };
    final catalog = {
      for (final row in subjects)
        if (row['schoolId'] == work.schoolId &&
            row['academicYearId'] == work.yearId &&
            row['gradeLevelId'] == group.grade)
          row['id']: row,
    };
    final items = <TeachingSubject>[];
    for (final row in visible) {
      final subject = catalog[row['subjectId']];
      if (subject == null) continue;
      final people =
          (active
                  .where((r) => r['classSubjectId'] == row['id'])
                  .map((r) => names[r['teacherId']])
                  .whereType<String>()
                  .toSet()
                  .toList()
                ..sort())
              .join(', ');
      final hours = chapters
          .where((r) => r['subjectId'] == subject['id'])
          .fold<num>(
            0,
            (total, r) => total + ((r['estimatedHours'] as num?) ?? 0),
          );
      items.add(
        TeachingSubject(
          row,
          subject,
          labels[subject['categoryId']] ?? '',
          people,
          hours,
        ),
      );
    }
    return items..sort((a, b) => a.title.compareTo(b.title));
  }
}

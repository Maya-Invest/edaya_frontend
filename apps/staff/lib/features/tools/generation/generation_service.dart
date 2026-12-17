import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/class_context.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/features/period_grid/period_definition.dart';

typedef PlanningData = ({
  List<Json> classes,
  List<Json> subjects,
  List<PeriodSlot> periods,
  Json school,
});

class GenerationService {
  GenerationService(this.work);
  final Workspace work;
  SchoolClient get api => work.client;
  bool scoped(Json c) =>
      c['schoolId'] == work.schoolId &&
      c['academicYearId'] == work.yearId &&
      ClassContext(
        work,
        c['id'],
        c['gradeLevelId'],
        c['name'],
      ).allows('TIMETABLE_MANAGE');
  Future<List<Json>> _list(
    Iterable<String> keys,
    Future<List<Json>> Function(Json) fetch,
    String field,
  ) async {
    final ids = keys.toSet().toList(), result = <Json>[];
    for (var i = 0; i < ids.length; i += 80) {
      result.addAll(
        await fetch({
          field: {r'$in': ids.skip(i).take(80).toList()},
        }),
      );
    }
    return result;
  }

  Future<List<Json>> _limited(Future<List<Json>> call) async {
    try {
      return await call;
    } on ApiError catch (e) {
      if (e.status == 403) return [];
      rethrow;
    }
  }

  Future<PlanningData> load() async {
    final context = {'schoolId': work.schoolId, 'academicYearId': work.yearId};
    final (groups, levels, grid) = await (
      api.classGroups.listAll(context),
      _limited(api.gradeLevels.listAll({'schoolId': work.schoolId})),
      api.periodDefinitions.listAll({'schoolId': work.schoolId}),
    ).wait;
    final school = work.catalog['school'] as Json;
    final grades = {
      for (final row in levels)
        if (row['schoolId'] == work.schoolId) row['id']: row,
    };
    final classes = <Json>[
      for (final row in groups)
        if (scoped(row))
          {
            ...row,
            'grade': grades[row['gradeLevelId']]?['name'],
            'order': grades[row['gradeLevelId']]?['order'] ?? 0,
          },
    ];
    classes.sort((a, b) {
      final order = (a['order'] as num).compareTo(b['order']);
      return order == 0 ? a['name'].compareTo(b['name']) : order;
    });
    final ids = {for (final c in classes) c['id'] as String: c['gradeLevelId']};
    final raw = await _list(
      ids.keys,
      api.classSubjects.listAll,
      'classGroupId',
    );
    final links = raw
        .where(
          (r) => ids.containsKey(r['classGroupId']) && r['isOffered'] != false,
        )
        .toList();
    final (catalog, assignments) = await (
      _list(
        links.map((r) => r['subjectId'] as String),
        api.subjects.listAll,
        'id',
      ),
      _limited(
        _list(
          links.map((r) => r['id'] as String),
          (q) => api.teacherAssignments.listAll({
            ...q,
            'academicYearId': work.yearId,
            'status': 'active',
          }),
          'classSubjectId',
        ),
      ),
    ).wait;
    final now = DateTime.now();
    final active = assignments.where((a) {
      final start = DateTime.tryParse(a['startsAt'] ?? ''),
          end = DateTime.tryParse(a['endsAt'] ?? '');
      return a['kind'] == 'subject' &&
          a['academicYearId'] == work.yearId &&
          a['status'] == 'active' &&
          (a['startsAt'] == null || start != null && !now.isBefore(start)) &&
          (a['endsAt'] == null || end != null && now.isBefore(end));
    }).toList();
    final teachers = await _limited(
      _list(
        active.map((r) => r['teacherId'] as String),
        api.teachers.listAll,
        'id',
      ),
    );
    final names = {
      for (final t in teachers)
        if (t['schoolId'] == work.schoolId && t['isActive'] == true)
          t['id']: name(t),
    };
    final definitions = {
      for (final s in catalog)
        if (s['academicYearId'] == work.yearId &&
            s['schoolId'] == work.schoolId)
          s['id']: s,
    };
    final subjects = <Json>[];
    for (final row in links) {
      final s = definitions[row['subjectId']];
      if (s == null || s['gradeLevelId'] != ids[row['classGroupId']]) {
        throw const FormatException('Unknown subject');
      }
      final people = active
          .where((a) => a['classSubjectId'] == row['id'])
          .map((a) => names[a['teacherId']])
          .whereType<String>()
          .toSet()
          .join(', ');
      subjects.add({
        ...row,
        'name': s['name'],
        'teacher': people,
        for (final key in ['periodsPerWeek', 'minPeriodSpan', 'maxPeriodSpan'])
          key: row[key] ?? s[key],
      });
    }
    subjects.sort((a, b) => a['name'].compareTo(b['name']));
    final periods = grid
        .where(
          (r) =>
              r['schoolId'] == work.schoolId &&
              r['academicYearId'] == work.yearId &&
              r['isTeachingSlot'] != false &&
              r['isBreak'] != true,
        )
        .map((r) => PeriodSlot.read(r, work.schoolId))
        .toList();
    periods.sort(
      (a, b) => a.time.day == b.time.day
          ? a.time.start.compareTo(b.time.start)
          : a.time.day.index.compareTo(b.time.day.index),
    );
    return (
      classes: classes,
      subjects: subjects,
      periods: periods,
      school: school,
    );
  }
}

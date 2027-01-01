import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'json.dart';
import 'session.dart';
import 'workspace.dart';

/// The school's own reference lists: classes, grade levels, subjects, roles.
///
/// Every page names things from here, so a list is read once and read again
/// only after something changed it.
class Book extends LevitController {
  Book(this.session);

  final Session session;
  final _kept = <String, (Workspace, int, Future<Object?>)>{};

  Future<T> _keep<T>(String key, List<String> topics, Future<T> Function(Workspace work) read) {
    final work = session.desk;
    final revision = session.revision(topics);
    final held = _kept[key];
    if (held != null && identical(held.$1, work) && held.$2 == revision) {
      return held.$3.then((value) => value as T);
    }
    final next = read(work);
    _kept[key] = (work, revision, next);
    // A failed read must not stay for the rest of the day.
    next.then<void>((_) {}, onError: (Object _) => _kept.remove(key));
    return next;
  }

  /// Classes, grade levels, weekly periods and head counts in one read.
  Future<Json> outline() => _keep('outline', const [
    'classes',
    'levels',
    'grid',
    'students',
  ], (work) => work.client.runQuery('get-staff-shell-supplement', {'schoolId': work.schoolId}));

  /// Classes of the open year, in the order of their grade levels.
  Future<List<Json>> classes() async {
    final work = session.desk;
    final data = await outline();
    final order = {for (final g in data.list('grades')) g.id: g.i('order')};
    final names = {for (final g in data.list('grades')) g.id: g.s('name')};
    final counts = data.obj('counts').obj('activeEnrollmentCountsByClass');
    return [
      for (final row in data.list('classes'))
        if (row['academicYearId'] == work.yearId)
          {
            ...row,
            'gradeName': names[row['gradeLevelId']] ?? '',
            'students': (counts[row['id']] as num?)?.toInt() ?? 0,
          },
    ]..sort((a, b) {
      final level = (order[a['gradeLevelId']] ?? 999).compareTo(order[b['gradeLevelId']] ?? 999);
      return level != 0 ? level : natural(a.s('name'), b.s('name'));
    });
  }

  Future<List<Json>> levels() async {
    final data = await outline();
    return data.list('grades')..sort((a, b) => a.i('order').compareTo(b.i('order')));
  }

  Future<Json?> classById(String id) async =>
      (await classes()).where((row) => row.id == id).firstOrNull;

  /// Subject offerings of the school year, one per grade level and subject.
  Future<List<Json>> subjects() => _keep(
    'subjects',
    const ['subjects'],
    (work) =>
        work.client.subjects.listAll({'schoolId': work.schoolId, 'academicYearId': ?work.yearId}),
  );

  Future<List<Json>> staffRoles() => _keep('staff-roles', const [
    'staff-roles',
  ], (work) => work.client.staffRoles.listAll({'schoolId': work.schoolId}));

  Future<List<Json>> placementStatuses() => _keep('placement-statuses', const [
    'placement-statuses',
  ], (work) => work.client.placementStatuses.listAll({'schoolId': work.schoolId}));

  /// What nobody teaches yet in each class this year, by name, and [lead] where
  /// there is no class teacher. Optional subjects need nobody until someone
  /// takes them, so they are left out. Only for people who can fill them.
  Future<Map<String, List<String>>> unstaffed() =>
      _keep('unstaffed', const ['assignments', 'classes', 'subjects', 'levels'], (work) async {
        final groups = {for (final row in await classes()) row.id: <String>[]};
        if (groups.isEmpty) return groups;
        final (offers, assigned, catalog) = await (
          work.client.classSubjects.listAll({
            'classGroupId': {r'$in': groups.keys.toList()},
          }),
          work.client.teacherAssignments.listAll({'academicYearId': work.yearId}),
          subjects(),
        ).wait;
        final known = {for (final row in catalog) row.id: row};
        final active = [
          for (final row in assigned)
            if (row['academicYearId'] == work.yearId && row['status'] == 'active') row,
        ];
        final held = {for (final row in active) row['classSubjectId']};
        final led = {
          for (final row in active)
            if (row['kind'] == 'homeroom') row['classGroupId'],
        };
        for (final id in groups.keys) {
          if (!led.contains(id)) groups[id]!.add(lead);
        }
        for (final offer in offers) {
          final subject = known[offer['subjectId']];
          if (offer['isOffered'] == false ||
              subject?['isOptional'] == true ||
              held.contains(offer.id)) {
            continue;
          }
          groups[offer.s('classGroupId')]?.add(subject?.s('name') ?? '');
        }
        return groups;
      });

  /// Balances that do not match the entries behind them. Asked once per visit:
  /// the server goes through every account of the year.
  Future<int> wrongBalances() => _keep('balances', const [], (work) async {
    final data = await work.client.runQuery('get-finance-reconciliation', {
      'schoolId': work.schoolId,
      'academicYearId': ?work.yearId,
    });
    return [
      ...data.list('accounts'),
      ...data.list('charges'),
    ].where((row) => row.i('difference') != 0).length;
  });
}

/// Stands for the class teacher among the posts of a class.
const lead = '#lead';

/// "6ème 2" before "6ème 10".
int natural(String a, String b) {
  final parts = RegExp(r'\d+|\D+');
  final left = parts.allMatches(plain(a)).map((m) => m[0]!).toList();
  final right = parts.allMatches(plain(b)).map((m) => m[0]!).toList();
  for (var i = 0; i < left.length && i < right.length; i++) {
    final x = int.tryParse(left[i]), y = int.tryParse(right[i]);
    final order = x != null && y != null ? x.compareTo(y) : left[i].compareTo(right[i]);
    if (order != 0) return order;
  }
  return left.length.compareTo(right.length);
}

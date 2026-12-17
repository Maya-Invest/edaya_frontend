import 'package:edaya_api_client/edaya_api_client.dart';
import 'dart:async';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/class_context.dart';
import 'package:edaya_staff/common/models/school_period.dart';
import 'package:edaya_staff/features/teachers/teacher_profile_controller.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'assessment.dart';

typedef TeacherGroup = ({String name, String subject, List<Assessment> items});

class TeacherAssessmentsController extends ReadController<List<TeacherGroup>> {
  TeacherAssessmentsController(this.profile)
    : super(profile.session, profile.work);
  final TeacherProfileController profile;
  Uri get address => profile.page.shell.router.address;
  List<Json> get periods => schoolPeriods(work);
  String? get period => schoolPeriod(work, address)?['id'];
  @override
  bool get canLoad =>
      profile.permitted && profile.tab == 'evaluations' && period != null;
  @override
  void onInit() {
    super.onInit();
    LxWorker.onChangeDistinct(lxComputed(() => period, isSensitive: true), (_) {
      if (current && canLoad) unawaited(refresh());
    });
  }

  void select(String? id) {
    if (!current || !canLoad || !periods.any((v) => v['id'] == id)) return;
    rememberSchoolPeriod(work, id);
    profile.page.shell.router.replaceQuery(
      address.replace(
        queryParameters: {...address.queryParametersAll, 'periodId': id},
      ),
    );
  }

  @override
  Future<List<TeacherGroup>> read(LevitTaskContext task) async {
    final api = work.client, year = work.yearId, term = period;
    final assignments = await api.teacherAssignments.listAll({
      'teacherId': profile.id,
      'academicYearId': year,
      'status': 'active',
    });
    final assigned = {
      for (final a in assignments)
        if (a['teacherId'] == profile.id &&
            a['academicYearId'] == year &&
            a['status'] == 'active' &&
            a['kind'] == 'subject' &&
            a['classSubjectId'] != null)
          a['classSubjectId'] as String,
    };
    if (assigned.isEmpty || !current || !canLoad) return [];
    final context = {'schoolId': work.schoolId, 'academicYearId': year};
    final (classes, subjects, links) = await (
      api.classGroups.listAll(context),
      api.subjects.listAll(context),
      api.classSubjects.listAll({
        'id': {r'$in': assigned.toList()},
      }),
    ).wait;
    bool valid(Json v) =>
        v['schoolId'] == work.schoolId && v['academicYearId'] == year;
    final catalog = {for (final v in subjects.where(valid)) v['id']: v['name']};
    final groups = {
      for (final v in classes.where(valid))
        v['id']: ClassContext(
          work,
          v['id'],
          v['gradeLevelId'] ?? '',
          v['name'],
        ),
    };
    final offerings = <String, Json>{};
    for (final link in links) {
      final group = groups[link['classGroupId']];
      if (group == null ||
          !assigned.contains(link['id']) ||
          !catalog.containsKey(link['subjectId'])) {
        continue;
      }
      if (![
        'GRADE_READ',
        'GRADE_MANAGE',
        'ASSESSMENT_READ',
        'ASSESSMENT_MANAGE',
      ].any((p) => group.allows(p, subject: link['subjectId']))) {
        continue;
      }
      offerings[link['id']] = link;
    }
    if (offerings.isEmpty || !current || !canLoad) return [];
    final raw = await api.assessments.listAll({
      'classGroupId': {
        r'$in': offerings.values.map((v) => v['classGroupId']).toSet().toList(),
      },
      'periodId': term,
    });
    final grouped = <String, TeacherGroup>{};
    for (final v in raw) {
      final link = offerings[v['classSubjectId']];
      if (link == null ||
          v['periodId'] != term ||
          v['classGroupId'] != link['classGroupId']) {
        continue;
      }
      final String label = catalog[link['subjectId']];
      final group = grouped.putIfAbsent(
        link['id'],
        () => (
          name: groups[link['classGroupId']]!.name,
          subject: label,
          items: <Assessment>[],
        ),
      );
      group.items.add(Assessment(v, label, null, 0));
    }
    for (final group in grouped.values) {
      group.items.sort((a, b) => b.date.compareTo(a.date));
    }
    return grouped.values.toList()..sort((a, b) => a.name.compareTo(b.name));
  }

  void open(Assessment row) {
    if (!current ||
        !canLoad ||
        row.row['periodId'] != period ||
        data?.any((group) => group.items.contains(row)) != true ||
        !WorkspaceLink.evaluations.allows(work.can)) {
      return;
    }
    profile.page.shell.router.openRelated(
      Uri(
        pathSegments: [
          '',
          'classes',
          row.row['classGroupId'],
          'evaluations',
          row.id,
          'details',
        ],
        queryParameters: {'periodId': period},
      ),
    );
  }
}

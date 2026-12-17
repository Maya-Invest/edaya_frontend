import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'teacher_form.dart';
import 'teacher_profile_controller.dart';

typedef TeacherAssignmentsData = ({
  Map<String, String> classes,
  Map<String, Json> teachers,
  Map<String, Json> offerings,
  Map<String, List<Json>> groups,
});

abstract class AssignmentsList extends ReadController<TeacherAssignmentsData> {
  AssignmentsList(super.session, super.work);
  String? get teacherId;
  Json? teacher(String id);
  Map<String, String>? get teacherLabels => null;
  TeacherFormHost get formHost;
  bool get manage;
  bool get editor;
  bool get removing;
  Json? get targeted;
  String group(Json row) =>
      data!.offerings[row['classSubjectId']]?['classGroupId'] ??
      row['classGroupId'] ??
      '';
  String? subject(Json row) => data!.offerings[row['classSubjectId']]?['label'];
  bool inContext(Json row) =>
      row['academicYearId'] == work.yearId && row['schoolId'] == work.schoolId;
  Future<List<Json>> _optional(Future<List<Json>> read) async {
    try {
      return await read;
    } on ApiError catch (e) {
      if (e.status == 403) return [];
      rethrow;
    }
  }

  @override
  Future<TeacherAssignmentsData> read(LevitTaskContext task) async {
    final api = work.client;
    final context = {'academicYearId': work.yearId, 'schoolId': work.schoolId};
    final (rows, groups, staff) = await (
      api.teacherAssignments.listAll({
        if (teacherId != null) 'teacherId': teacherId,
        if (teacherId == null) 'status': 'active',
        'academicYearId': work.yearId,
      }),
      _optional(api.classGroups.listAll(context)),
      teacherId == null
          ? api.teachers.listAll({'schoolId': work.schoolId})
          : Future.value(<Json>[]),
    ).wait;
    final classes = {
      for (final item in groups.where(inContext))
        item['id'] as String: item['name'] as String,
    };
    final offerings = <String, Json>{};
    if (classes.isNotEmpty && current && canLoad) {
      final (subjects, choices) = await (
        _optional(api.subjects.listAll(context)),
        _optional(
          api.classSubjects.listAll({
            'classGroupId': {r'$in': classes.keys.toList()},
          }),
        ),
      ).wait;
      final labels = {
        for (final item in subjects.where(inContext)) item['id']: item['name'],
      };
      for (final item in choices) {
        final label = labels[item['subjectId']];
        if (classes.containsKey(item['classGroupId']) && label != null) {
          offerings[item['id']] = {...item, 'label': label};
        }
      }
    }
    final byClass = <String, List<Json>>{};
    for (final row in rows) {
      if (teacherId != null && row['teacherId'] != teacherId ||
          teacherId == null && row['status'] != 'active' ||
          row['academicYearId'] != work.yearId) {
        continue;
      }
      final key =
          offerings[row['classSubjectId']]?['classGroupId'] ??
          row['classGroupId'] ??
          '';
      byClass.putIfAbsent(key, () => []).add(row);
    }
    return (
      teachers: {
        for (final person in staff)
          if (person["schoolId"] == work.schoolId)
            person["id"] as String: person,
      },
      classes: classes,
      offerings: offerings,
      groups: byClass,
    );
  }
}

class TeacherAssignmentsController extends AssignmentsList {
  TeacherAssignmentsController(this.profile)
    : super(profile.session, profile.work);
  final TeacherProfileController profile;
  @override
  String get teacherId => profile.id;
  @override
  Json? teacher(String id) => id == profile.id ? profile.data : null;
  @override
  TeacherFormHost get formHost => profile;
  @override
  bool get removing => profile.action == 'delete-assignment';
  @override
  bool get canLoad => profile.permitted && profile.tab == 'assignments';
  @override
  bool get manage => current && canLoad && profile.manage;
  @override
  Json? get targeted => data?.groups.values
      .expand((group) => group)
      .where((row) => row['id'] == profile.target)
      .firstOrNull;
  bool get request =>
      manage && const {'form', 'delete-assignment'}.contains(profile.action);
  @override
  bool get editor =>
      request &&
      (targeted != null || profile.target == null && profile.action == 'form');
  bool hasTimetable(String key) =>
      data!.classes.containsKey(key) && work.can('TIMETABLE_READ');
  void plan(String key) {
    if (current && canLoad && hasTimetable(key)) {
      profile.page.shell.router.openRelated(
        Uri(pathSegments: ['', 'classes', key, 'timetable']),
      );
    }
  }

  void edit([Json? row]) {
    if (manage) profile.openAction('form', target: row?['id']);
  }

  void remove(Json row) {
    if (manage) profile.openAction('delete-assignment', target: row['id']);
  }
}

enum AssignmentIssue { target, dates, ended, duplicate }

class AssignmentEditorController extends LevitController with TeacherForm {
  AssignmentEditorController(this.list);
  final AssignmentsList list;
  @override
  TeacherFormHost get profile => list.formHost;
  late final _teacher = own(
    LxVar<String?>(row['teacherId'] ?? list.teacherId, isSensitive: true),
  );
  String? get teacherId => _teacher.value;
  Map<String, String>? get teachers => list.teacherLabels;
  void chooseTeacher(String? value) {
    if (locked || value == null || teachers?.containsKey(value) != true) return;
    _teacher.value = value;
    if (subjects.isEmpty) _defaultSubject();
  }

  late final Json row = list.targeted ?? {};
  bool get deleting => list.removing;
  bool get creating => row.isEmpty;
  late final _group = own(LxVar(list.group(row)));
  late final _homeroom = own(LxVar(row['kind'] == 'homeroom'));
  late final _ended = own(LxVar(row['status'] == 'ended'));
  late final _subjects = own(
    LxVar<Set<String>>({
      if (row['classSubjectId'] != null) row['classSubjectId'] as String,
    }),
  );
  final _issue = LxVar<AssignmentIssue?>(null);
  AssignmentIssue? get issue => _issue.value;
  final _ids = <String, String>{};
  final _saved = LxVar<Set<String>>({});
  Set<String> get saved => _saved.value;
  bool get locked => saving || saved.isNotEmpty;
  bool get homeroom => _homeroom.value;
  bool get ended => _ended.value;
  String get group => _group.value;
  Set<String> get subjects => _subjects.value;
  Map<String, String> get classes => list.data!.classes;
  Map<String, String> get choices => {
    for (final e in list.data!.offerings.entries)
      if (e.value['classGroupId'] == group) e.key: e.value['label'],
  };
  String date(String key) => row[key]?.toString().split('T').first ?? '';
  late final starts = own(TextEditingController(text: date('startsAt')));
  late final ends = own(TextEditingController(text: date('endsAt')));
  late final responsibility = own(
    TextEditingController(text: row['responsibility']),
  );
  @override
  bool get dirty =>
      !deleting &&
      (teacherId != (row['teacherId'] ?? list.teacherId) ||
          group != list.group(row) ||
          homeroom != (row['kind'] == 'homeroom') ||
          ended != (row['status'] == 'ended') ||
          subjects.length > 1 ||
          subjects.firstOrNull != row['classSubjectId'] ||
          starts.text != date('startsAt') ||
          ends.text != date('endsAt') ||
          responsibility.text != (row['responsibility'] ?? ''));
  void setKind(bool value) {
    if (!locked) _homeroom.value = value;
  }

  void setEnded(bool value) {
    if (!locked) _ended.value = value;
  }

  void select(String? key) {
    if (locked || key == null || group == key || !classes.containsKey(key)) {
      return;
    }
    _group.value = key;
    _defaultSubject();
  }

  void _defaultSubject() {
    final preferred = choices.keys
        .where(
          (id) =>
              list.data!.offerings[id]?['subjectId'] ==
              list.teacher(teacherId ?? '')?['subjectId'],
        )
        .firstOrNull;
    _subjects.value = {?preferred};
  }

  void toggle(String key) {
    if (locked || !choices.containsKey(key)) return;
    _subjects.value = creating && subjects.contains(key)
        ? ({...subjects}..remove(key))
        : {if (creating) ...subjects, key};
  }

  List<Json> payloads(String language) {
    final a = SchoolDates.input(starts.text, language),
        b = SchoolDates.input(ends.text, language);
    final targets = homeroom ? {''} : subjects;
    final existing = list.data!.groups[group] ?? [];
    _issue.value =
        teacherId == null ||
            list.teacher(teacherId!) == null ||
            !classes.containsKey(group) ||
            targets.isEmpty ||
            !homeroom && !subjects.every(choices.containsKey)
        ? AssignmentIssue.target
        : ended && b.isEmpty
        ? AssignmentIssue.ended
        : a.isNotEmpty && SchoolDates.parse(a) == null ||
              b.isNotEmpty && SchoolDates.parse(b) == null ||
              a.isNotEmpty && b.isNotEmpty && a.compareTo(b) > 0
        ? AssignmentIssue.dates
        : !ended &&
              existing.any(
                (e) =>
                    e['status'] == 'active' &&
                    e['teacherId'] == teacherId &&
                    row['id'] != e['id'] &&
                    targets.contains(e['classSubjectId'] ?? '') &&
                    (a.isEmpty ||
                        e['endsAt'] == null ||
                        e['endsAt'].toString().split('T').first.compareTo(a) >=
                            0) &&
                    (b.isEmpty ||
                        e['startsAt'] == null ||
                        e['startsAt']
                                .toString()
                                .split('T')
                                .first
                                .compareTo(b) <=
                            0),
              )
        ? AssignmentIssue.duplicate
        : null;
    if (issue != null) return [];
    String? instant(String value, String key) => value.isEmpty
        ? null
        : value == date(key)
        ? row[key]
        : '${value}T00:00:00.000Z';
    final label = responsibility.text.trim();
    return [
      for (final key in targets)
        if (!saved.contains(key))
          {
            'id': row['id'] ?? _ids.putIfAbsent(key, newUuid),
            'teacherId': teacherId,
            'academicYearId': list.work.yearId,
            'classGroupId': group,
            'kind': homeroom ? 'homeroom' : 'subject',
            'classSubjectId': homeroom ? null : key,
            'startsAt': instant(a, 'startsAt'),
            'endsAt': instant(b, 'endsAt'),
            'responsibility': label.isEmpty ? null : label,
            'status': ended ? 'ended' : 'active',
          },
    ];
  }

  void submit(String language) {
    if (!active || !list.editor || saving) return;
    final api = list.work.client;
    if (deleting) {
      unawaited(
        commit(
          () => api.removeTeacherAssignment({'teacherAssignmentId': row['id']}),
        ),
      );
      return;
    }
    final items = payloads(language);
    if (items.isEmpty) return;
    unawaited(
      commit(() async {
        for (final item in items) {
          if (!active || !list.manage) return;
          await api.assignTeacher(item);
          if (!active) return;
          _saved.value = {...saved, item['classSubjectId'] ?? ''};
        }
      }),
    );
  }
}

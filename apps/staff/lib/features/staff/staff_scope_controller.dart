import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';
import 'staff_access.dart';
import 'staff_controller.dart';

/// Draft scope choices use the Rust grant representation throughout.
class StaffScopeController extends LevitController with LevitTimeMixin {
  StaffScopeController(
    this.page,
    this.policy,
    this.initial,
    this.change, [
    this.startingLabels = const {},
  ]);
  final Map<String, String> startingLabels;
  final StaffController page;
  final ScopePolicy policy;
  final List<Json> initial;
  final ValueChanged<List<Json>> change;
  late final _selections = own(LxVar<List<Json>>(initial, isSensitive: true));
  List<Json> get selections => _selections.value;
  final _grain = LxVar<String?>(null);
  final _grades = LxVar<List<Json>>([], isSensitive: true),
      _classes = LxVar<List<Json>>([], isSensitive: true),
      _subjects = LxVar<List<Json>>([], isSensitive: true),
      _students = LxVar<List<Json>>([], isSensitive: true);
  final _grade = LxVar<String?>(null, isSensitive: true);
  final _class = LxVar<String?>(null, isSensitive: true);
  final _subject = LxVar<String?>(null, isSensitive: true);
  final _loading = LxVar(false), _failed = LxVar(false), _more = LxVar(false);
  late final search = own(TextEditingController());
  int _request = 0, _offset = 0;
  String? get grain => _grain.value;
  String? get grade => _grade.value;
  String? get group => _class.value;
  String? get subject => _subject.value;
  bool get active => !isClosing && !isClosed && page.assign;
  bool get loading => _loading.value;
  bool get failed => _failed.value;
  bool get more => _more.value;
  List<Json> get grades => _grades.value;
  List<Json> get classes => _classes.value
      .where((row) => grain != 'subject' || row['gradeLevelId'] == grade)
      .toList();
  List<Json> get subjects =>
      _subjects.value.where((row) => row['gradeLevelId'] == grade).toList();
  List<Json> get students => _students.value;
  bool get allowAll => grain != 'subject' || !policy.requireClass;
  bool get all =>
      selections.any((row) => row['kind'] == 'all' && row['grain'] == grain);
  bool get addSubject =>
      grade != null && (!policy.requireClass || group != null);
  String? get key => switch (grain) {
    'class_group' => 'classGroupId',
    'student' => 'studentId',
    'grade_level' => 'gradeLevelId',
    _ => null,
  };
  late final _labels = own(LxVar<Map<String, String>>({}, isSensitive: true));
  String label(Json row) =>
      startingLabels[scopeKey(row)] ??
      [
        for (final field in [
          'gradeLevelId',
          'subjectId',
          'classGroupId',
          'studentId',
        ])
          if (row[field] != null) _labels.value[row[field]] ?? row[field],
      ].join(' · ');
  void edit(String kind) {
    if (!active || !policy.grains.contains(kind)) return;
    cancelTimer('student');
    _grain.value = grain == kind ? null : kind;
    _grade.value = null;
    _class.value = null;
    _subject.value = null;
    _request++;
    _loading.value = false;
    if (grain != null) unawaited(load());
  }

  void setGrade(String? value) {
    _grade.value = value;
    _class.value = null;
    _subject.value = null;
  }

  void setSubject(String? value) => _subject.value = value;
  void setClass(String? value) => _class.value = value;
  void _set(List<Json> selections) {
    if (!active || !policy.valid(selections)) return;
    _selections.value = selections;
    change(selections);
  }

  void remove(Json target) =>
      _set(selections.where((row) => !identical(row, target)).toList());
  void toggleAll() => _set([
    for (final row in selections)
      if (ScopePolicy.grain(row) != grain) row,
    if (!all) {'kind': 'all', 'grain': grain},
  ]);
  bool selected(String id) =>
      selections.any((row) => row['kind'] == grain && row[key] == id);
  void toggle(String id) {
    final field = key;
    if (field == null || all) return;
    if (selected(id)) {
      _set(
        selections
            .where((row) => row['kind'] != grain || row[field] != id)
            .toList(),
      );
    } else {
      _set([
        ...selections,
        {'kind': grain, field: id},
      ]);
    }
  }

  void add() {
    if (!addSubject || all) return;
    _set([
      ...selections,
      {
        'kind': 'subject',
        'gradeLevelId': grade,
        'classGroupId': ?group,
        'subjectId': ?subject,
      },
    ]);
  }

  void find(String query) {
    _request++;
    _loading.value = true;
    debounce('student', const Duration(milliseconds: 250), load);
  }

  Future<void> load({bool append = false}) async {
    if (!active) return;
    final operation = ++_request;
    _loading.value = true;
    _failed.value = false;
    final work = page.work;
    final school = {'schoolId': work.schoolId};
    final year = {...school, 'academicYearId': ?work.yearId};
    bool current() => active && operation == _request;
    try {
      final api = work.client;
      if (grain == 'student') {
        final result = await api.getStudentDirectory({
          'q': search.text.trim(),
          'limit': 20,
          'offset': append ? _offset : 0,
        });
        if (!current()) return;
        final page = rows(result['rows']);
        _offset = (append ? _offset : 0) + page.length;
        _more.value = page.isNotEmpty && _offset < (result['total'] as int);
        _students.value = [if (append) ...students, ...page];
      }
      if ((grain == 'grade_level' || grain == 'subject') && grades.isEmpty) {
        final values = await api.gradeLevels.listAll(school);
        if (!current()) return;
        _grades.value = values;
      }
      if ((grain == 'class_group' || grain == 'subject') &&
          _classes.value.isEmpty) {
        final values = await api.classGroups.listAll(year);
        if (!current()) return;
        _classes.value = values;
      }
      if (grain == 'subject' && _subjects.value.isEmpty) {
        final values = await api.subjects.listAll(year);
        if (!current()) return;
        _subjects.value = values;
      }
      _labels.value = {
        ..._labels.value,
        for (final row in [
          ...grades,
          ..._classes.value,
          ..._subjects.value,
          ...students,
        ])
          row['id']: row['name'] ?? name(row),
      };
    } catch (_) {
      if (current()) _failed.value = true;
    } finally {
      if (current()) _loading.value = false;
    }
  }
}

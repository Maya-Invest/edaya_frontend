import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../live/entity_queries.dart';
import '../../live/runtime.dart';
import '../context/academic_year_controller.dart';
import '../../app/search_text.dart';
import '../context/teacher_context_controller.dart';

class LiveRosterStudent {
  const LiveRosterStudent({
    required this.id,
    required this.fullName,
    required this.initials,
    this.photoUrl,
  });

  final String id;
  final String fullName;
  final String initials;
  final String? photoUrl;
}

class LiveRosterController extends LevitController with LevitTasksMixin {
  LiveRosterController({
    required this.classGroupId,
    this.studentId,
    required AcademicYearController academicYear,
    required TeacherContextController teacherContext,
    required SchoolClientFactory schoolClient,
  }) : _academicYear = academicYear,
       _teacherContext = teacherContext,
       _schoolClient = schoolClient;

  final String classGroupId;
  final String? studentId;
  final AcademicYearController _academicYear;
  final TeacherContextController _teacherContext;
  final SchoolClientFactory _schoolClient;

  final _students = LxVar<List<LiveRosterStudent>>(const []);
  late final students = _students.asReadable;
  final _errorMessage = LxVar('');
  late final errorMessage = _errorMessage.asReadable;
  final _canRecordDaily = LxVar(false);
  late final canRecordDaily = _canRecordDaily.asReadable;

  String get classLabel {
    for (final assigned in _teacherContext.assignedClasses.value) {
      if (assigned.id == classGroupId) {
        return assigned.label;
      }
    }
    return classGroupId;
  }

  LiveRosterStudent? get selectedStudent {
    final id = studentId;
    if (id == null) {
      return null;
    }
    for (final student in students.value) {
      if (student.id == id) {
        return student;
      }
    }
    return null;
  }

  Completer<void>? _abort;
  @override
  Future<void> onClose() async {
    _abort?.complete();
    _abort = null;
    await super.onClose();
  }

  @override
  void onInit() {
    super.onInit();

    unawaited(load());
  }

  Future<void> load() async {
    _abort?.complete();
    final abort = _abort = Completer<void>();
    final year = _academicYear.selectedYearId.value;
    final school = _teacherContext.selection?.schoolId;
    final teacher = _teacherContext.teacherId.value;
    bool stale() =>
        isClosed ||
        _abort != abort ||
        year != _academicYear.selectedYearId.value ||
        school != _teacherContext.selection?.schoolId ||
        teacher != _teacherContext.teacherId.value;
    _errorMessage.value = '';
    await runLatestOrNull('load', (task) async {
      try {
        final client = _schoolClient();
        final workspace =
            const bool.fromEnvironment('EDAYA_TEACHER_ROSTER_QUERY') &&
                year != null &&
                !SchoolClock.of(scope).demo
            ? await client.getTeacherClassRoster({
                'academicYearId': year,
                'classGroupId': classGroupId,
              }, abortTrigger: abort.future)
            : null;
        final group = workspace ?? await client.classGroups.get(classGroupId);
        task.throwIfCancelled();
        if (stale()) return;
        final canRecord =
            group['attendanceMode'] == 'daily' &&
            _teacherContext.assignments.value.any(
              (a) => a.isHomeroom && a.classGroupId == classGroupId,
            );
        final List<Map<String, dynamic>> studentRows;
        if (workspace != null) {
          studentRows = (workspace['students'] as List)
              .cast<Map<String, dynamic>>();
        } else {
          final enrollmentRows = await client.enrollments.listAll(
            activeEnrollmentsForClass(classGroupId, academicYearId: year),
          );
          task.throwIfCancelled();
          final studentIds = enrollmentRows
              .map((row) => row['studentId'] as String?)
              .whereType<String>()
              .toList();
          studentRows = studentIds.isEmpty
              ? <Map<String, dynamic>>[]
              : await client.students.listAll(entitiesByIds(studentIds));
          task.throwIfCancelled();
        }
        if (stale()) return;
        final roster =
            studentRows.map((row) {
              final id = row['id'] as String;
              final firstName = row['firstName'] as String? ?? '';
              final lastName = row['lastName'] as String? ?? '';
              final fullName = '$firstName $lastName'.trim();
              final displayName = fullName.isEmpty ? id : fullName;
              return LiveRosterStudent(
                id: id,
                fullName: displayName,
                initials: personInitials(displayName),
                photoUrl: row['photoUrl'] as String?,
              );
            }).toList()..sort(
              (a, b) =>
                  searchText(a.fullName).compareTo(searchText(b.fullName)),
            );
        _students.value = roster;
        _canRecordDaily.value = canRecord;
      } on Object catch (error) {
        if (stale()) return;
        _students.value = const [];
        _canRecordDaily.value = false;
        _errorMessage.value = '$error';
      }
    });
  }
}

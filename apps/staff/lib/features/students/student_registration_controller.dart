import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'student_fields.dart';
import 'students_controller.dart';

enum StudentRegistrationIssue { denied, invalid, duplicate, failed }

class StudentRegistrationController
    extends ReadController<Map<String, String>> {
  StudentRegistrationController(this.directory)
    : super(directory.session, directory.work);
  final StudentsController directory;
  final _classId = LxVar<String?>(null, isSensitive: true);
  final _details = LxVar(false);
  final _saving = LxVar(false);
  final _registered = LxVar(false);
  final _issue = LxVar<StudentRegistrationIssue?>(null);
  final _errors = LxVar(<String>{});
  late final fields = {
    for (final key in [
      'firstName',
      'lastName',
      'identifier',
      'birthdate',
      ...studentIdentityFields,
    ])
      key: own(TextEditingController()),
  };
  final _gender = LxVar<String?>(null, isSensitive: true);
  String? get gender => _gender.value;
  bool get saving => _saving.value;
  bool get registered => _registered.value;
  bool get expanded => _details.value;
  Set<String> get errors => _errors.value;
  StudentRegistrationIssue? get issue => _issue.value;
  bool get active => current && directory.creating;
  bool get dirty =>
      registered ||
      gender != null ||
      fields.values.any((f) => f.text.trim().isNotEmpty);
  String? get classId =>
      _classId.value ??
      (directory.classId != null
          ? data?.containsKey(directory.classId) == true
                ? directory.classId
                : null
          : data?.keys.firstOrNull);
  bool get ready => active && classId != null && !saving;
  final id = newUuid();
  String? _createdAt;
  bool _done = false;

  @override
  Future<Map<String, String>> read(LevitTaskContext task) async {
    if (work.yearId == null) return {};
    final classes = await work.client.classGroups.listAll({
      'schoolId': work.schoolId,
      'academicYearId': work.yearId,
    });
    if (classes.any(
      (c) =>
          c['schoolId'] != work.schoolId || c['academicYearId'] != work.yearId,
    )) {
      throw ApiError(403, null);
    }
    return {for (final c in classes) c['id'] as String: c['name'] as String};
  }

  @override
  void onInit() {
    super.onInit();
    own(
      directory.shell.router.guardExit((next) async {
        if (_done || !active || next == directory.shell.router.address) {
          return true;
        }
        if (saving) return false;
        if (!dirty) return true;
        final context = directory
            .shell
            .router
            .router
            .routerDelegate
            .navigatorKey
            .currentState
            ?.overlay
            ?.context;
        return context != null &&
            await confirmDiscard(context) &&
            active &&
            !saving;
      }),
    );
  }

  void close() {
    if (active && !saving) directory.dismiss();
  }

  void toggleDetails() {
    _details.value = !expanded;
  }

  void selectClass(String? value) {
    if (!saving && value != null && data?.containsKey(value) == true) {
      _classId.value = value;
    }
  }

  void selectGender(String? value) {
    if (!saving && !registered) _gender.value = value;
  }

  String value(String key) => fields[key]!.text.trim();
  DateTime? calendarDay(String key, String language) =>
      SchoolDates.parse(SchoolDates.input(value(key), language));
  void setDay(String key, String language, DateTime? day) {
    if (day == null || !active || saving || registered) return;
    fields[key]!.text = SchoolDates.displayDate(SchoolDates.iso(day), language);
    changed(key);
  }

  void changed(String key) {
    if (errors.contains(key)) _errors.value = {...errors}..remove(key);
    _issue.value = null;
  }

  String? _date(String key, String language) {
    final date = SchoolDates.input(value(key), language);
    return date.isEmpty || SchoolDates.parse(date) == null
        ? null
        : '${date}T00:00:00.000Z';
  }

  Json? registration(String language) {
    final invalid = <String>{
      for (final key in ['firstName', 'lastName'])
        if (value(key).isEmpty) key,
      if (value('identifier').isNotEmpty &&
          (value('identifier').length > 20 ||
              !RegExp(
                r'^[A-Za-z0-9]+(?:-[A-Za-z0-9]+)*$',
              ).hasMatch(value('identifier'))))
        'identifier',
      for (final key in ['birthdate', 'enrollmentDate'])
        if (value(key).isNotEmpty && _date(key, language) == null) key,
    };
    _errors.value = invalid;
    if (invalid.contains('enrollmentDate')) _details.value = true;
    if (invalid.isNotEmpty) return null;
    return {
      'id': id,
      'requestId': id,
      'schoolId': work.schoolId,
      'firstName': value('firstName'),
      'lastName': value('lastName'),
      if (value('identifier').isNotEmpty) 'identifier': value('identifier'),
      if (_date('birthdate', language) != null)
        'birthDate': _date('birthdate', language),
      for (final key in [
        'globalIdentifier',
        'placeOfBirth',
        'nationality',
        'sourceFullName',
      ])
        key: value(key).isEmpty
            ? null
            : key == 'sourceFullName'
            ? fields[key]!.text
            : value(key),
      'gender': gender,
      'enrollmentDate': _date('enrollmentDate', language),
    };
  }

  Future<void> save(String language) async {
    if (!ready) return;
    final draft = registration(language);
    if (draft == null) return;
    _saving.value = true;
    _issue.value = null;
    await runJoin<void>('register', (task) async {
      try {
        if (!registered) {
          await work.client.registerStudent(draft);
          if (task.isCancelled || !active) return;
          _registered.value = true;
        }
        await work.client.enrollStudent({
          'id': 'enr-$id',
          'studentId': id,
          'classGroupId': classId,
          'createdAt': _createdAt ??= DateTime.now().toUtc().toIso8601String(),
        });
        if (task.isCancelled || !active) return;
        _done = true;
        directory.registered(id);
      } catch (error) {
        if (task.isCancelled || !active) return;
        _issue.value = switch (error) {
          ApiError(status: 401 || 403) => StudentRegistrationIssue.denied,
          ApiError(status: 409) => StudentRegistrationIssue.duplicate,
          ApiError(status: 400 || 422) => StudentRegistrationIssue.invalid,
          _ => StudentRegistrationIssue.failed,
        };
        if (error is ApiError && error.status == 401) {
          unawaited(session.restore());
        }
      } finally {
        if (current) _saving.value = false;
      }
    }, metadata: privateTask);
  }
}

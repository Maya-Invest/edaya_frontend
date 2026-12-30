import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'package:edaya_shared/edaya_shared.dart';
import '../auth/session_storage.dart';
import '../my_students/linked_student.dart';
import 'academic_year_controller.dart';
import 'guardian_choices.dart';
import 'pupil_enrollment_years.dart';

typedef GuardianPupilSelection = ({
  String accountId,
  String schoolId,
  String guardianId,
  String studentId,
  String academicYearId,
});

class StudentContextController extends LevitController with LevitTasksMixin {
  StudentContextController({
    required SessionStorage sessionStorage,
    required AppSessionController session,
    required AcademicYearController academicYear,
    required SchoolClientFactory schoolClient,
    SchoolClientFactory? catalogClient,
  }) : _sessionStorage = sessionStorage,
       _session = session,
       _academicYear = academicYear,
       _catalogClient = catalogClient ?? schoolClient;

  final SessionStorage _sessionStorage;
  final AppSessionController _session;
  final AcademicYearController _academicYear;
  final SchoolClientFactory _catalogClient;
  final _enrollmentYears = LxVar<List<Map<String, dynamic>>>(
    const [],
    isSensitive: true,
  );
  late final enrollmentYears = _enrollmentYears.asReadable;

  final _linkedStudentIds = LxVar<List<String>>(const [], isSensitive: true);
  late final linkedStudentIds = _linkedStudentIds.asReadable;
  final _linkedStudents = LxVar<List<LinkedStudent>>(
    const [],
    isSensitive: true,
  );

  /// Children of this guardian in the current school, by name.
  late final linkedStudents = _linkedStudents.asReadable;
  final _linkedStudentsResolved = LxVar(false);
  late final linkedStudentsResolved = _linkedStudentsResolved.asReadable;
  final _activeStudent = LxVar<LinkedStudent?>(null, isSensitive: true);
  late final activeStudent = _activeStudent.asReadable;
  final _classGroupId = LxVar<String?>(null);
  late final classGroupId = _classGroupId.asReadable;
  final _classLabel = LxVar<String?>(null);
  late final classLabel = _classLabel.asReadable;
  final _schoolTimeZone = LxVar<String>('UTC');
  late final schoolTimeZone = _schoolTimeZone.asReadable;
  final _schoolName = LxVar<String?>(null);
  late final schoolName = _schoolName.asReadable;
  final _isEnrolled = LxVar(false);
  late final isEnrolled = _isEnrolled.asReadable;
  final _isLoading = LxVar(false);
  late final isLoading = _isLoading.asReadable;
  final _errorMessage = LxVar('');
  late final errorMessage = _errorMessage.asReadable;

  int _generation = 0;
  bool _switching = false;
  String? _appliedYear;
  (String?, String?, String?, String?)? _resolvedScope;
  (String?, String?, String?, String?) get _scope => (
    _session.user.value?.id,
    _session.schoolIdHeader,
    _session.actorIdHeader,
    _session.grants.value?.kind,
  );

  void beginSwitch() {
    _generation++;
    _switching = true;
    _resolvedScope = null;
    _linkedStudentIds.value = const [];
    _linkedStudents.value = const [];
    _linkedStudentsResolved.value = false;
    _clearContext();
  }

  String? get activeYearId => _academicYear.selectedYearId.value;

  String? get activeStudentId => activeStudent.value?.id;

  /// The published pupil/year only while its verified session still matches.
  GuardianPupilSelection? get verifiedSelection {
    final scope = _scope;
    final (accountId, schoolId, guardianId, kind) = scope;
    final studentId = activeStudentId;
    final yearId = activeYearId;
    if (_switching ||
        scope != _resolvedScope ||
        kind != 'guardian' ||
        accountId == null ||
        schoolId == null ||
        guardianId == null ||
        studentId == null ||
        yearId == null ||
        yearId != _appliedYear) {
      return null;
    }
    return (
      accountId: accountId,
      schoolId: schoolId,
      guardianId: guardianId,
      studentId: studentId,
      academicYearId: yearId,
    );
  }

  bool get hasLinkedStudents => linkedStudentIds.value.isNotEmpty;

  @override
  void onInit() {
    super.onInit();

    own(
      _academicYear.selectedYearId.stream.listen((id) {
        if (!_switching && id != _appliedYear && activeStudentId != null) {
          unawaited(reloadContext());
        }
      }),
    );
    void invalidateScope() {
      if (_resolvedScope != null && _resolvedScope != _scope) beginSwitch();
    }

    own(_session.grants.stream.listen((_) => invalidateScope()));
    own(_session.user.stream.listen((_) => invalidateScope()));
  }

  Future<void> initializeFromSession({
    String? preferredStudentId,
    String? preferredYearId,
    GuardianChoices? choices,
  }) => _resolve(
    studentId: preferredStudentId,
    yearId: preferredYearId,
    choices: choices,
  );

  Future<void> selectStudent(String studentId, {String? yearId}) async {
    if (!linkedStudentIds.value.contains(studentId)) return;
    await _resolve(studentId: studentId, yearId: yearId);
  }

  Future<void> selectEnrollmentYear(String yearId) async {
    final id = activeStudentId;
    if (id != null) await selectStudent(id, yearId: yearId);
  }

  Future<void> reloadContext() =>
      _resolve(studentId: activeStudentId, yearId: activeYearId);

  Future<void> clearStudent() async {
    ++_generation;
    _clearContext();
    _switching = false;
    await _sessionStorage.writeActiveStudentId(null);
  }

  Future<void> _resolve({
    String? studentId,
    String? yearId,
    GuardianChoices? choices,
  }) async {
    final generation = ++_generation;
    final scope = _scope;
    bool current() => !isClosed && _generation == generation && _scope == scope;
    _switching = true;
    _clearContext();
    _resolvedScope = scope;
    if (!_session.isAuthenticated ||
        _session.grants.value?.kind != 'guardian') {
      _linkedStudentIds.value = const [];
      _linkedStudents.value = const [];
      _linkedStudentsResolved.value = true;
      _switching = false;
      return;
    }
    _isLoading.value = true;
    try {
      final result =
          choices ??
          GuardianChoices.fromJson(
            await _catalogClient().getGuardianChildChoices({}),
            accountId: scope.$1,
          );
      if (!current()) return;
      if (result.accountId != scope.$1 ||
          result.schoolId != scope.$2 ||
          result.guardianId != scope.$3) {
        throw StateError('Guardian profile changed');
      }
      final children = result.children;
      final ids = [for (final child in children) child.id]..sort();
      _linkedStudentIds.value = ids;
      _linkedStudents.value = [...children]
        ..sort((a, b) => a.fullName.compareTo(b.fullName));
      _linkedStudentsResolved.value = true;
      final stored = studentId ?? await _sessionStorage.readActiveStudentId();
      if (!current()) return;
      final child =
          children.where((entry) => entry.id == stored).firstOrNull ??
          (studentId == null && ids.isNotEmpty
              ? children.firstWhere((child) => child.id == ids.first)
              : null);
      if (child == null) {
        _academicYear.applyGuardianChoices(result.years, null);
        await _sessionStorage.writeActiveStudentId(null);
        if (studentId != null) throw StateError('Child unavailable');
        return;
      }
      final placements = result.enrollments.where(
        (e) => e['studentId'] == child.id,
      );
      final available = pupilEnrollmentYears(
        result.years,
        placements,
        child.id,
      );
      if (placements.isNotEmpty && available.isEmpty) {
        throw StateError(systemL10n().noAcademicYearsAvailable);
      }
      bool eligible(String? id) =>
          id != null && available.any((y) => y['id'] == id);
      if (yearId != null && !eligible(yearId)) {
        throw StateError('School year unavailable');
      }
      String? savedYear;
      if (yearId == null && _academicYear.archive) {
        savedYear =
            _academicYear.initialYearId ??
            await _sessionStorage.readAcademicYearIdForSchool(result.schoolId);
      }
      if (!current()) return;
      final selected =
          yearId ??
          (eligible(savedYear) ? savedYear : defaultPupilYear(available));
      final inYear =
          placements.where((e) => e['academicYearId'] == selected).toList()
            ..sort(
              (a, b) => (b['enrollmentIndex'] as int).compareTo(
                a['enrollmentIndex'] as int,
              ),
            );
      final placement = inYear.firstOrNull;
      await _sessionStorage.writeActiveStudentId(child.id);
      if (!current()) return;
      _appliedYear = selected;
      _academicYear.applyGuardianChoices(result.years, selected);
      _enrollmentYears.value = available;
      _classGroupId.value = placement?['classGroupId'] as String?;
      _classLabel.value = placement?['classLabel'] as String?;
      _isEnrolled.value = placement != null;
      _schoolName.value = result.schoolName;
      _schoolTimeZone.value = result.timeZone;
      _activeStudent.value = child;
    } catch (error) {
      if (!current()) return;
      _errorMessage.value = systemL10n().couldNotLoadStudentContext(
        error.toString(),
      );
      if (error is StateError) rethrow;
    } finally {
      if (current()) {
        _switching = false;
        _isLoading.value = false;
      }
    }
  }

  void _clearContext() {
    _activeStudent.value = null;
    _enrollmentYears.value = const [];
    _classGroupId.value = null;
    _classLabel.value = null;
    _schoolName.value = null;
    _schoolTimeZone.value = 'UTC';
    _isEnrolled.value = false;
    _errorMessage.value = '';
    _isLoading.value = false;
  }
}

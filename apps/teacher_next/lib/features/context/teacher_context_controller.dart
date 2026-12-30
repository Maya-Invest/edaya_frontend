import 'dart:async';
import 'package:timezone/timezone.dart' as tz;

import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'teacher_assignment_catalog.dart';
export 'teacher_assignment_catalog.dart'
    show TeacherAssignmentOption, AssignedClass;
import '../auth/session_storage.dart';
import 'academic_year_controller.dart';

class TeacherWorkspaceSelection {
  const TeacherWorkspaceSelection({
    required this.schoolId,
    required this.academicYearId,
    required this.classGroupId,
    this.classSubjectId,
  });
  final String schoolId;
  final String academicYearId;
  final String classGroupId;
  final String? classSubjectId;
}

class TeacherContextController extends LevitController with LevitTasksMixin {
  TeacherContextController({
    required SessionStorage sessionStorage,
    required AppSessionController session,
    required AcademicYearController academicYear,
    required SchoolClientFactory schoolClient,
  }) : _sessionStorage = sessionStorage,
       _session = session,
       _academicYear = academicYear,
       _schoolClient = schoolClient;

  final SessionStorage _sessionStorage;
  final AppSessionController _session;
  final AcademicYearController _academicYear;
  final SchoolClientFactory _schoolClient;

  final _teacherName = LxVar<String?>(null, isSensitive: true);
  late final teacherName = _teacherName.asReadable;
  final _teacherPhotoUrl = LxVar<String?>(null, isSensitive: true);
  late final teacherPhotoUrl = _teacherPhotoUrl.asReadable;
  final _teacherId = LxVar<String?>(null, isSensitive: true);
  late final teacherId = _teacherId.asReadable;
  final _schoolTimeZone = LxVar('UTC');
  late final schoolTimeZone = _schoolTimeZone.asReadable;
  tz.TZDateTime schoolTime(DateTime instant) => tz.TZDateTime.from(
    instant,
    schoolTimeZone.value == 'UTC'
        ? tz.UTC
        : tz.getLocation(schoolTimeZone.value),
  );
  final _schoolName = LxVar<String?>(null, isSensitive: true);
  late final schoolName = _schoolName.asReadable;
  final _assignments = LxVar<List<TeacherAssignmentOption>>(
    const [],
    isSensitive: true,
  );
  late final assignments = _assignments.asReadable;
  final _classByAssignmentId = LxVar<Map<String, String>>(
    {},
    isSensitive: true,
  );
  late final classByAssignmentId = _classByAssignmentId.asReadable;
  final _activeAssignmentId = LxVar<String?>(null);
  late final activeAssignmentId = _activeAssignmentId.asReadable;
  final _assignedClasses = LxVar<List<AssignedClass>>(
    const [],
    isSensitive: true,
  );
  late final assignedClasses = _assignedClasses.asReadable;
  final _taughtClassSubjectIds = LxVar<Set<String>>({});
  late final taughtClassSubjectIds = _taughtClassSubjectIds.asReadable;
  final _assignedClassGroupIds = LxVar<Set<String>>({});
  late final assignedClassGroupIds = _assignedClassGroupIds.asReadable;
  final _read = LxVar<LxStatus<void>>(LxIdle());
  late final LxReadable<bool> isLoading = lxComputed(
    () => _read.value.isWaiting,
  );
  late final LxReadable<bool> loadFailed = lxComputed(
    () => _read.value.hasError,
  );

  /// Something to say about a selection that did load.
  final _notice = LxVar('');
  late final LxReadable<String> errorMessage = lxComputed(
    () => _read.value.hasError
        ? _read.value.failure((message) => message)
        : _notice.value,
  );
  bool confirmedNoAssignments = false;
  void recordLoadFailure(String message) {
    _recent.remove((_session.schoolIdHeader, _session.actorIdHeader));
    confirmedNoAssignments = false;
    _read.value = LxError(message);
  }

  bool _closed = false;
  int _loadGeneration = 0;
  int _profileGeneration = 0;
  int _selectionRevision = 0;

  @override
  Future<void> onClose() async {
    _closed = true;
    await super.onClose();
  }

  @override
  void onInit() {
    super.onInit();

    LxWorker(_session.user, (user) {
      _recent.removeWhere(
        (_, entry) => entry.catalog.workspace.account != user?.id,
      );
    });
    LxWorker(_session.grants, (grants) {
      if (grants?.kind != 'teacher') _clearContext();
    });
  }

  TeacherAssignmentOption? get activeAssignment {
    final id = activeAssignmentId.value;
    if (id == null) {
      return null;
    }
    for (final assignment in assignments.value) {
      if (assignment.id == id) {
        return assignment;
      }
    }
    return null;
  }

  List<String> get visibleClassGroupIds {
    final active = activeAssignment;
    if (active != null) {
      return [active.classGroupId];
    }
    return const [];
  }

  String get teacherInitials {
    final name = teacherName.value?.trim() ?? '';
    if (name.isEmpty) {
      return 'EN';
    }
    final parts = name.split(RegExp(r'\s+')).where((part) => part.isNotEmpty);
    final letters = parts.map((part) => part[0]).take(2).join();
    return letters.toUpperCase();
  }

  TeacherAssignmentCatalog? catalog;
  final _recent =
      <
        (String, String),
        ({TeacherAssignmentCatalog catalog, String? yearLabel})
      >{};

  /// Only picker display data is retained between school visits. Activation
  /// always reads the published year, grants and actual assignments again.
  ({TeacherAssignmentCatalog catalog, String? yearLabel})? recentCatalog(
    String school,
    String actor,
  ) {
    final entry = _recent[(school, actor)];
    if (entry == null ||
        !entry.catalog.fresh ||
        entry.catalog.workspace.account != _session.user.value?.id)
      return null;
    return entry;
  }

  void rememberCatalog(TeacherAssignmentCatalog data, String? yearLabel) {
    if (_closed || data.workspace.account != _session.user.value?.id) return;
    _recent.removeWhere(
      (_, e) =>
          !e.catalog.fresh ||
          e.catalog.workspace.account != data.workspace.account,
    );
    _recent[(data.workspace.school, data.workspace.actor)] = (
      catalog: data,
      yearLabel: yearLabel,
    );
  }

  Future<void> initializeFromSession({
    TeacherAssignmentCatalog? preview,
    String? preferredAssignment,
  }) async {
    if (!_closed)
      await reloadContext(
        preview: preview,
        preferredAssignment: preferredAssignment,
      );
  }

  TeacherWorkspaceSelection? get selection {
    final active = activeAssignment;
    final school = _session.schoolIdHeader;
    final year = _academicYear.selectedYearId.value;
    if (active == null || school == null || year == null) return null;
    return TeacherWorkspaceSelection(
      schoolId: school,
      academicYearId: year,
      classGroupId: active.classGroupId,
      classSubjectId: active.classSubjectId,
    );
  }

  String get _legacySelectionKey =>
      'teacher_v2.class.${_session.grants.value?.schoolId}.${teacherId.value}.${_academicYear.selectedYearId.value}';
  String get _selectionKey => 'teacher_v2.assignment.$_legacySelectionKey';

  Future<void> selectClass(String? classId) async {
    final current = activeAssignment;
    final option = current?.classGroupId == classId
        ? current
        : assignments.value
              .where((item) => item.classGroupId == classId)
              .firstOrNull;
    if (option != null) await selectAssignment(option.id);
  }

  Future<void> selectAssignment(String assignmentId) async {
    final option = assignments.value
        .where((item) => item.id == assignmentId)
        .firstOrNull;
    if (option == null) return;
    _selectionRevision++;
    _activeAssignmentId.value = option.id;
    await _sessionStorage.writeClassSelection(_selectionKey, option.id);
  }

  Future<void>? _pendingLoad;
  String? _pendingKey;
  Future<void> reloadContext({
    TeacherAssignmentCatalog? preview,
    String? preferredAssignment,
  }) {
    final grants = _session.grants.value;
    final key =
        '${grants?.schoolId}/${grants?.actorId}/${_academicYear.selectedYearId.value}/${_session.user.value?.id}/$preferredAssignment';
    final pending = _pendingLoad;
    if (_pendingKey == key && pending != null) return pending;
    _pendingKey = key;
    final next = _loadContext(preview, preferredAssignment);
    _pendingLoad = next;
    return next.whenComplete(() {
      if (identical(_pendingLoad, next)) _pendingLoad = null;
    });
  }

  Future<void> _loadContext(
    TeacherAssignmentCatalog? preview,
    String? preferredAssignment,
  ) async {
    if (_closed) return;
    final generation = ++_loadGeneration;
    final revision = _selectionRevision;
    final grants = _session.grants.value;
    final account = _session.user.value?.id;
    final yearId = _academicYear.selectedYearId.value;
    bool scopeChanged() =>
        _closed ||
        account != _session.user.value?.id ||
        yearId != _academicYear.selectedYearId.value ||
        grants?.schoolId != _session.schoolIdHeader ||
        grants?.actorId != _session.actorIdHeader;
    bool stale() => generation != _loadGeneration || scopeChanged();
    if (account == null || grants == null || grants.kind != 'teacher') {
      _clearContext();
      return;
    }

    confirmedNoAssignments = false;
    final resolvedTeacherId = grants.actorId;
    Levit.batch(() {
      _teacherId.value = resolvedTeacherId;
      _notice.value = '';
      _read.value = yearId == null ? LxIdle() : LxWaiting();
      if (yearId == null) {
        _teacherName.value =
            _session.user.value?.name ?? systemL10n().teacherFallbackName;
        catalog = null;
        _assignments.value = const [];
        _assignedClasses.value = const [];
        _taughtClassSubjectIds.value = {};
        _assignedClassGroupIds.value = {};
      }
    });
    if (yearId == null) return;

    await runLatestOrNull('_loadContext', (task) async {
      try {
        final client = _schoolClient();
        final reads = client.cancelledBy(task.cancelled);
        final workspace = (
          account: account,
          school: grants.schoolId,
          actor: resolvedTeacherId,
          year: yearId,
        );
        final loadMetadata = preview == null || catalog?.workspace != workspace;
        if (loadMetadata) {
          if (catalog?.workspace != workspace) {
            _teacherName.value =
                _session.user.value?.name ?? systemL10n().teacherFallbackName;
            _teacherPhotoUrl.value = null;
          }
          final profileGeneration = ++_profileGeneration;
          unawaited(
            _readTeacherProfile(
              client,
              resolvedTeacherId,
              () => profileGeneration != _profileGeneration || scopeChanged(),
            ),
          );
        }
        final school = loadMetadata
            ? _readSchool(reads, workspace.school, stale)
            : Future<void>.value();
        final data = await readTeacherAssignmentCatalog(
          reads,
          workspace,
          previous: preview ?? catalog,
        );
        task.throwIfCancelled();
        // The timetable's day boundaries depend on the school's time zone.
        await school;
        task.throwIfCancelled();
        if (stale()) return;
        final options = data.options;
        final saved = await _sessionStorage.readClassSelection(_selectionKey);
        task.throwIfCancelled();
        final legacy = saved == null
            ? await _sessionStorage.readClassSelection(_legacySelectionKey)
            : null;
        task.throwIfCancelled();
        if (stale()) return;
        // A user selection during a same-school refresh takes priority if still eligible.
        final preferred = revision == _selectionRevision
            ? preferredAssignment
            : activeAssignmentId.value;
        final selected =
            options.where((option) => option.id == preferred).firstOrNull ??
            options.where((option) => option.id == saved).firstOrNull ??
            options
                .where((option) => option.classGroupId == legacy)
                .firstOrNull ??
            options.firstOrNull;
        Levit.batch(() {
          catalog = data;
          rememberCatalog(data, _academicYear.selectedYearLabel);
          _taughtClassSubjectIds.value = data.scope.classSubjectIds;
          _assignedClassGroupIds.value = data.scope.classGroupIds;
          _classByAssignmentId.value = data.classByAssignmentId;
          _assignedClasses.value = data.classes;
          _assignments.value = options;
          _activeAssignmentId.value = selected?.id;
        });
        confirmedNoAssignments = selected == null;
        if (selected == null) {
          _notice.value = systemL10n().noActiveAssignmentForThisSchoolYear;
        } else if (preferredAssignment == null &&
            saved != null &&
            selected.id != saved) {
          _notice.value =
              systemL10n().yourAssignmentHasChangedAnotherTeachingAssignmentHas;
        }
        await _sessionStorage.writeClassSelection(_selectionKey, selected?.id);
        task.throwIfCancelled();
      } on api.ApiError catch (error) {
        task.throwIfCancelled();
        if (!stale()) {
          recordLoadFailure(systemL10n().couldNotLoadTeachingContext('$error'));
        }
      } on Object catch (error) {
        task.throwIfCancelled();
        if (!stale()) {
          recordLoadFailure(systemL10n().couldNotLoadTeachingContext('$error'));
        }
      } finally {
        if (!stale() && _read.value.isWaiting) {
          _read.value = const LxSuccess(null);
        }
      }
    }, metadata: personalTask);
  }

  Future<void> _readTeacherProfile(
    api.SchoolClient client,
    String id,
    bool Function() stale,
  ) async {
    final fallback =
        _session.user.value?.name ?? systemL10n().teacherFallbackName;
    try {
      final teacher = await client.teachers.get(id);
      if (stale()) return;
      final name = '${teacher['firstName'] ?? ''} ${teacher['lastName'] ?? ''}'
          .trim();
      _teacherName.value = name.isEmpty ? fallback : name;
      _teacherPhotoUrl.value = teacher['photoUrl'] as String?;
    } on Object {
      if (stale()) return;
      _teacherName.value = fallback;
      _teacherPhotoUrl.value = null;
    }
  }

  Future<void> _readSchool(
    api.SchoolClient client,
    String id,
    bool Function() stale,
  ) async {
    try {
      final school = await client.schools.get(id);
      if (stale()) return;
      _schoolName.value = school['name'] as String? ?? id;
      _schoolTimeZone.value = school['timeZone'] as String? ?? 'UTC';
    } on Object {
      if (stale()) return;
      _schoolName.value = id;
      if (catalog?.workspace.school != id) _schoolTimeZone.value = 'UTC';
    }
  }

  void _clearContext() {
    _loadGeneration++;
    _profileGeneration++;
    catalog = null;
    _pendingKey = null;
    if (_closed) return;
    confirmedNoAssignments = false;
    Levit.batch(() {
      _activeAssignmentId.value = null;
      _teacherId.value = null;
      _teacherName.value = null;
      _teacherPhotoUrl.value = null;
      _classByAssignmentId.value = {};
      _schoolName.value = null;
      _schoolTimeZone.value = 'UTC';
      _assignments.value = const [];
      _assignedClasses.value = const [];
      _taughtClassSubjectIds.value = {};
      _assignedClassGroupIds.value = {};
      _notice.value = '';
      _read.value = LxIdle();
    });
  }
}

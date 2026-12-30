import '../offline/teacher_outbox_controller.dart';
import 'dart:convert';
import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../live/entity_queries.dart';
import '../../live/runtime.dart';
import '../calendar/live_calendar_controller.dart';
import '../calendar/teacher_session.dart';
import '../context/academic_year_controller.dart';
import '../../app/search_text.dart';
import '../context/teacher_context_controller.dart';
import 'attendance_draft_queue.dart';
import 'session_logbook_draft_storage.dart';
import 'session_logbook_logic.dart';

enum AttendanceStatus { present, absent, late, excused }

class LiveSessionStudent {
  const LiveSessionStudent({
    required this.studentId,
    required this.fullName,
    required this.initials,
    this.photoUrl,
    this.attendanceId,
    this.status,
    this.reason,
    this.notes,
    this.workflowVersion = 0,
    this.pendingCorrection,
    this.departedAt,
    this.justification,
  });

  final String studentId;
  final String fullName;
  final String initials;
  final String? photoUrl;
  final String? attendanceId;
  final AttendanceStatus? status;
  final String? reason;
  final String? notes;
  final int workflowVersion;
  final Map<String, dynamic>? pendingCorrection;
  final DateTime? departedAt;
  final String? justification;

  LiveSessionStudent copyWith({
    String? attendanceId,
    AttendanceStatus? status,
    String? reason,
    String? notes,
  }) {
    return LiveSessionStudent(
      studentId: studentId,
      fullName: fullName,
      initials: initials,
      photoUrl: photoUrl,
      attendanceId: attendanceId ?? this.attendanceId,
      workflowVersion: workflowVersion,
      pendingCorrection: pendingCorrection,
      departedAt: departedAt,
      justification: justification,
      status: status ?? this.status,
      reason: reason ?? this.reason,
      notes: notes ?? this.notes,
    );
  }
}

class LiveSessionController extends LevitController
    with LevitTasksMixin, WorkspaceBound {
  LiveSessionController({
    required this.sessionId,
    required LiveCalendarController calendar,
    required AcademicYearController academicYear,
    required SchoolClientFactory schoolClient,
    TeacherOutboxStore? outboxStore,
    this.replay,
    TeacherContextController? teacherContext,
    String? Function()? schoolId,
    TeacherOutboxContext? Function()? outboxContext,
  }) : _calendar = calendar,
       _academicYear = academicYear,
       _schoolClient = schoolClient,
       _outboxStore = outboxStore ?? openTeacherOutboxStore(),
       _teacherContext = teacherContext,
       _outboxContext = outboxContext;

  final TeacherOutboxController? replay;
  final String sessionId;
  final LiveCalendarController _calendar;
  final AcademicYearController _academicYear;
  final SchoolClientFactory _schoolClient;
  final TeacherOutboxStore _outboxStore;
  final TeacherContextController? _teacherContext;
  final TeacherOutboxContext? Function()? _outboxContext;

  final _session = LxVar<TeacherSession?>(null, isSensitive: true);
  late final session = _session.asReadable;
  final _students = LxVar<List<LiveSessionStudent>>(
    const [],
    isSensitive: true,
  );
  late final students = _students.asReadable;
  final _subjectMatters = LxVar<List<SessionSubjectMatterOption>>(
    const [],
    isSensitive: true,
  );
  late final subjectMatters = _subjectMatters.asReadable;
  final _errorMessage = LxVar('', isSensitive: true);
  late final errorMessage = _errorMessage.asReadable;
  final _saveMessage = LxVar('');
  late final saveMessage = _saveMessage.asReadable;
  final _logbookMessage = LxVar('');
  late final logbookMessage = _logbookMessage.asReadable;
  final _pendingOutboxCount = LxVar(0);
  late final pendingOutboxCount = _pendingOutboxCount.asReadable;
  final _attendanceSubmitted = LxVar(false);
  late final attendanceSubmitted = _attendanceSubmitted.asReadable;

  /// The class takes attendance once a day: its lessons have no register of
  /// their own. A lesson register taken before a change of mode stays readable.
  final _dailyAttendanceClass = LxVar(false);
  late final dailyAttendanceClass = _dailyAttendanceClass.asReadable;
  final _logbookValidated = LxVar(false);
  late final logbookValidated = _logbookValidated.asReadable;
  int _attendanceVersion = 0;
  int _logbookVersion = 0;
  Map<String, dynamic>? _logbookCorrection;
  final Map<String, String?> _chapterNotes = {};
  final Map<String, bool> _sessionProgress = {};

  @override
  Future<void> onBeforeClose() async {
    try {
      await super.onBeforeClose();
    } finally {
      // Drafts already accepted by the editor must reach local storage.
      await _draftWrite;
    }
  }

  @override
  Future<void> onClose() async {
    replay?.registers.remove(draftWrites);
    await super.onClose();
  }

  @override
  void onInit() {
    super.onInit();

    own(draftWrites, dispose: (queue) => queue.onClose());
    replay?.registers[draftWrites] = (
      id: () => 'attendance-call-$sessionId',
      refresh: load,
    );

    LxWorker(_calendar.sessions, (_) {
      final refreshed = _calendar.sessionById(sessionId);
      // A detail route can refer to a lesson outside the calendar's current
      // week. Refreshing that week must not discard a lesson loaded by ID.
      if (refreshed != null) _session.value = refreshed;
    });
    _session.value = _calendar.sessionById(sessionId);
    unawaited(load());
  }

  String subjectFor(TeacherSession session) {
    return _teacherContext?.assignments.value
            .where(
              (a) =>
                  a.classSubjectId != null &&
                  a.classSubjectId == session.classSubjectId,
            )
            .firstOrNull
            ?.subjectLabel ??
        session.subjectLabel;
  }

  bool get supportsAttendanceRecording {
    final current = session.value;
    if (current == null || current.kind != 'lesson') {
      return false;
    }
    final context = _teacherContext;
    if (context == null) {
      return true;
    }
    final subjectId = current.classSubjectId;
    if (subjectId == null) {
      return false;
    }
    return context.taughtClassSubjectIds.value.contains(subjectId);
  }

  /// A daily-attendance class cannot open a new lesson register.
  bool get takesDailyAttendanceOnly =>
      dailyAttendanceClass.value && !attendanceSubmitted.value;

  bool get supportsLogbook => session.value?.kind == 'lesson';

  /// Nothing written yet, neither the note nor a chapter.
  bool get logbookEmpty =>
      (officialLogbook.value?.isEmpty ?? true) &&
      pendingLogbook.value == null &&
      savedChapterProgress.isEmpty;

  bool get attendanceComplete {
    final roster = students.value;
    if (roster.isEmpty) {
      return false;
    }
    return roster.every((row) => row.status != null);
  }

  Map<String, bool> get _proposedProgress => {
    for (final entry
        in (pendingLogbook.value?['progress'] as List? ?? const [])
            .whereType<Map>())
      entry['matterId'] as String: entry['completed'] as bool,
  };

  final historicalChapters = <String, String?>{};
  String? officialChapterNotes(String id) => _chapterNotes[id];
  String? proposedChapterNotes(String id) {
    final rows = pendingLogbook.value?['progress'] as List?;
    final pending = rows
        ?.whereType<Map>()
        .where((row) => row['matterId'] == id)
        .firstOrNull;
    return pending != null && pending.containsKey('notes')
        ? pending['notes'] as String?
        : _chapterNotes[id];
  }

  Map<String, bool> get savedChapterProgress =>
      Map.unmodifiable(_sessionProgress);
  Map<String, bool> get editableChapterProgress =>
      pendingLogbook.value == null ? savedChapterProgress : _proposedProgress;
  String? _officialNote;
  String? get _editableNote => pendingLogbook.value == null
      ? _officialNote
      : pendingLogbook.value!['sessionNote'] as String?;
  String get correctionReason => _logbookCorrection?['reason'] as String? ?? '';
  int? get _proposalVersion => _logbookCorrection?['version'] as int?;

  final _attendanceError = LxVar('');
  late final attendanceError = _attendanceError.asReadable;
  final _logbookError = LxVar('');
  late final logbookError = _logbookError.asReadable;
  Future<void>? _loading;
  Future<void> load() =>
      _loading ??= _load().whenComplete(() => _loading = null);

  Future<void> _load() async {
    _errorMessage.value = '';
    _attendanceError.value = '';
    _logbookError.value = '';
    await runLatestOrNull('_load', (task) async {
      try {
        await syncPendingOutbox(skipManagedAttendance: replay != null);
        task.throwIfCancelled();
        final client = _schoolClient().cancelledBy(task.cancelled);
        final current =
            _calendar.sessionById(sessionId) ??
            session.value ??
            await _loadSessionById(client);
        task.throwIfCancelled();
        if (workspaceExpired) return;
        _session.value = current;
        if (current == null) return;
        await Future.wait([
          _loadAttendance(current, client, task).catchError((Object error) {
            if (!workspaceExpired && !task.isCancelled)
              _attendanceError.value = systemL10n().couldNotLoadSession(
                '$error',
              );
          }),
          _loadLogbook(current, client).catchError((Object error) {
            if (!workspaceExpired && !task.isCancelled)
              _logbookError.value = systemL10n().couldNotLoadSession('$error');
          }),
        ]);
        task.throwIfCancelled();
      } on Object catch (error) {
        task.throwIfCancelled();
        if (!workspaceExpired)
          _errorMessage.value = systemL10n().couldNotLoadSession('$error');
      }
    }, metadata: personalTask);
  }

  Future<void> _loadAttendance(
    TeacherSession current,
    api.SchoolClient client,
    LevitTaskContext task,
  ) async {
    List<Map<String, dynamic>> studentRows;
    List<Map<String, dynamic>> attendanceRows;
    if (supportsAttendanceRecording) {
      final call = await client.runQuery(AttendanceCallCommands.getCall, {
        'occurrence': lessonAttendanceOccurrence(current.id),
      });
      _attendanceVersion = (call['version'] as num).toInt();
      _attendanceSubmitted.value = call['submitted'] as bool;
      try {
        final group = await client.classGroups.get(current.classGroupId);
        _dailyAttendanceClass.value = group['attendanceMode'] == 'daily';
      } on Object {
        task.throwIfCancelled();
        // Without the class, the server still refuses a call in the wrong mode.
      }
      studentRows = (call['students'] as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();
      if (studentRows.isNotEmpty) {
        try {
          final details = await client.students.listAll(
            entitiesByIds(
              studentRows.map((row) => row['id'] as String).toList(),
            ),
          );
          final photos = {
            for (final row in details) row['id']: row['photoUrl'],
          };
          for (final row in studentRows) {
            row['photoUrl'] = photos[row['id']];
          }
        } on Object {
          task.throwIfCancelled();
          // Portrait enrichment must not hide an authorized historical roster.
        }
      }
      attendanceRows =
          ((attendanceSubmitted.value ? call['records'] : call['entries'])
                  as List)
              .map((row) => Map<String, dynamic>.from(row as Map))
              .toList();
    } else {
      final enrollmentRows = await client.enrollments.listAll(
        activeEnrollmentsForClass(
          current.classGroupId,
          academicYearId: _academicYear.selectedYearId.value,
        ),
      );
      final studentIds = enrollmentRows
          .map((row) => row['studentId'] as String?)
          .whereType<String>()
          .toList();
      studentRows = studentIds.isEmpty
          ? <Map<String, dynamic>>[]
          : await client.students.listAll(entitiesByIds(studentIds));
      attendanceRows = await listAttendanceForOccurrence(
        client.attendance,
        kind: current.kind,
        occurrenceId: current.id,
      );
    }
    task.throwIfCancelled();
    final attendanceByStudent = {
      for (final row in attendanceRows) row['studentId'] as String: row,
    };
    final roster =
        studentRows.map((row) {
          final studentId = row['id'] as String;
          final firstName = row['firstName'] as String? ?? '';
          final lastName = row['lastName'] as String? ?? '';
          final fullName = '$firstName $lastName'.trim();
          final displayName = fullName.isEmpty ? studentId : fullName;
          final attendance = attendanceByStudent[studentId];
          return LiveSessionStudent(
            studentId: studentId,
            fullName: displayName,
            initials: personInitials(displayName),
            photoUrl: row['photoUrl'] as String?,
            attendanceId: attendance?['id'] as String?,
            status: _statusFromApi(attendance?['status'] as String?),
            reason: attendance?['teacherExplanation'] as String?,
            workflowVersion:
                (attendance?['workflowVersion'] as num?)?.toInt() ?? 0,
            pendingCorrection: (attendance?['pendingCorrection'] as Map?)
                ?.cast<String, dynamic>(),
            departedAt: DateTime.tryParse(
              attendance?['departedAt']?.toString() ?? '',
            ),
            justification: attendance?['justificationStatus'] as String?,
            notes: attendance?['notes'] as String?,
          );
        }).toList()..sort(
          (a, b) => searchText(a.fullName).compareTo(searchText(b.fullName)),
        );
    _students.value = roster;
    final queued = (await _outboxStore.listPending())
        .where((entry) => entry.id == 'attendance-call-$sessionId')
        .firstOrNull;
    _draftPending.value = queued != null && !attendanceSubmitted.value;
    _draftConflict.value =
        queued != null && !teacherOutboxEntryIsReplayable(queued);
    if (queued != null &&
        !attendanceSubmitted.value &&
        teacherOutboxEntryIsReplayable(queued)) {
      final entries = ((queued.payload['body'] as Map)['entries'] as List)
          .cast<Map>();
      for (final entry in entries) {
        final status = _statusFromApi(entry['status'] as String?);
        if (status != null)
          _patchStudent(
            entry['studentId'] as String,
            status: status,
            reason: entry['teacherExplanation'] as String?,
            notes: entry['notes'] as String?,
          );
      }
    }
  }

  Future<void> _loadLogbook(
    TeacherSession current,
    api.SchoolClient client,
  ) async {
    if (!supportsLogbook || current.classSubjectId == null) {
      _subjectMatters.value = const [];
      return;
    }

    final context = _outboxContext?.call();
    bool currentContext() {
      final active = _outboxContext?.call();
      return context == null
          ? active == null
          : active != null && context.matches(active);
    }

    final classSubjectId = current.classSubjectId!;
    final matterLinks = await client.classSubjectMatters.listAll({
      'classSubjectId': classSubjectId,
    });
    final matterIds = matterLinks
        .map((row) => row['subjectMatterId'] as String?)
        .whereType<String>()
        .toList();
    final matters = matterIds.isEmpty
        ? <Map<String, dynamic>>[]
        : await client.subjectMatters.listAll(entitiesByIds(matterIds));
    final eligibility = await client.runQuery('get-teacher-workflow-state', {
      'proposal': {
        'workflow': 'logbook',
        'formatVersion': 2,
        'targetId': current.id,
        'sessionNote': null,
        'progress': [],
      },
    });
    if (!currentContext()) return;
    final official = eligibility['official'] as Map;
    historicalChapters
      ..clear()
      ..addEntries(
        (eligibility['historicalReferences'] as List? ?? [])
            .whereType<Map>()
            .map(
              (row) =>
                  MapEntry(row['matterId'] as String, row['notes'] as String?),
            ),
      );
    _sessionProgress
      ..clear()
      ..addEntries(
        (official['progress'] as List).whereType<Map>().map(
          (row) =>
              MapEntry(row['matterId'] as String, row['completed'] as bool),
        ),
      );
    _chapterNotes
      ..clear()
      ..addEntries(
        (official['progress'] as List).whereType<Map>().map(
          (row) => MapEntry(row['matterId'] as String, row['notes'] as String?),
        ),
      );
    _logbookVersion = (eligibility['version'] as num).toInt();
    _logbookValidated.value = eligibility['locked'] as bool;
    _logbookCorrection = (eligibility['corrections'] as List)
        .cast<Map>()
        .where((r) => r['status'] == 'pending')
        .map((r) => Map<String, dynamic>.from(r))
        .firstOrNull;
    _subjectMatters.value = buildSessionSubjectMatters(
      matterLinks: matterLinks,
      subjectMatters: matters,
      fallbackName: systemL10n().chapterFallback,
    );
    _officialNote = official['sessionNote'] as String?;
    _officialLogbook.value = decodeStructuredSessionNote(_officialNote);
    _pendingLogbook.value = (_logbookCorrection?['proposal'] as Map?)
        ?.cast<String, dynamic>();
    await _draftWrite;
    _logbookDrafts.value = await SessionLogbookDraftStorage.load(
      sessionId,
      _outboxContext?.call(),
      _logbookVersion,
      _proposalVersion,
      prefix: schoolStoragePrefix(_schoolClient()),
    );
    if (!currentContext()) return;
    _outboxStore.bindContext(context);
    final queued = await _outboxStore.listPending();
    for (final entry in queued.where(isLegacyLogbookWrite)) {
      final body = entry.payload['body'] as Map?;
      final ops = (entry.payload['progressOps'] as List?)?.whereType<Map>();
      final target =
          (body?['proposal'] as Map?)?['targetId'] ??
          (entry.payload['notePayload'] as Map?)?['id'] ??
          (ops?.firstOrNull?['payload'] as Map?)?['lessonSessionId'] ??
          entry.payload['lessonSessionId'];
      if (target != current.id && entry.id != 'logbook-${current.id}') continue;
      if (!await legacyLogbookWasDelivered(client, entry)) {
        final remaining = await remainingLegacyLogbookPayload(client, entry);
        if (!currentContext()) return;
        final recovered = SessionLogbookDraftStorage.fromQueued(remaining);
        if (recovered.isEmpty && remaining.isNotEmpty) continue;
        await SessionLogbookDraftStorage.archiveQueue(
          current.id,
          context,
          schoolStoragePrefix(client),
          entry,
        );
        final sourceId = (body?['requestId'] ?? entry.idempotencyKey)
            .toString();
        await _persistDrafts(
          SessionLogbookDraftStorage.mergeRecovered(
            logbookDrafts.value,
            recovered,
            sourceId,
          ),
        );
        if (recovered.isNotEmpty)
          _logbookMessage.value = systemL10n().logbookReviewDraft;
      }
      if (!currentContext()) return;
      await _outboxStore.remove(entry.id);
    }
  }

  final _draftPending = LxVar(false);
  late final draftPending = _draftPending.asReadable;
  final _draftConflict = LxVar(false);
  late final draftConflict = _draftConflict.asReadable;
  final _logbookDrafts = LxVar<Map<String, LogbookEdit>>({}, isSensitive: true);
  late final logbookDrafts = _logbookDrafts.asReadable;
  final _officialLogbook = LxVar<StructuredLogbookContent?>(
    null,
    isSensitive: true,
  );
  late final officialLogbook = _officialLogbook.asReadable;
  final _pendingLogbook = LxVar<Map<String, dynamic>?>(null, isSensitive: true);
  late final pendingLogbook = _pendingLogbook.asReadable;
  DateTime schoolTime(DateTime instant) =>
      _teacherContext?.schoolTime(instant) ?? instant.toLocal();
  final draftWrites = AttendanceDraftQueue();

  Future<bool> setAttendanceStatus(
    String studentId,
    AttendanceStatus status, {
    String? reason,
    String? notes,
  }) => draftWrites.add(
    () =>
        _saveAttendanceStatus(studentId, status, reason: reason, notes: notes),
    active: () => !workspaceExpired,
  );

  Future<bool> _saveAttendanceStatus(
    String studentId,
    AttendanceStatus status, {
    String? reason,
    String? notes,
  }) async {
    final current = session.value;
    final row = students.value
        .where((item) => item.studentId == studentId)
        .firstOrNull;
    if (current == null || row == null) {
      return false;
    }
    if (!supportsAttendanceRecording) {
      _saveMessage.value = systemL10n().attendanceRecordingLessonOnly;
      return false;
    }
    if (takesDailyAttendanceOnly) {
      _saveMessage.value = systemL10n().attendanceDailyClassOnly;
      return false;
    }
    _saveMessage.value = '';
    if (attendanceSubmitted.value) {
      _saveMessage.value = systemL10n().attendanceCorrectionHint;
      return false;
    }
    final previous = students.value;
    _patchStudent(studentId, status: status, reason: reason, notes: notes);
    final body = <String, dynamic>{
      'requestId': newSchoolRequestId(),
      'expectedVersion': _attendanceVersion,
      'occurrence': lessonAttendanceOccurrence(current.id),
      'entries': [
        for (final student in students.value)
          if (student.status != null)
            {
              'studentId': student.studentId,
              'status': student.status!.name,
              'notes': student.notes,
              'teacherExplanation': student.reason,
            },
      ],
    };
    final result = await _workflowCommand(
      AttendanceCallCommands.saveDraft,
      body,
      TeacherOutboxKind.attendance,
      'attendance-call-${current.id}',
    );
    if (workspaceExpired) return false;
    _draftPending.value = result == null;
    _draftConflict.value = false;
    if (result != null) {
      _attendanceVersion = (result['version'] as num).toInt();
      return true;
    }
    final queued = (await _outboxStore.listPending())
        .where((entry) => entry.id == 'attendance-call-$sessionId')
        .firstOrNull;
    if (workspaceExpired) return false;
    if (queued != null && teacherOutboxEntryIsReplayable(queued)) return true;
    _students.value = previous;
    _draftConflict.value = true;
    return false;
  }

  Future<void> markAllPresent() async {
    if (attendanceSubmitted.value) return;
    final remaining = students.value
        .where((row) => row.status == null)
        .toList();
    if (remaining.isEmpty) return;
    final previous = students.value;
    _students.value = [
      for (final row in previous)
        if (row.status == null)
          row.copyWith(status: AttendanceStatus.present)
        else
          row,
    ];
    final saved = await setAttendanceStatus(
      remaining.first.studentId,
      AttendanceStatus.present,
    );
    if (!workspaceExpired && !saved) _students.value = previous;
  }

  Future<void> completeAttendance() async {
    if (workspaceExpired || attendanceSubmitted.value) return;
    var reload = false;
    String? notice;
    await runJoin('complete-attendance', (task) async {
      bool current() => !workspaceExpired && !task.isCancelled;
      if (!current()) return;
      try {
        final client = _schoolClient();
        await draftWrites.settled;
        if (!current()) return;
        if (attendanceSubmitted.value) return;
        if (takesDailyAttendanceOnly) {
          _saveMessage.value = systemL10n().attendanceDailyClassOnly;
          return;
        }
        if (!attendanceComplete) {
          _saveMessage.value = systemL10n().attendanceIncomplete;
          return;
        }
        if (replay != null) {
          await replay!.syncPending(attendanceOnly: true);
        } else {
          await syncPendingOutbox(capturedClient: client);
        }
        if (!current()) return;
        final pending = await _outboxStore.listPending();
        if (!current()) return;
        if (pending.any((entry) => entry.id == 'attendance-call-$sessionId')) {
          _saveMessage.value = systemL10n().attendanceSubmitNeedsSync;
          return;
        }
        final call = await client.runQuery(AttendanceCallCommands.getCall, {
          'occurrence': lessonAttendanceOccurrence(sessionId),
        });
        if (!current()) return;
        if (call['submitted'] == true) {
          _attendanceSubmitted.value = true;
          return;
        }
        if (call['version'] != _attendanceVersion) {
          reload = true;
          notice = systemL10n().rollRegisterChanged;
          return;
        }
        final result = await client.runCommand(AttendanceCallCommands.submit, {
          'requestId': newSchoolRequestId(),
          'expectedVersion': call['version'],
          'occurrence': lessonAttendanceOccurrence(sessionId),
          'entries': [],
        });
        if (!current()) return;
        _attendanceVersion = (result['version'] as num).toInt();
        _attendanceSubmitted.value = true;
        reload = true;
      } on Object {
        if (current()) _saveMessage.value = systemL10n().attendanceSubmitFailed;
      }
    }, metadata: personalTask);
    // A running task cannot start another one, so reload once it has ended.
    if (!reload || workspaceExpired) return;
    await load();
    if (notice != null && !workspaceExpired) _saveMessage.value = notice!;
  }

  bool get arrivalWindowActive {
    final current = session.value, now = SchoolClock.of(scope).read();
    return current != null &&
        now.isAfter(current.startsAt) &&
        now.isBefore(current.endsAt);
  }

  Future<void> requestAttendanceCorrection(
    String studentId,
    AttendanceStatus status,
    String reason, {
    String? notes,
    String? teacherExplanation,
  }) async {
    final row = students.value
        .where((s) => s.studentId == studentId)
        .firstOrNull;
    if (row?.attendanceId == null) return;
    final proposal = <String, dynamic>{
      'workflow': 'attendance',
      'targetId': row!.attendanceId,
      'status': status.name,
      'notes': notes ?? row.notes,
      'teacherExplanation': teacherExplanation ?? row.reason,
    };
    final result = await _workflowCommand(
      row.pendingCorrection == null
          ? 'request-teacher-correction'
          : 'revise-teacher-correction',
      {
        'requestId': newSchoolRequestId(),
        if (row.pendingCorrection != null)
          'correctionId': row.pendingCorrection!['id'],
        'expectedVersion':
            row.pendingCorrection?['version'] ?? row.workflowVersion,
        'reason': reason,
        'proposal': proposal,
      },
      TeacherOutboxKind.correction,
      'attendance-correction-${row.attendanceId}',
    );
    if (result != null) await load();
  }

  Future<bool> recordArrival(String studentId) =>
      _recordMovement(studentId, departure: false);
  Future<bool> recordDeparture(String studentId) =>
      _recordMovement(studentId, departure: true);
  Future<bool> _recordMovement(
    String studentId, {
    required bool departure,
  }) async {
    final row = students.value
        .where((s) => s.studentId == studentId)
        .firstOrNull;
    if (row?.attendanceId == null) return false;
    final id = '${departure ? 'departure' : 'arrival'}-${row!.attendanceId}';
    final queued = (await _outboxStore.listPending())
        .where(
          (entry) => entry.id == id && teacherOutboxEntryIsReplayable(entry),
        )
        .firstOrNull;
    final result = await _workflowCommand(
      departure
          ? AttendanceCallCommands.departure
          : AttendanceCallCommands.arrival,
      (queued?.payload['body'] as Map?)?.cast<String, dynamic>() ??
          {
            'requestId': newSchoolRequestId(),
            'recordId': row.attendanceId,
            'expectedVersion': row.workflowVersion,
            'occurredAt': SchoolClock.of(
              scope,
            ).read().toUtc().toIso8601String(),
          },
      TeacherOutboxKind.attendance,
      id,
    );
    if (result != null) await load();
    return result != null ||
        saveMessage.value == systemL10n().attendanceSavedLocally;
  }

  Future<Map<String, dynamic>?> _workflowCommand(
    String command,
    Map<String, dynamic> body,
    TeacherOutboxKind kind,
    String id, {
    String? logbookSection,
  }) async {
    if (workspaceExpired) return null;
    final feedback = logbookSection == null ? _saveMessage : _logbookMessage;
    _outboxStore.bindContext(_outboxContext?.call());
    try {
      final result = await _schoolClient().runCommand(command, body);
      if (workspaceExpired) return null;
      await _outboxStore.remove(id);
      if (workspaceExpired) return null;
      feedback.value = kind == TeacherOutboxKind.correction
          ? systemL10n().workflowCorrectionPending
          : '';
      return result;
    } on Object catch (error) {
      if (workspaceExpired || error is StaleWorkspace) return null;
      final retryable = isRetryableTeacherWriteFailure(error);
      await _outboxStore.enqueue(
        buildTeacherOutboxEntry(
          id: id,
          kind: kind,
          idempotencyKey: id,
          payload: {
            'command': command,
            'body': body,
            if (logbookSection != null) 'section': logbookSection,
          },
          lastError: '$error',
          state: retryable
              ? TeacherOutboxState.pending
              : TeacherOutboxState.conflict,
        ),
      );
      if (workspaceExpired) return null;
      final remaining = await _outboxStore.pendingCount();
      if (workspaceExpired) return null;
      _pendingOutboxCount.value = remaining;
      feedback.value = retryable
          ? systemL10n().attendanceSavedLocally
          : logbookSection == null
          ? systemL10n().attendanceSaveFailed
          : '${systemL10n().logbookNotSaved} · $error';
      return null;
    }
  }

  Future<bool> saveLogbook(LogbookEdit edit) async {
    final current = session.value;
    if (current == null || !supportsLogbook || current.classSubjectId == null)
      return false;
    final correctionReason = edit.reason;
    final encodedNote = edit.note == null
        ? _editableNote
        : encodeStructuredSessionNote(edit.note!);
    final mergedProgress = {...editableChapterProgress};
    final notes = {..._chapterNotes};
    for (final row
        in (pendingLogbook.value?['progress'] as List? ?? [])
            .whereType<Map>()) {
      if (row.containsKey('notes'))
        notes[row['matterId'] as String] = row['notes'] as String?;
    }
    if (edit.chapterId case final String chapter) {
      if (!subjectMatters.value.any((m) => m.id == chapter)) return false;
      if (edit.removed) {
        mergedProgress.remove(chapter);
      } else {
        mergedProgress[chapter] = edit.completed!;
        if (edit.chapterNotes != null) notes[chapter] = edit.chapterNotes;
      }
    }
    final proposal = <String, dynamic>{
      'workflow': 'logbook',
      'formatVersion': 2,
      'targetId': current.id,
      'sessionNote': encodedNote,
      'progress': [
        for (final entry in mergedProgress.entries)
          {
            'matterId': entry.key,
            'completed': entry.value,
            if (notes.containsKey(entry.key)) 'notes': notes[entry.key],
          },
      ],
    };
    if (logbookValidated.value && correctionReason.trim().isEmpty) {
      return false;
    }
    final command = logbookValidated.value
        ? (_logbookCorrection == null
              ? 'request-teacher-correction'
              : 'revise-teacher-correction')
        : 'save-teacher-logbook';
    final body = <String, dynamic>{
      'requestId': newSchoolRequestId(),
      'expectedVersion': _logbookCorrection?['version'] ?? _logbookVersion,
      if (_logbookCorrection != null) 'correctionId': _logbookCorrection!['id'],
      'proposal': proposal,
      if (logbookValidated.value) 'reason': correctionReason,
    };
    final outboxId = 'logbook-${current.id}';
    _outboxStore.bindContext(_outboxContext?.call());
    final previous = (await _outboxStore.listPending())
        .where(
          (entry) =>
              entry.id == outboxId && teacherOutboxEntryIsReplayable(entry),
        )
        .firstOrNull;
    if (previous != null && isLegacyLogbookWrite(previous)) {
      await _loadLogbook(current, _schoolClient());
      _logbookMessage.value = systemL10n().logbookReviewDraft;
      return false;
    }
    if (previous != null) {
      final priorBody = Map<String, dynamic>.from(
        previous.payload['body'] as Map,
      );
      final priorCommand = previous.payload['command'] as String;
      final priorProposal = Map<String, dynamic>.from(
        priorBody['proposal'] as Map,
      );
      final section = previous.payload['section'] as String?;
      final delivered = await _workflowCommand(
        priorCommand,
        priorBody,
        previous.kind,
        outboxId,
        logbookSection: section ?? edit.key,
      );
      if (delivered == null) return false;
      final same =
          jsonEncode(priorProposal) == jsonEncode(proposal) &&
          priorBody['reason'] == body['reason'];
      await _acceptLogbookSave(
        priorCommand,
        delivered,
        priorProposal,
        same ? edit.key : null,
      );
      if (same) return true;
      return saveLogbook(edit);
    }
    final result = await _workflowCommand(
      command,
      body,
      logbookValidated.value
          ? TeacherOutboxKind.correction
          : TeacherOutboxKind.logbook,
      outboxId,
      logbookSection: edit.key,
    );
    if (result == null) return false;
    await _acceptLogbookSave(command, result, proposal, edit.key);
    return true;
  }

  Future<void> _acceptLogbookSave(
    String command,
    Map<String, dynamic> result,
    Map<String, dynamic> proposal,
    String? completedSection,
  ) async {
    if (command == 'save-teacher-logbook') {
      _logbookVersion = (result['version'] as num).toInt();
      _sessionProgress
        ..clear()
        ..addEntries(
          (proposal['progress'] as List).whereType<Map>().map(
            (row) =>
                MapEntry(row['matterId'] as String, row['completed'] as bool),
          ),
        );
      _chapterNotes
        ..clear()
        ..addEntries(
          (proposal['progress'] as List).whereType<Map>().map(
            (row) =>
                MapEntry(row['matterId'] as String, row['notes'] as String?),
          ),
        );
      historicalChapters.removeWhere(
        (id, _) => _sessionProgress.containsKey(id),
      );
      _officialNote = proposal['sessionNote'] as String?;
      _officialLogbook.value = decodeStructuredSessionNote(_officialNote);
      unawaited(_calendar.loadCalendarData());
    } else {
      _logbookCorrection = result;
      _pendingLogbook.value = proposal;
    }
    final remaining = SessionLogbookDraftStorage.resolveSection(
      logbookDrafts.value,
      completedSection,
    );
    await _persistDrafts(remaining);
  }

  Future<void> _draftWrite = Future.value();
  Future<void> persistDraft(LogbookEdit edit) =>
      _persistDrafts({...logbookDrafts.value, edit.key: edit});

  Future<void> _persistDrafts(Map<String, LogbookEdit> drafts) {
    if (workspaceExpired) return Future.value();
    _logbookDrafts.value = drafts;
    final context = _outboxContext?.call();
    final version = _logbookVersion;
    final proposalVersion = _proposalVersion;
    final prefix = schoolStoragePrefix(_schoolClient());
    final write = _draftWrite.then(
      (_) => SessionLogbookDraftStorage.save(
        sessionId,
        context,
        version,
        proposalVersion,
        drafts,
        prefix: prefix,
      ),
    );
    _draftWrite = write.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return write;
  }

  LogbookEdit generalEditorValue() =>
      logbookDrafts.value['general'] ??
      LogbookEdit.general(
        decodeStructuredSessionNote(_editableNote),
        reason: correctionReason,
      );
  LogbookEdit chapterEditorValue(String id) =>
      logbookDrafts.value['chapter:$id'] ??
      LogbookEdit.chapter(
        id,
        editableChapterProgress[id] ?? false,
        chapterNotes: proposedChapterNotes(id),
        reason: correctionReason,
      );

  Future<void> retryAttendanceDraft() async {
    final id = 'attendance-call-$sessionId';
    final draft = (await _outboxStore.listPending())
        .where((entry) => entry.id == id)
        .firstOrNull;
    if (draft != null && teacherOutboxEntryIsReplayable(draft)) {
      try {
        await syncTeacherOutboxEntry(_schoolClient(), draft);
        await _outboxStore.remove(id);
      } on Object catch (error) {
        _saveMessage.value = error.toString();
        return;
      }
    }
    _saveMessage.value = '';
    await load();
  }

  Future<int> syncPendingOutbox({
    bool skipManagedAttendance = false,
    api.SchoolClient? capturedClient,
  }) async {
    if (workspaceExpired) return 0;
    final client = capturedClient ?? _schoolClient();
    _outboxStore.bindContext(_outboxContext?.call());
    final pending = await _outboxStore.listPending();
    var syncedCount = 0;
    if (workspaceExpired) return 0;
    for (final entry in pending) {
      if (workspaceExpired) return syncedCount;
      final body = entry.payload['body'] as Map?;
      // Bodies queued before the shared commands call it `anchor`.
      final anchor = (body?['occurrence'] ?? body?['anchor']) as Map?;
      final proposal = body?['proposal'] as Map?;
      final lessonSessionId =
          anchor?['lessonSessionId'] as String? ??
          proposal?['targetId'] as String? ??
          entry.payload['lessonSessionId'] as String? ??
          (entry.payload['notePayload'] is Map
              ? (entry.payload['notePayload'] as Map)['id'] as String?
              : null);
      if (skipManagedAttendance &&
          (entry.kind == TeacherOutboxKind.attendance ||
              proposal?['workflow'] == 'attendance'))
        continue;
      final matchesSession = switch (entry.kind) {
        TeacherOutboxKind.attendance =>
          (lessonSessionId == sessionId ||
                  students.value.any(
                    (row) => row.attendanceId == body?['recordId'],
                  )) &&
              supportsAttendanceRecording,
        TeacherOutboxKind.logbook =>
          lessonSessionId == sessionId && supportsLogbook,
        TeacherOutboxKind.correction => lessonSessionId == sessionId,
        _ => false,
      };
      if (!matchesSession || !teacherOutboxEntryIsReplayable(entry)) {
        continue;
      }
      try {
        await syncTeacherOutboxEntry(client, entry);
        if (workspaceExpired) return syncedCount;
        await _outboxStore.remove(entry.id);
        syncedCount++;
      } on Object catch (error) {
        if (workspaceExpired) return syncedCount;
        await _outboxStore.upsert(
          entry.copyWith(
            state: isRetryableTeacherWriteFailure(error)
                ? TeacherOutboxState.failed
                : TeacherOutboxState.rejected,
            attemptCount: entry.attemptCount + 1,
            lastError: '$error',
            updatedAt: DateTime.now(),
          ),
        );
      }
    }
    if (workspaceExpired) return syncedCount;
    final remaining = await _outboxStore.pendingCount();
    if (!workspaceExpired) _pendingOutboxCount.value = remaining;
    return syncedCount;
  }

  void _patchStudent(
    String studentId, {
    String? attendanceId,
    required AttendanceStatus status,
    String? reason,
    String? notes,
  }) {
    _students.value = [
      for (final item in students.value)
        if (item.studentId == studentId)
          item.copyWith(
            attendanceId: attendanceId,
            status: status,
            reason: reason,
            notes: notes,
          )
        else
          item,
    ];
  }

  Future<TeacherSession?> _loadSessionById(api.SchoolClient client) async {
    try {
      final lesson = await client.lessonSessions.get(sessionId);
      final startsAt = DateTime.tryParse('${lesson['startsAt']}');
      final endsAt = DateTime.tryParse('${lesson['endsAt']}');
      if (startsAt == null || endsAt == null) {
        return null;
      }
      return TeacherSession(
        id: lesson['id'] as String? ?? sessionId,
        title: lesson['displayLabel'] as String? ?? sessionId,
        kind: 'lesson',
        startsAt: startsAt,
        endsAt: endsAt,
        classGroupId: lesson['classGroupId'] as String? ?? '',
        classLabel:
            _teacherContext?.assignedClasses.value
                .where((c) => c.id == lesson['classGroupId'])
                .firstOrNull
                ?.label ??
            lesson['classGroupId'] as String? ??
            '',
        subjectLabel:
            _teacherContext?.assignments.value
                .where((a) => a.classSubjectId == lesson['classSubjectId'])
                .firstOrNull
                ?.subjectLabel ??
            lesson['displayLabel'] as String? ??
            '',
        classSubjectId: lesson['classSubjectId'] as String?,
        status: lesson['status'] as String?,
      );
    } on api.ApiError catch (error) {
      if (error.status == 404) return null;
      rethrow;
    }
  }

  AttendanceStatus? _statusFromApi(String? value) {
    return switch (value) {
      'present' => AttendanceStatus.present,
      'absent' => AttendanceStatus.absent,
      'late' => AttendanceStatus.late,
      'excused' => AttendanceStatus.excused,
      _ => null,
    };
  }
}

Map<String, dynamic> offlineLessonSessionPayload({
  required TeacherSession session,
  required String? schoolId,
  required String sessionNote,
}) {
  return {
    'id': session.id,
    if (schoolId != null && schoolId.isNotEmpty) 'schoolId': schoolId,
    'classGroupId': session.classGroupId,
    if (session.classSubjectId != null)
      'classSubjectId': session.classSubjectId,
    'startsAt': session.startsAt.toUtc().toIso8601String(),
    'endsAt': session.endsAt.toUtc().toIso8601String(),
    'displayLabel': session.title,
    'sessionNote': normalizeSessionNote(sessionNote),
  };
}

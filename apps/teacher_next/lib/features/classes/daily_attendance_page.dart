import '../offline/teacher_outbox_controller.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import '../session/roll_call.dart';
import '../session/attendance_draft_queue.dart';
import '../session/live_session_controller.dart';
import '../../live/runtime.dart';
import '../../app/search_text.dart';
import '../../app/teacher_page.dart';
import '../../app/when.dart';
import '../../app/words.dart';
import '../../app/workspace_navigation.dart';
import 'dart:async';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../context/teacher_context_controller.dart';

String _sortName(Map<String, dynamic> row) =>
    searchText('${row['firstName']} ${row['lastName']}');

class DailyAttendanceController extends LevitController with WorkspaceBound {
  DailyAttendanceController({
    required this.classId,
    required this.client,
    required this.outbox,
    this.replay,
    DateTime? schoolDay,
  }) : _date = LxVar(schoolDay ?? SchoolClock.now());
  final String classId;
  final SchoolClientFactory client;
  final TeacherOutboxStore outbox;
  final TeacherOutboxController? replay;
  @override
  Future<void> onClose() async {
    replay?.registers.remove(draftWrites);
    await super.onClose();
  }

  final LxVar<DateTime> _date;
  LxReadable<DateTime> get date => _date.asReadable;
  void selectDate(DateTime value) => _date.value = value;
  void clearDay() {
    _rows.value = [];
    _message.value = "";
  }

  final _rows = LxVar<List<Map<String, dynamic>>>([], isSensitive: true);
  late final rows = _rows.asReadable;
  final _submitted = LxVar(false);
  late final submitted = _submitted.asReadable;
  final _busy = LxVar(false);
  late final busy = _busy.asReadable;
  final draftWrites = AttendanceDraftQueue();
  final _message = LxVar('');
  late final message = _message.asReadable;
  final _draftPending = LxVar(false);
  late final draftPending = _draftPending.asReadable;
  final _draftConflict = LxVar(false);
  late final draftConflict = _draftConflict.asReadable;
  int version = 0;
  Map<String, dynamic> get anchor => {
    'kind': 'daily',
    'classGroupId': classId,
    'date': DateTime.utc(
      date.value.year,
      date.value.month,
      date.value.day,
    ).toIso8601String(),
  };
  String get draftId => 'daily-$classId-${anchor['date']}';
  @override
  void onInit() {
    super.onInit();
    own(draftWrites, dispose: (queue) => queue.onClose());
    replay?.registers[draftWrites] = (id: () => draftId, refresh: load);
    unawaited(load());
  }

  int _load = 0;
  Future<void> load() async {
    final revision = ++_load;
    final day = date.value;
    bool current() =>
        !workspaceExpired && day == date.value && revision == _load;
    if (!current()) return;
    _message.value = '';
    _busy.value = true;
    try {
      final captured = client();
      final call = await captured.runQuery(AttendanceCallCommands.getCall, {
        'occurrence': anchor,
      });
      if (!current()) return;
      version = (call['version'] as num).toInt();
      _submitted.value = call['submitted'] as bool;
      final queued = (await outbox.listPending())
          .where((entry) => entry.id == draftId)
          .firstOrNull;
      if (!current()) return;
      _draftPending.value = queued != null && !submitted.value;
      _draftConflict.value =
          queued != null && !teacherOutboxEntryIsReplayable(queued);
      final entries =
          (submitted.value
                  ? call['records'] as List
                  : queued != null && teacherOutboxEntryIsReplayable(queued)
                  ? (queued.payload['body'] as Map)['entries'] as List
                  : call['entries'] as List)
              .cast<Map>();
      final students = (call['students'] as List).cast<Map>();
      final photos = <String, String?>{};
      if (students.isNotEmpty) {
        try {
          for (final student in await captured.students.listAll(
            entitiesByIds(students.map((s) => s['id'] as String).toList()),
          )) {
            photos[student['id'] as String] = student['photoUrl'] as String?;
          }
        } on Object {
          /* Portraits are optional on historical rosters. */
        }
      }
      if (!current()) return;
      final records = (call['records'] as List).cast<Map>();
      _rows.value = [
        for (final student in students)
          {
            ...Map<String, dynamic>.from(student),
            // The pupil's own school status is not a mark on this register.
            'status': null,
            ...Map<String, dynamic>.from(
              entries
                      .where((row) => row['studentId'] == student['id'])
                      .firstOrNull ??
                  {},
            ),
            'id': student['id'],
            'photoUrl': photos[student['id']],
            'record': records
                .where((row) => row['studentId'] == student['id'])
                .firstOrNull,
          },
      ]..sort((a, b) => _sortName(a).compareTo(_sortName(b)));
    } on Object catch (error) {
      if (!current()) return;
      _rows.value = [];
      _message.value = '$error';
    } finally {
      if (current()) _busy.value = false;
    }
  }

  Future<bool> setStatus(
    String studentId,
    String status, {
    String? reason,
    String? notes,
    String? teacherExplanation,
  }) async {
    if (workspaceExpired || busy.value) return false;
    final row = rows.value.where((s) => s['id'] == studentId).firstOrNull;
    if (row == null) return false;
    if (submitted.value) {
      if (reason?.trim().isEmpty ?? true) return false;
      final record = row['record'] as Map;
      final proposal = {
        'workflow': 'attendance',
        'targetId': record['id'],
        'status': status,
        'notes': notes ?? record['notes'],
        'teacherExplanation':
            teacherExplanation ?? record['teacherExplanation'],
      };
      final pending = record['pendingCorrection'] as Map?;
      final result = await send(
        pending == null
            ? 'request-teacher-correction'
            : 'revise-teacher-correction',
        {
          'requestId': newSchoolRequestId(),
          'expectedVersion':
              pending?['version'] ?? record['workflowVersion'] ?? 0,
          if (pending != null) 'correctionId': pending['id'],
          'proposal': proposal,
          'reason': reason,
        },
        'correction-${record['id']}',
        TeacherOutboxKind.correction,
      );
      if (result != null) await load();
      return result != null ||
          message.value == systemL10n().attendanceSavedLocally;
    }
    return draftWrites.add(
      () => _setDraftStatus(studentId, status, notes, teacherExplanation),
      active: () => !workspaceExpired,
    );
  }

  Future<bool> _setDraftStatus(
    String studentId,
    String status,
    String? notes,
    String? teacherExplanation,
  ) async {
    final previous = rows.value;
    _rows.value = [
      for (final current in rows.value)
        current['id'] == studentId
            ? {
                ...current,
                'status': status,
                'notes': notes ?? current['notes'],
                'teacherExplanation':
                    teacherExplanation ?? current['teacherExplanation'],
              }
            : current,
    ];
    return _saveDraft(previous);
  }

  Future<bool> _saveDraft(List<Map<String, dynamic>> previous) async {
    final id = draftId;
    final result = await send(
      AttendanceCallCommands.saveDraft,
      {
        'requestId': newSchoolRequestId(),
        'expectedVersion': version,
        'occurrence': anchor,
        'entries': [
          for (final current in rows.value)
            if (current['status'] != null)
              {
                'studentId': current['id'],
                'status': current['status'],
                'notes': current['notes'],
                'teacherExplanation': current['teacherExplanation'],
              },
        ],
      },
      id,
      TeacherOutboxKind.attendance,
    );
    if (workspaceExpired || draftId != id) return false;
    _draftPending.value = result == null;
    _draftConflict.value = false;
    if (result != null) {
      version = (result['version'] as num).toInt();
      return true;
    }
    if (message.value == systemL10n().attendanceSavedLocally) return true;
    _rows.value = previous;
    _draftConflict.value = true;
    return false;
  }

  Future<Map<String, dynamic>?> send(
    String command,
    Map<String, dynamic> body,
    String id,
    TeacherOutboxKind kind,
  ) async {
    if (workspaceExpired) return null;
    final exclusive = command != AttendanceCallCommands.saveDraft;
    if (exclusive) _busy.value = true;
    try {
      final result = await client().runCommand(command, body);
      if (workspaceExpired) return null;
      await outbox.remove(id);
      if (workspaceExpired) return null;
      _message.value = kind == TeacherOutboxKind.correction
          ? systemL10n().workflowCorrectionPending
          : '';
      return result;
    } on Object catch (error) {
      if (workspaceExpired || error is StaleWorkspace) return null;
      final retryable = isRetryableTeacherWriteFailure(error);
      await outbox.enqueue(
        buildTeacherOutboxEntry(
          id: id,
          kind: kind,
          idempotencyKey: id,
          payload: {'command': command, 'body': body},
          lastError: '$error',
          state: retryable
              ? TeacherOutboxState.pending
              : TeacherOutboxState.conflict,
        ),
      );
      if (workspaceExpired) return null;
      _message.value = retryable
          ? systemL10n().attendanceSavedLocally
          : '$error';
      return null;
    } finally {
      if (exclusive && !workspaceExpired) _busy.value = false;
    }
  }

  bool get arrivalWindowActive {
    final now = SchoolClock.of(scope).read().toUtc();
    final start = DateTime.parse(anchor['date'] as String);
    return !now.isBefore(start) &&
        now.isBefore(start.add(const Duration(days: 1)));
  }

  Future<bool> recordArrival(
    Map<String, dynamic> row, {
    bool departure = false,
  }) async {
    final record = row['record'] as Map;
    final id = '${departure ? 'departure' : 'arrival'}-${record['id']}';
    final queued = (await outbox.listPending())
        .where(
          (entry) => entry.id == id && teacherOutboxEntryIsReplayable(entry),
        )
        .firstOrNull;
    final result = await send(
      departure
          ? AttendanceCallCommands.departure
          : AttendanceCallCommands.arrival,
      (queued?.payload['body'] as Map?)?.cast<String, dynamic>() ??
          {
            'requestId': newSchoolRequestId(),
            'recordId': record['id'],
            'expectedVersion': record['workflowVersion'] ?? 0,
            'occurredAt': SchoolClock.of(
              scope,
            ).read().toUtc().toIso8601String(),
          },
      id,
      TeacherOutboxKind.attendance,
    );
    if (result != null) await load();
    return result != null ||
        message.value == systemL10n().attendanceSavedLocally;
  }

  Future<void> markRemainingPresent() async {
    if (busy.value ||
        submitted.value ||
        !rows.value.any((s) => s['status'] == null))
      return;
    final previous = rows.value;
    _rows.value = [
      for (final row in previous)
        if (row['status'] == null) {...row, 'status': 'present'} else row,
    ];
    await draftWrites.add(
      () => _saveDraft(previous),
      active: () => !workspaceExpired,
    );
  }

  Future<void> syncDraft() async {
    if (busy.value || workspaceExpired) return;
    final id = draftId;
    bool current() => !workspaceExpired && draftId == id;
    _busy.value = true;
    try {
      final captured = client();
      for (final entry in await outbox.listPending()) {
        if (!current()) return;
        if (entry.id != id) continue;
        if (!teacherOutboxEntryIsReplayable(entry)) {
          _message.value =
              entry.lastError ?? systemL10n().attendanceSubmitNeedsSync;
          return;
        }
        await syncTeacherOutboxEntry(captured, entry);
        if (!current()) return;
        await outbox.remove(entry.id);
      }
      if (current()) await load();
    } on Object catch (error) {
      if (current()) _message.value = '$error';
    } finally {
      if (current()) _busy.value = false;
    }
  }

  Future<void> finish() async {
    if (workspaceExpired || submitted.value || busy.value) return;
    final occurrence = anchor;
    final id = draftId;
    final revision = _load;
    bool current() => !workspaceExpired && _load == revision && id == draftId;
    late final SchoolClient captured;
    try {
      captured = client();
    } catch (error) {
      if (current()) _message.value = '$error';
      return;
    }
    await draftWrites.settled;
    if (!current() || submitted.value || busy.value) return;
    if (rows.value.isEmpty || rows.value.any((s) => s['status'] == null)) {
      _message.value = systemL10n().attendanceIncomplete;
      return;
    }
    _busy.value = true;
    try {
      for (final entry in await outbox.listPending()) {
        if (!current()) return;
        if (entry.id == id) {
          if (!teacherOutboxEntryIsReplayable(entry)) {
            throw StateError(systemL10n().attendanceSubmitNeedsSync);
          }
          await syncTeacherOutboxEntry(captured, entry);
          if (!current()) return;
          await outbox.remove(entry.id);
        }
      }
      if (!current()) return;
      final call = await captured.runQuery(AttendanceCallCommands.getCall, {
        'occurrence': occurrence,
      });
      if (!current()) return;
      if (call['submitted'] == true || call['version'] != version) {
        await load();
        if (!workspaceExpired && draftId == id && !submitted.value) {
          _message.value = systemL10n().rollRegisterChanged;
        }
        return;
      }
      await captured.runCommand(AttendanceCallCommands.submit, {
        'requestId': newSchoolRequestId(),
        'expectedVersion': call['version'],
        'occurrence': occurrence,
        'entries': [],
      });
      if (current()) await load();
    } on Object catch (error) {
      if (current()) _message.value = '$error';
    } finally {
      if (current()) _busy.value = false;
    }
  }
}

class DailyAttendancePage extends LScopedView<DailyAttendanceController> {
  const DailyAttendancePage({
    super.key,
    required this.classId,
    this.initialDate,
  });
  final String classId;
  final DateTime? initialDate;
  @override
  List<Object?> get args => [classId, initialDate];

  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<DailyAttendanceController>(
        () => DailyAttendanceController(
          classId: classId,
          client: scope.find<SchoolClientFactory>(),
          outbox: scope.find<TeacherOutboxStore>(),
          replay: scope.find<TeacherOutboxController>(),
          schoolDay:
              initialDate ??
              scope.find<TeacherContextController>().schoolTime(
                SchoolClock.of(scope).read(),
              ),
        ),
      );
  @override
  Widget buildView(BuildContext context, DailyAttendanceController controller) {
    final c = controller;
    final teacher = context.levit.find<TeacherContextController>();
    final classes = teacher.assignedClasses.value;
    final today = teacher.schoolTime(SchoolClock.of(LScope.of(context)).read());
    final day = c.date.value;
    final registers = classes
        .where(
          (g) =>
              g.dailyAttendance &&
              teacher.assignments.value.any(
                (a) => a.classGroupId == g.id && a.isHomeroom,
              ),
        )
        .toList();
    Future<void> show(DateTime date) async {
      await c.draftWrites.settled;
      if (c.isClosed) return;
      c.selectDate(date);
      c.clearDay();
      await c.load();
    }

    Future<void> pick() async {
      final date = await showWorkspaceDatePicker(
        context: context,
        initialDate: day,
        firstDate: DateTime(2020),
        lastDate: today,
      );
      if (date != null) await show(date);
    }

    Future<void> change(String id) async {
      await c.draftWrites.settled;
      if (!context.mounted) return;
      await teacher.selectClass(id);
      if (!context.mounted) return;
      context.replace(
        Uri(
          pathSegments: ['', 'classes', id, 'attendance'],
          queryParameters: {'date': day.toIso8601String().substring(0, 10)},
        ).toString(),
      );
    }

    final colors = MobileColors.of(context);
    return TeacherPage(
      title: context.tr.dailyAttendance,
      subtitle: classes.where((g) => g.id == classId).firstOrNull?.label,
      parent: '/classes/${Uri.encodeComponent(classId)}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MobileWidth(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: MobileOnFrame(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (registers.length > 1)
                      MobileChoices<String>(
                        values: [for (final g in registers) g.id],
                        selected: classId,
                        labelOf: (id) =>
                            registers.firstWhere((g) => g.id == id).label,
                        onSelected: change,
                      ),
                    Row(
                      children: [
                        IconButton(
                          tooltip: words(
                            context,
                            'Jour précédent',
                            'Previous day',
                          ),
                          color: colors.onFrame,
                          onPressed: c.busy.value
                              ? null
                              : () => show(
                                  DateTime(day.year, day.month, day.day - 1),
                                ),
                          icon: const Icon(Icons.chevron_left),
                        ),
                        Expanded(
                          child: TextButton.icon(
                            key: const ValueKey('register-date'),
                            style: TextButton.styleFrom(
                              foregroundColor: colors.onFrame,
                            ),
                            onPressed: c.busy.value ? null : pick,
                            icon: const Icon(Icons.calendar_today_outlined),
                            label: Text(
                              toBeginningOfSentence(dayText(context, day)),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: words(context, 'Jour suivant', 'Next day'),
                          color: colors.onFrame,
                          onPressed: c.busy.value || !_before(day, today)
                              ? null
                              : () => show(
                                  DateTime(day.year, day.month, day.day + 1),
                                ),
                          icon: const Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: MobileSheet(
              child: RollCall(
                key: ValueKey(c.draftId),
                rows: [for (final r in c.rows.value) _dailyPupil(r)],
                submitted: c.submitted.value,
                busy: c.busy.value,
                savingDraft: c.draftWrites.writing.value,
                pending: c.draftPending.value,
                conflict: c.draftConflict.value,
                message: c.message.value,
                windowOpen: c.arrivalWindowActive,
                schoolTime: teacher.schoolTime,
                onFinish: c.finish,
                onBulk: c.markRemainingPresent,
                onSync: c.draftConflict.value || c.rows.value.isEmpty
                    ? c.load
                    : c.syncDraft,
                afterFinish: MobileNote(
                  tone: MobileTone.success,
                  icon: Icons.check_circle_outline,
                  text: words(context, 'Appel terminé.', 'Roll finished.'),
                ),
                onSave: (row, status, comment, reason) => c.setStatus(
                  row.studentId,
                  status.name,
                  reason: reason,
                  teacherExplanation: comment,
                ),
                onMove: (row, departure) => c.recordArrival(
                  c.rows.value.firstWhere((r) => r['id'] == row.studentId),
                  departure: departure,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static bool _before(DateTime a, DateTime b) => DateTime(
    a.year,
    a.month,
    a.day,
  ).isBefore(DateTime(b.year, b.month, b.day));
}

LiveSessionStudent _dailyPupil(Map<String, dynamic> row) {
  final name = "${row['firstName']} ${row['lastName']}".trim();
  final record = row['record'] as Map?;
  return LiveSessionStudent(
    studentId: row['id'] as String,
    fullName: name,
    initials: personInitials(name),
    status: AttendanceStatus.values
        .where((s) => s.name == row['status'])
        .firstOrNull,
    photoUrl: row['photoUrl'] as String?,
    reason: row['teacherExplanation'] as String?,
    notes: row['notes'] as String?,
    pendingCorrection: (record?['pendingCorrection'] as Map?)
        ?.cast<String, dynamic>(),
    justification: record?['justificationStatus'] as String?,
    departedAt: DateTime.tryParse(record?['departedAt']?.toString() ?? ''),
  );
}

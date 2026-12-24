import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/models/school_today.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'attendance_writer.dart';

class RegisterController extends ReadController<AttendanceCall> {
  RegisterController(
    this.shell,
    this.initial, {
    required this.creating,
    required this.writable,
    required this.onSaved,
    required this.writer,
  }) : super(shell.session, shell.work);
  final AppShellController shell;
  final Occurrence initial;
  final bool creating, writable;
  final void Function(Occurrence)? onSaved;
  final AttendanceWriter writer;
  late final date = own(
    TextEditingController(text: initial.date ?? schoolToday(work)),
  );
  final _changes = LxMap<String, String>(isSensitive: true);
  final _busy = LxVar(false), _error = LxVar<String?>(null);
  String? get error => _error.value;
  bool get busy => _busy.value;
  bool get active =>
      current &&
      shell.route.classId == initial.group &&
      !shell.route.denied &&
      writer.readable(initial.group) &&
      (initial.lesson == null
          ? shell.router.address.pathSegments.elementAtOrNull(2) ==
                    'attendance' &&
                (creating
                    ? shell.route.id == null
                    : shell.route.id == initial.key)
          : shell.route.id == initial.lesson &&
                shell.router.address.path.endsWith('/attendance'));
  bool get canValidate =>
      active && writer.allowed('ATTENDANCE_VALIDATE', initial.group);
  bool get canRecord =>
      active &&
      writable &&
      writer.allowed('ATTENDANCE_RECORD', initial.group) &&
      (!submitted || !creating && canValidate);
  bool get submitted => data?.submitted == true;
  late Occurrence occurrence = initial;
  Map<String, String> get draft => {...?data?.statuses, ..._changes.value};
  String? statusFor(String id) => _changes[id] ?? data?.statuses[id];
  bool get complete =>
      data != null &&
      data!.students.isNotEmpty &&
      draft.length == data!.students.length;
  bool get perLesson => initial.lesson != null;
  bool get bulk =>
      perLesson &&
      target == initial.lesson &&
      const {'attendance-roll-call', 'attendance'}.contains(mode);
  bool get single =>
      !creating &&
      target != null &&
      editing(target!) &&
      data?.ids.contains(target) == true;
  bool get canSave =>
      canRecord &&
      !busy &&
      (creating ? complete : _changes.value.isNotEmpty && (!bulk || complete));
  @override
  Future<AttendanceCall> read(LevitTaskContext task) async {
    if (!active) {
      throw ApiError(403, null);
    }
    return writer.read(occurrence);
  }

  String? get mode => shell.router.address.queryParameters['modal'];
  String? get target => shell.router.address.queryParameters['modalTarget'];
  @override
  void onInit() {
    super.onInit();
    LxWorker.onChangeDistinct(
      lxComputed(() => (mode, target), isSensitive: true),
      (_) => _error.value = null,
    );
  }

  bool editing(String id) =>
      !creating &&
      canRecord &&
      target == id &&
      mode == (perLesson ? 'session-attendance' : 'record-attendance');
  void openBulk() {
    if (!canRecord || !perLesson) return;
    action('attendance-roll-call', initial.lesson);
  }

  void edit(String id) {
    if (canRecord && data?.ids.contains(id) == true) {
      action(perLesson ? 'session-attendance' : 'record-attendance', id);
    }
  }

  bool reviewing(String? record) =>
      record != null && record == target && mode == 'attendance-review';
  void action([String? mode, String? id]) {
    if (!active || busy) return;
    if (single || bulk || perLesson) reset();
    final address = shell.router.address;
    final query = {...address.queryParameters}
      ..remove('modal')
      ..remove('modalTarget')
      ..remove('modalTab');
    if (mode != null && id != null) {
      query['modal'] = mode;
      query['modalTarget'] = id;
      if (mode == 'attendance-roll-call') query['modalTab'] = 'session';
    }
    shell.router.replaceQuery(address.replace(queryParameters: query));
  }

  void updateDate(String language) {
    if (busy || !creating || !active) return;
    final raw = SchoolDates.input(date.text, language);
    if (SchoolDates.parse(raw) == null ||
        raw.compareTo(schoolToday(work)) > 0) {
      _error.value = 'date';
      return;
    }
    _error.value = null;
    if (occurrence.date == raw && data != null && !submitted) return;
    occurrence = Occurrence.daily(initial.group, raw);
    _changes.clear();
    refresh();
  }

  void mark(String id, String status) {
    if (busy ||
        !canRecord ||
        !marks.contains(status) ||
        data?.ids.contains(id) != true) {
      return;
    }
    if (status == data!.statuses[id]) {
      _changes.remove(id);
    } else {
      _changes[id] = status;
    }
  }

  void present() {
    if (busy || !canRecord || data == null) return;
    final set = draft;
    _changes.addAll({
      for (final id in data!.ids)
        if (!set.containsKey(id)) id: 'present',
    });
  }

  void reset() {
    if (!busy) _changes.clear();
  }

  Future<void> save(String language) async {
    if (!canSave || data == null) return;
    if (creating && SchoolDates.input(date.text, language) != occurrence.date) {
      updateDate(language);
      return;
    }
    _error.value = null;
    final editor = (mode, target);
    _busy.value = true;
    try {
      await writer.save(
        occurrence,
        creating ? draft : Map.of(_changes.value),
        () => canRecord,
        creating: creating,
        expectedRoster: data!.ids,
      );
      if (!active) return;
      _changes.clear();
      _busy.value = false;
      if (!creating && mode != null) action();
      if (onSaved != null) {
        onSaved!(occurrence);
      } else {
        await refresh();
      }
    } catch (e) {
      if (active && editor == (mode, target)) {
        _error.value = e is ApiError && e.status == 409 ? 'conflict' : 'failed';
      }
    } finally {
      if (current) _busy.value = false;
    }
  }
}

class AttendanceReviewController extends ReadController<Json> {
  AttendanceReviewController(this.owner, this.record, this.student)
    : super(owner.session, owner.work);
  final RegisterController owner;
  final String record, student;
  final _decision = LxVar('excused'),
      _busy = LxVar(false),
      _failed = LxVar(false),
      _empty = LxVar(false);
  late final reason = own(TextEditingController());
  late final notes = own(TextEditingController());
  bool get active => current && owner.active && owner.reviewing(record);
  bool get busy => _busy.value;
  bool get failed => _failed.value;
  bool get empty => _empty.value;
  String get decision => _decision.value;
  bool get canDecide =>
      active &&
      owner.canValidate &&
      data != null &&
      !{'excused', 'rejected'}.contains(data!['justificationStatus']) &&
      data!['status'] != 'present';
  void decide(String value) {
    if (canDecide && !busy && {'excused', 'rejected'}.contains(value)) {
      _decision.value = value;
    }
  }

  @override
  Future<Json> read(LevitTaskContext task) async {
    final row = await work.client.attendance.get(record);
    if (!active ||
        row['schoolId'] != work.schoolId ||
        row['studentId'] != student ||
        row['sheetId'] != owner.occurrence.key ||
        row['id'] != record) {
      throw ApiError(403, null);
    }
    task.throwIfCancelled();
    reason.text = row['reason'] ?? '';
    notes.text = row['notes'] ?? '';
    return row;
  }

  Future<void> save() async {
    if (!canDecide || busy) return;
    _empty.value = reason.text.trim().isEmpty;
    if (empty) return;
    _busy.value = true;
    _failed.value = false;
    try {
      await work.client.reviewAttendanceJustification({
        ...owner.occurrence.anchor,
        'studentId': student,
        'decision': decision,
        'reason': reason.text.trim(),
        'notes': notes.text.trim().isEmpty ? null : notes.text.trim(),
      });
      if (active) {
        owner.action();
        await owner.refresh();
      }
    } catch (_) {
      if (active) _failed.value = true;
    } finally {
      if (current) _busy.value = false;
    }
  }
}

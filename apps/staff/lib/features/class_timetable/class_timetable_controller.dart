import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/models/school_today.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';
import 'timetable.dart';

enum ScheduleNotice { saved, cancelled, requested, empty, failed }

class ClassTimetableController extends ReadController<Timetable>
    with LevitTimeMixin {
  ClassTimetableController(this.shell, this.classId)
    : super(shell.session, shell.work);
  final AppShellController shell;
  final String classId;
  Uri get uri => shell.router.address;
  Map<String, String> get params => uri.queryParameters;
  String? get record => uri.pathSegments.elementAtOrNull(3);
  String? get tab => uri.pathSegments.elementAtOrNull(4);
  String? get modal => params['modal'];
  List<Json> get periods => work.catalog['periods'] == null ? [] : work.periods;
  String? get period =>
      periods.where((p) => p['id'] == params['periodId']).firstOrNull?['id'];
  String get query => params['q'] ?? '';
  late final today = timetableDay(schoolToday(work))!;
  DateTime get anchor {
    final value = timetableDay(params['week']);
    if (value != null) return firstOfWeek(value);
    final start = timetableDay(work.year?['startDate']),
        end = timetableDay(work.year?['endDate']);
    return firstOfWeek(
      start != null && today.isBefore(start)
          ? start
          : end != null && today.isAfter(end)
          ? end
          : today,
    );
  }

  List<DateTime> get days => [
    for (var i = 0; i < 7; i++) anchor.add(Duration(days: i)),
  ];
  final _busy = LxVar(false);
  final _notice = LxVar<ScheduleNotice?>(null);
  bool get busy => _busy.value;
  ScheduleNotice? get notice => _notice.value;
  late final search = own(TextEditingController(text: query));
  late final _term = own(LxVar(query, isSensitive: true));
  final _day = LxVar<DateTime?>(null);
  @override
  bool get canLoad =>
      current &&
      shell.route.classId == classId &&
      uri.pathSegments.elementAtOrNull(2) == 'timetable' &&
      work.yearId != null &&
      work.can('TIMETABLE_READ');
  @override
  Future<Timetable> read(LevitTaskContext task) =>
      Timetable.load(work, classId, period);
  TimetableEvent? get selected => data?.byId(record ?? params['modalTarget']);
  bool get manage =>
      canLoad &&
      data?.group.allows('TIMETABLE_MANAGE', anySubject: true) == true;
  bool canChange(TimetableEvent event) =>
      manage &&
      event.pending &&
      data!.events.contains(event) &&
      data!.allows('TIMETABLE_MANAGE', event.offering);
  bool canAttend(TimetableEvent e) =>
      e.isLesson &&
      !e.cancelled &&
      [
        'ATTENDANCE_READ',
        'ATTENDANCE_RECORD',
      ].any((p) => data!.allows(p, e.offering));
  bool canLog(TimetableEvent e) =>
      e.isLesson &&
      [
        'CLASS_LOGBOOK_READ',
        'CLASS_LOGBOOK_MANAGE',
        'CLASS_LOGBOOK_VALIDATE',
      ].any((p) => data!.allows(p, e.offering));
  bool get editing {
    if (!manage) return false;
    if (const {'new-session', 'create-schedule'}.contains(modal)) {
      return record == null;
    }
    final e = selected;
    if (e == null ||
        !canChange(e) ||
        params['modalTarget'] != null && params['modalTarget'] != e.id) {
      return false;
    }
    return modal == 'reschedule' ||
        record != null && const {'edit-event', 'cancel'}.contains(modal);
  }

  bool get showAttendance =>
      tab == 'attendance' ||
      const {
        'attendance',
        'attendance-review',
        'session-attendance',
      }.contains(modal);
  bool get showLogbook => tab == 'logbook' || modal == 'session-logbook';
  List<TimetableSlice> visibleWeek(String language) =>
      data!.week(anchor, _term.value, language);

  DateTime selectedDay(List<TimetableSlice> entries) {
    final chosen = _day.value;
    if (chosen != null && firstOfWeek(chosen) == anchor) return chosen;
    if (firstOfWeek(today) == anchor) return today;
    return entries.firstOrNull?.day ?? anchor;
  }

  bool canDrop(TimetableEvent event, DateTime day) =>
      canChange(event) &&
      SchoolDates.iso(data!.civil(event.start)) != SchoolDates.iso(day) &&
      !data!.closed(SchoolDates.iso(day));

  void moveTo(TimetableEvent event, DateTime day) {
    if (!canDrop(event, day)) return;
    final start = data!.civil(event.start);
    final delta = DateTime.utc(
      day.year,
      day.month,
      day.day,
    ).difference(DateTime.utc(start.year, start.month, start.day));
    show('reschedule', event: event, day: event.start.add(delta));
  }

  @override
  void onInit() {
    super.onInit();
    LxWorker.onChangeDistinct(
      lxComputed(() => (selected, modal), isSensitive: true),
      (value) {
        final e = value.$1;
        if (e == null || value.$2 == null) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!canLoad || selected != e || modal != value.$2) return;
          if (showAttendance && canAttend(e) && tab != 'attendance') {
            open(e, 'attendance');
          }
          if (showLogbook && canLog(e) && tab != 'logbook') {
            open(e, 'logbook');
          }
        });
      },
    );
    LxWorker.onChangeDistinct(lxComputed(() => period), (value) {
      if (canLoad) unawaited(refresh());
    });
    LxWorker.onChangeDistinct(lxComputed(() => query, isSensitive: true), (
      value,
    ) {
      if (value != search.text.trim()) {
        cancelTimer('search');
        search.text = value;
        _term.value = value;
      }
    });
  }

  void type(String value) {
    _term.value = value;
    debounce('search', const Duration(milliseconds: 250), () => submit(value));
  }

  void submit(String value) {
    if (!canLoad || busy || record != null) return;
    cancelTimer('search');
    _term.value = value;
    if (value.trim() != query) {
      _navigate({
        'q': value.trim().isEmpty ? null : value.trim(),
      }, replace: true);
    }
  }

  void _navigate(
    Map<String, String?> updates, {
    String? path,
    bool replace = false,
  }) {
    if (!canLoad || busy) return;
    final params = Map<String, dynamic>.of(uri.queryParametersAll);
    for (final field in updates.entries) {
      if (field.value == null) {
        params.remove(field.key);
      } else {
        params[field.key] = field.value;
      }
    }
    final next = Uri(
      path: path ?? uri.path,
      queryParameters: params.isEmpty ? null : params,
    );
    if (replace) {
      shell.router.replaceQuery(next);
    } else {
      shell.router.open(next);
    }
  }

  void week(DateTime? value) {
    if (value == null || !canLoad || busy || record != null) return;
    _day.value = DateTime.utc(value.year, value.month, value.day);
    if (firstOfWeek(value) != anchor) {
      _navigate({'week': SchoolDates.iso(firstOfWeek(value))});
    }
  }

  void offset(int weeks) => week(anchor.add(Duration(days: 7 * weeks)));
  void term(String? id) {
    final row = periods.where((p) => p['id'] == id).firstOrNull;
    if (id != null && row == null) return;
    _navigate({
      'periodId': id,
      'week': dateKey(row?['startDate']).isEmpty
          ? null
          : dateKey(row?['startDate']),
    });
  }

  void show(String? action, {TimetableEvent? event, DateTime? day}) {
    if (!canLoad || busy || event != null && !canChange(event)) return;
    _notice.value = null;
    _navigate({
      'modal': action,
      'modalTarget': event?.id,
      'modalStep': null,
      'date': day == null ? null : SchoolDates.iso(day),
    });
  }

  void open(TimetableEvent? event, [String target = 'details']) {
    if (!canLoad ||
        busy ||
        event != null && data?.events.contains(event) != true) {
      return;
    }
    cancelTimer('search');
    final path = Uri(
      pathSegments: [
        '',
        'classes',
        classId,
        'timetable',
        if (event != null) ...[event.id, target],
      ],
    ).path;
    _navigate({
      'modal': null,
      'modalTarget': null,
      'modalStep': null,
      'date': null,
    }, path: path);
  }

  void switchTab(String target) => open(selected, target);
  void saved(DateTime day, bool cancelled) {
    if (!canLoad) return;
    _day.value = DateTime.utc(day.year, day.month, day.day);
    _notice.value = cancelled ? ScheduleNotice.cancelled : ScheduleNotice.saved;
    _navigate({
      'modal': null,
      'modalTarget': null,
      'modalStep': null,
      'date': null,
      'week': SchoolDates.iso(firstOfWeek(day)),
    }, path: Uri(pathSegments: ['', 'classes', classId, 'timetable']).path);
    unawaited(refresh());
  }

  String? _request;
  Future<void> export(String language) async {
    if (!canLoad || busy || data?.allows('TIMETABLE_READ') != true) return;
    _busy.value = true;
    _notice.value = null;
    try {
      await work.client.requestDocumentIssuance({
        'templateKey': 'class-timetable.v1',
        'sourceId': classId,
        'classGroupId': classId,
        'academicYearId': work.yearId,
        'requestId': _request ??= newUuid(),
        'locale': language,
      });
      _request = null;
      if (canLoad) _notice.value = ScheduleNotice.requested;
    } catch (error) {
      if (canLoad) {
        _notice.value = switch (error) {
          ApiError(
            body: {
              'code': 'DOCUMENT_TIMETABLE_EMPTY' || 'DOCUMENT_SOURCE_MISSING',
            },
          ) =>
            ScheduleNotice.empty,
          _ => ScheduleNotice.failed,
        };
      }
    } finally {
      if (current) _busy.value = false;
    }
  }
}

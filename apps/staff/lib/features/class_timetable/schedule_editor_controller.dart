import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'class_timetable_controller.dart';
import 'timetable.dart';

enum ScheduleIssue { conflict, unavailable, denied, history, failed, stale }

class ScheduleEditorController extends LevitController with LevitTasksMixin {
  ScheduleEditorController(this.page)
    : action = page.modal!,
      event = page.selected,
      table = page.data!;
  final ClassTimetableController page;
  final Timetable table;
  final String action;
  final TimetableEvent? event;
  final _busy = LxVar(false), _issue = LxVar<ScheduleIssue?>(null);
  bool get busy => _busy.value;
  ScheduleIssue? get issue => _issue.value;
  bool get active =>
      !isClosed &&
      page.editing &&
      page.modal == action &&
      page.selected == event &&
      page.data == table;
  final _id = newUuid();
  final _values = LxVar(<String, String>{}, isSensitive: true);
  late final Map<String, String> _initial;
  final fields = <String, TextEditingController>{};
  bool _saved = false;
  bool get move => action == 'reschedule';
  bool get cancel => action == 'cancel';
  bool get edit => action == 'edit-event';
  bool get recurring => value('repeat') == 'yes';
  bool get quiz => value('kind') == 'assessment';
  bool get canAssess =>
      table.group.allows('ASSESSMENT_MANAGE', anySubject: true);
  bool get creating => event == null;
  Map<String, String> get subjects => {
    for (final e in table.offerings.entries)
      if (table.allows('TIMETABLE_MANAGE', e.key) &&
          (!quiz || table.allows('ASSESSMENT_MANAGE', e.key)))
        e.key: e.value,
  };
  String value(String key) => _values.value[key]?.trim() ?? '';
  DateTime? get date => timetableDay(value('day'));
  DateTime? _time(String key) {
    final raw = value(key);
    if (date == null || !RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(raw)) {
      return null;
    }
    return DateTime.parse('${value('day')}T$raw:00Z');
  }

  DateTime? get start => _time('start');
  DateTime? get end => _time('end');
  bool get inYear {
    final from = timetableDay(page.work.year?['startDate']),
        until = timetableDay(page.work.year?['endDate']);
    return date != null &&
        (from == null || !date!.isBefore(from)) &&
        (until == null || !date!.isAfter(until));
  }

  bool get blocked =>
      !edit &&
      !cancel &&
      !recurring &&
      date != null &&
      table.closed(value('day'));
  bool _overlaps(bool teacher) {
    if (cancel || start == null || end == null || !inYear) return false;
    final first = timetableDay(page.work.year?['startDate']),
        last = timetableDay(page.work.year?['endDate']);
    final origin = recurring && first != null
        ? first.add(Duration(days: (date!.weekday - first.weekday) % 7))
        : date!;
    for (
      var d = origin;
      !d.isAfter(recurring && last != null ? last : date!);
      d = d.add(const Duration(days: 7))
    ) {
      if (table.closed(SchoolDates.iso(d))) continue;
      final a = d.add(start!.difference(date!)),
          b = d.add(end!.difference(date!));
      if (teacher
          ? table.unavailable(value('subject'), a, b)
          : table.conflict(a, b, event?.id)) {
        return true;
      }
    }
    return false;
  }

  bool get conflict => !edit && _overlaps(false);
  bool get unavailable => _overlaps(true);
  Json? get period => page.periods
      .where(
        (p) =>
            dateKey(p['startDate']).compareTo(value('day')) <= 0 &&
            dateKey(p['endDate']).compareTo(value('day')) >= 0 &&
            (page.period == null || p['id'] == page.period),
      )
      .firstOrNull;
  num? number(String key) => num.tryParse(value(key).replaceAll(',', '.'));
  bool positive(String key) =>
      number(key)?.isFinite == true && number(key)! > 0;
  bool get ready {
    if (!active || busy || issue == ScheduleIssue.stale) return false;
    if (cancel) return true;
    if (!move &&
        (value('title').isEmpty || !subjects.containsKey(value('subject')))) {
      return false;
    }
    if (edit) return dirty;
    if (!inYear ||
        blocked ||
        start == null ||
        end == null ||
        !start!.isBefore(end!)) {
      return false;
    }
    if (move && start == event!.start && end == event!.end) return false;
    return !quiz ||
        canAssess &&
            period != null &&
            positive('max') &&
            positive('coefficient');
  }

  bool get dirty => !mapEquals(_initial, _values.value);
  @override
  void onInit() {
    super.onInit();
    final dates = page.days;
    final defaultDay =
        timetableDay(page.params['date']) ??
        event?.start ??
        (dates.contains(page.today) ? page.today : page.anchor);
    _initial = {
      'day': SchoolDates.iso(defaultDay),
      'kind': 'lesson',
      'repeat': action == 'create-schedule' ? 'yes' : 'no',
      'subject': event?.offering ?? '',
      'title': event?.title ?? '',
      'start': event == null ? '08:00' : clock(event!.start),
      'end': event == null ? '09:00' : clock(event!.end),
      'max': '20',
      'coefficient': '1',
    };
    _values.value = {..._initial};
    for (final key in ['title', 'start', 'end', 'max', 'coefficient']) {
      fields[key] = own(TextEditingController(text: value(key)));
    }
    own(
      page.shell.router.guardExit((next) async {
        if (_saved || !active || next == page.uri) return true;
        if (busy) return false;
        if (!dirty) return true;
        final ctx = page
            .shell
            .router
            .router
            .routerDelegate
            .navigatorKey
            .currentState
            ?.overlay
            ?.context;
        return ctx != null && await confirmDiscard(ctx) && active && !busy;
      }),
    );
  }

  void change(String field, String value) {
    if (!active || busy || !_initial.containsKey(field) || cancel) return;
    if (field == 'kind' && (!canAssess || action != 'new-session')) return;
    _values.value = {..._values.value, field: value};
    if (field == 'kind' && !subjects.containsKey(this.value('subject'))) {
      _values.value = {..._values.value, 'subject': ''};
    }
    if (issue != ScheduleIssue.stale) _issue.value = null;
  }

  void pick(DateTime? day) {
    if (day != null) change('day', SchoolDates.iso(day));
  }

  void dismiss() {
    if (active && !busy) page.show(null);
  }

  Json get payload {
    if (cancel) return {'lessonSessionId': event!.id};
    if (edit) {
      return {
        'lessonSessionId': event!.id,
        'displayLabel': value('title'),
        'classSubjectId': value('subject'),
      };
    }
    final times = {
      'startsAt': start!.toIso8601String(),
      'endsAt': end!.toIso8601String(),
    };
    if (move) return {'lessonSessionId': event!.id, ...times};
    final details = {
      'id': _id,
      'classGroupId': page.classId,
      'classSubjectId': value('subject'),
      'title': value('title'),
      'createdAt': DateTime.now().toUtc().toIso8601String(),
    };
    if (quiz) {
      return {
        ...details,
        ...times,
        'kind': 'quiz',
        'periodId': period!['id'],
        'coefficient': number('coefficient'),
        'maxScore': number('max'),
        'attachments': [],
      };
    }
    return {
      'materialize': true,
      'schedule': {
        ...details,
        'schoolId': page.work.schoolId,
        'scheduleKind': 'lesson',
        'isRecurring': recurring,
        'startTime': value('start'),
        'endTime': value('end'),
        if (recurring)
          'dayOfWeek': weekdayKeys[date!.weekday - 1]
        else
          'specificDate': date!.toIso8601String(),
      },
    };
  }

  Future<void> save() async {
    if (!ready) return;
    _busy.value = true;
    _issue.value = null;
    try {
      final api = page.work.client;
      final body = payload;
      if (cancel) {
        await api.cancelLessonSession(body);
      } else if (edit) {
        await api.updateLessonSession(body);
      } else if (move) {
        await api.rescheduleOccurrence(body);
      } else if (quiz) {
        await api.createAssessment(body);
      } else {
        await api.saveSchedule(body);
      }
      if (!active) return;
      _saved = true;
      page.saved(date!, cancel);
    } catch (error) {
      if (!active) return;
      _issue.value = switch (error) {
        ApiError(status: 401 || 403) => ScheduleIssue.denied,
        ApiError(body: {'code': 'SCHEDULE_CONFLICT'}) => ScheduleIssue.conflict,
        ApiError(body: {'code': 'SUBJECT_ENROLLMENT_HISTORY_CONFLICT'}) =>
          ScheduleIssue.history,
        ApiError(
          body: {
            'code': 'TEACHER_UNAVAILABLE' || 'TEACHER_UNAVAILABILITY_CONFLICT',
          },
        ) =>
          ScheduleIssue.unavailable,
        ApiError(status: 409 || 404) => ScheduleIssue.stale,
        _ => ScheduleIssue.failed,
      };
    } finally {
      if (!isClosed) _busy.value = false;
    }
  }
}

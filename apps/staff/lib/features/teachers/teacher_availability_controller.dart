import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'teacher_profile_controller.dart';
import 'teacher_form.dart';
import 'teacher_fields.dart';

class TeacherAvailabilityController extends ReadController<List<Json>> {
  TeacherAvailabilityController(this.profile)
    : super(profile.session, profile.work);
  final TeacherProfileController profile;
  @override
  bool get canLoad => profile.permitted && profile.tab == 'availability';
  bool get manage => current && canLoad && profile.admin;
  Json? get targeted =>
      data?.where((r) => r['id'] == profile.target).firstOrNull;
  bool get editor =>
      manage &&
      (profile.action == 'add-unavailability' ||
          targeted != null &&
              const {
                'delete-unavailability',
                'edit-unavailability',
              }.contains(profile.action));
  Iterable<Json> rules(String type) =>
      data?.where((r) => r['recurrence'] == type) ?? [];
  final _busy = LxVar(false), _failed = LxVar(false);
  bool get busy => _busy.value;
  bool get failed => _failed.value;
  @override
  Future<List<Json>> read(LevitTaskContext task) async {
    final list = await work.client.teacherUnavailabilities.listAll({
      'teacherId': profile.id,
      'academicYearId': work.yearId,
    });
    final valid = list
        .where(
          (r) =>
              r['teacherId'] == profile.id &&
              r['academicYearId'] == work.yearId,
        )
        .toList();
    valid.sort((a, b) {
      if (a['recurrence'] == 'weekly' && b['recurrence'] == 'weekly') {
        final day =
            weekdays.indexOf(a['dayOfWeek']) - weekdays.indexOf(b['dayOfWeek']);
        if (day != 0) return day;
      }
      return (a['startTime'] ?? a['startsAt']).toString().compareTo(
        (b['startTime'] ?? b['startsAt']).toString(),
      );
    });
    return valid;
  }

  void edit([Json? rule]) {
    if (manage && !busy) {
      profile.openAction(
        rule == null ? 'add-unavailability' : 'edit-unavailability',
        target: rule?['id'],
      );
    }
  }

  void remove(Json rule) {
    if (manage && !busy) {
      profile.openAction('delete-unavailability', target: rule['id']);
    }
  }

  Future<void> toggle(Json rule) async {
    if (!manage || busy || data?.contains(rule) != true) return;
    _busy.value = true;
    _failed.value = false;
    try {
      await work.client.teacherUnavailabilities.save({
        ...rule,
        'isActive': rule['isActive'] == false,
      });
      if (!manage) return;
      unawaited(profile.page.invalidate());
      await refresh();
    } catch (_) {
      if (current) _failed.value = true;
    } finally {
      if (current) _busy.value = false;
    }
  }
}

enum RuleIssue { dates, times, outside }

class RuleEditorController extends LevitController with TeacherForm {
  RuleEditorController(this.list);
  final TeacherAvailabilityController list;
  @override
  TeacherProfileController get profile => list.profile;
  late final Json row = profile.action == 'add-unavailability'
      ? {}
      : list.targeted!;
  late final String id = row['id'] ?? newUuid();
  bool get deleting => profile.action == 'delete-unavailability';
  static String date(Object? v) => v?.toString().split('T').first ?? '';
  static String? clock(Object? v) => v == null
      ? null
      : DateTime.tryParse(
          v.toString(),
        )?.toUtc().toIso8601String().substring(11, 16);
  String get start => date(profile.work.year?['startDate']);
  String get end => date(profile.work.year?['endDate']);
  String get today {
    final day = SchoolDates.iso(DateTime.now().toUtc());
    if (day.compareTo(start) < 0) return start;
    if (end.isNotEmpty && day.compareTo(end) > 0) return end;
    return day;
  }

  late final _weekly = own(LxVar(row['recurrence'] != 'one_off'));
  late final _day = own(LxVar<String>(row['dayOfWeek'] ?? 'monday'));
  final _issue = LxVar<RuleIssue?>(null);
  bool get weekly => _weekly.value;
  String get day => _day.value;
  RuleIssue? get issue => _issue.value;
  late final _initial = <String, String>{
    'from': row['effectiveFrom'] == null ? start : date(row['effectiveFrom']),
    'until': row['effectiveUntil'] == null ? end : date(row['effectiveUntil']),
    'startTime': row['startTime'] ?? '08:00',
    'endTime': row['endTime'] ?? '09:00',
    'firstDate': row['startsAt'] == null ? today : date(row['startsAt']),
    'lastDate': row['endsAt'] == null ? today : date(row['endsAt']),
    'firstTime': clock(row['startsAt']) ?? '08:00',
    'lastTime': clock(row['endsAt']) ?? '09:00',
    'reason': row['reason'] ?? '',
  };
  late final fields = {
    for (final e in _initial.entries)
      e.key: own(TextEditingController(text: e.value)),
  };
  @override
  bool get dirty =>
      !deleting &&
      (weekly != (row['recurrence'] != 'one_off') ||
          day != (row['dayOfWeek'] ?? 'monday') ||
          fields.entries.any((e) => e.value.text != _initial[e.key]));
  void recurrence(bool v) {
    if (!saving) {
      _weekly.value = v;
      _issue.value = null;
    }
  }

  void weekday(String? value) {
    if (value != null && !saving && weekdays.contains(value)) {
      _day.value = value;
    }
  }

  String field(String key) => fields[key]!.text.trim();
  Json? payload(String language) {
    final first = SchoolDates.input(
      field(weekly ? 'from' : 'firstDate'),
      language,
    );
    final last = SchoolDates.input(
      field(weekly ? 'until' : 'lastDate'),
      language,
    );
    final a = field(weekly ? 'startTime' : 'firstTime');
    final b = field(weekly ? 'endTime' : 'lastTime');
    final pattern = RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$');
    _issue.value = !SchoolDates.ordered(first, last)
        ? RuleIssue.dates
        : !pattern.hasMatch(a) ||
              !pattern.hasMatch(b) ||
              (weekly || first == last) && a.compareTo(b) >= 0
        ? RuleIssue.times
        : (end.isNotEmpty && first.compareTo(end) > 0) ||
              (start.isNotEmpty &&
                  (last.compareTo(start) < 0 ||
                      last == start && (weekly || b == '00:00')))
        ? RuleIssue.outside
        : null;
    if (issue != null) return null;
    return {
      'id': id,
      'teacherId': profile.id,
      'academicYearId': profile.work.yearId,
      'recurrence': weekly ? 'weekly' : 'one_off',
      'dayOfWeek': weekly ? day : null,
      'startTime': weekly ? a : null,
      'endTime': weekly ? b : null,
      'effectiveFrom': weekly ? '${first}T00:00:00.000Z' : null,
      'effectiveUntil': weekly ? '${last}T00:00:00.000Z' : null,
      'startsAt': weekly ? null : '${first}T$a:00.000Z',
      'endsAt': weekly ? null : '${last}T$b:00.000Z',
      'reason': field('reason').isEmpty ? null : field('reason'),
      'isActive': row['isActive'] ?? true,
    };
  }

  void submit(String language) {
    if (!active || !list.editor || saving) return;
    final rules = profile.work.client.teacherUnavailabilities;
    if (deleting) {
      unawaited(commit(() => rules.delete(id: id)));
    } else {
      final value = payload(language);
      if (value != null) unawaited(commit(() => rules.save(value)));
    }
  }
}

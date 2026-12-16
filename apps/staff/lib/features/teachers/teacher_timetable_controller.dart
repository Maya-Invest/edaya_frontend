import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/models/school_today.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:timezone/timezone.dart' as tz;
import 'teacher_profile_controller.dart';

typedef YearAgenda = Map<String, List<Json>>;
String _day(DateTime instant) => instant.toIso8601String().substring(0, 10);
({String start, String end}) agendaRange(
  DateTime first,
  DateTime last,
  String? zone,
) {
  final location = schoolLocation(zone);
  final start = tz.TZDateTime(location, first.year, first.month, first.day);
  final end = tz.TZDateTime(
    location,
    last.year,
    last.month,
    last.day + 1,
  ).toUtc().subtract(const Duration(milliseconds: 1));
  return (start: _day(start.toUtc()), end: _day(end));
}

class TeacherTimetableController extends ReadController<YearAgenda> {
  TeacherTimetableController(this.profile)
    : super(profile.session, profile.work);
  final TeacherProfileController profile;
  Uri get uri => profile.formRouter.address;
  String? get zone =>
      work.catalog['school']?['timeZone'] ??
      work.catalog['school']?['timezone'];
  DateTime? get start =>
      SchoolDates.parse((work.year?['startDate'] ?? '').split('T').first);
  DateTime? get end =>
      SchoolDates.parse((work.year?['endDate'] ?? '').split('T').first);
  bool get validYear => start != null && end != null && !start!.isAfter(end!);
  @override
  bool get canLoad =>
      current &&
      profile.permitted &&
      profile.tab == 'timetable' &&
      validYear &&
      work.can('TIMETABLE_READ');
  final _limit = LxVar(30);
  DateTime get today => SchoolDates.parse(schoolToday(work))!;
  bool get inYear => !today.isBefore(start!) && !today.isAfter(end!);
  DateTime get target {
    final value =
        SchoolDates.parse(
          uri.queryParameters['date'] ?? uri.queryParameters['week'] ?? '',
        ) ??
        today;
    return value.isBefore(start!)
        ? start!
        : value.isAfter(end!)
        ? end!
        : value;
  }

  String get date => _day(target);
  String time(String value) {
    final local = tz.TZDateTime.from(
      DateTime.parse(value),
      schoolLocation(zone),
    );
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  @override
  void onInit() {
    super.onInit();
    if (canLoad && uri.queryParameters.containsKey('week')) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (canLoad) go(target);
      });
    }
  }

  @override
  Future<YearAgenda> read(LevitTaskContext task) async {
    final range = agendaRange(start!, end!, zone);
    final result = await work.client.getTeacherTimetable({
      'teacherId': profile.id,
      'startDate': range.start,
      'endDate': range.end,
    }, abortTrigger: task.cancelled);
    if (result['teacherId'] != profile.id) throw ApiError(403, null);
    final byDate = <String, List<Json>>{};
    for (final e in rows(result['events'])) {
      if (e['classGroupId'] == null ||
          !const {'lesson', 'assessment'}.contains(e['kind'])) {
        continue;
      }
      final day = schoolDay(zone, at: DateTime.parse(e['startsAt']));
      if (day.compareTo(_day(start!)) < 0 || day.compareTo(_day(end!)) > 0) {
        continue;
      }
      (byDate[day] ??= []).add(e);
    }
    for (final day in byDate.values) {
      day.sort((a, b) {
        final diff = DateTime.parse(
          a['startsAt'],
        ).compareTo(DateTime.parse(b['startsAt']));
        if (diff != 0) return diff;
        return '${a['kind']}-${a['id']}'.compareTo('${b['kind']}-${b['id']}');
      });
    }
    return byDate;
  }

  List<String> get days => ({...data!.keys, date}.toList()..sort())
      .where((d) => d.compareTo(date) >= 0)
      .take(_limit.value)
      .toList();
  bool get more => data!.keys.any((d) => d.compareTo(days.last) > 0);
  String? get earlier =>
      (data!.keys.where((d) => d.compareTo(date) < 0).toList()..sort())
          .lastOrNull;
  void showMore() => _limit.value += 30;
  void go(DateTime? d) {
    if (!canLoad || d == null || d.isBefore(start!) || d.isAfter(end!)) return;
    _limit.value = 30;
    final q = Map<String, dynamic>.of(uri.queryParametersAll)
      ..remove('week')
      ..['date'] = _day(d);
    profile.formRouter.replaceQuery(uri.replace(queryParameters: q));
  }

  String className(Json e) =>
      scope
          ?.findOrNull<ShellDataController>()
          ?.classes
          .where((r) => r['id'] == e['classGroupId'])
          .firstOrNull?['name'] ??
      e['classGroupId'];
  bool canOpen(Json e) =>
      canLoad &&
      (e['kind'] == 'lesson' || WorkspaceLink.evaluations.allows(work.can));
  void open(Json e) {
    if (!canOpen(e) || !data!.values.any((list) => list.contains(e))) return;
    final assessment = e['kind'] == 'assessment';
    final String key = assessment
        ? e['assessmentId'] ?? e['id']
        : e['lessonSessionId'] ?? e['id'];
    profile.formRouter.openRelated(
      Uri(
        pathSegments: [
          '',
          'classes',
          e['classGroupId'],
          assessment ? 'evaluations' : 'timetable',
          key,
          'details',
        ],
        queryParameters: assessment
            ? null
            : {'week': _day(DateTime.parse(e['startsAt']).toUtc())},
      ),
    );
  }
}

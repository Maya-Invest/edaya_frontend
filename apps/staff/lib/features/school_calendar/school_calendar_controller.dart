import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/services/csv.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';

const calendarKinds = {
  'holiday': 'holiday',
  'vacation': 'break',
  'ceremony': 'event',
  'closure': 'other',
};

class SchoolEventGroup {
  SchoolEventGroup(this.records);
  final List<Json> records;
  Json get primary => records.first;
  List<String> get ids => records.map((r) => r['id'] as String).toList();
  String get id => primary['id'];
  String get title => primary['title'];
  String get type =>
      calendarKinds.keys.firstWhere((k) => calendarKinds[k] == primary['kind']);
  String get date => primary['startDate'].split('T').first;
  String get end => primary['endDate'].split('T').first;
  String get month => date.substring(0, 7);
  String get description => primary['description'] ?? '';
  bool get school =>
      primary['scopeKind'] == 'school' || primary['scopeId'] == null;
  bool get grade => primary['scopeKind'] == 'grade_level';
  bool get blocks => primary['isNonSchoolDay'] == true;
  String range(String language) => [
    SchoolDates.displayDate(date, language),
    if (date != end) SchoolDates.displayDate(end, language),
  ].join(' – ');
  String get hours => [
    primary['startTime'],
    primary['endTime'],
  ].whereType<String>().join(' – ');
  String scope(Map<String, String> names, String all) => school
      ? all
      : records.map((r) => names[r['scopeId']] ?? r['scopeId']).join(', ');
}

/// The source groups identical class events. School and grade events are
/// independent records, even when they share a title and dates.
List<SchoolEventGroup> groupCalendarEvents(List<Json> events) {
  final groups = <Object, List<Json>>{};
  for (final r in events) {
    final Object key = r['scopeKind'] == 'class_group' && r['scopeId'] != null
        ? (
            r['title'].trim(),
            r['startDate'],
            r['endDate'],
            r['startTime'],
            r['endTime'],
            r['location'],
            r['kind'],
            r['description'] ?? '',
            r['isNonSchoolDay'],
          )
        : r['id'];
    (groups[key] ??= []).add(r);
  }
  return groups.values.map(SchoolEventGroup.new).toList()
    ..sort((a, b) => a.date.compareTo(b.date));
}

class SchoolCalendarController extends ReadController<List<SchoolEventGroup>>
    with LevitTimeMixin {
  SchoolCalendarController(this.shell) : super(shell.session, shell.work);
  final AppShellController shell;
  Uri get uri => shell.router.address;
  Map<String, String> get params => uri.queryParameters;
  String get term => params['q']?.trim() ?? '';
  String get type =>
      calendarKinds.containsKey(params['type']) ? params['type']! : 'all';
  late final search = own(TextEditingController(text: term));
  final _busy = LxVar(false), _failed = LxVar(false);
  bool get busy => _busy.value;
  bool get failed => _failed.value;
  bool get active =>
      current &&
      uri.path == '/school/calendar' &&
      !shell.route.denied &&
      work.can('TIMETABLE_READ');
  bool get manage =>
      active && work.yearId != null && work.can('SCHOOL_CONFIGURE');
  Map<String, String> get classes =>
      scope?.findOrNull<ShellDataController>()?.classNames ?? {};
  SchoolEventGroup? get target =>
      data?.where((r) => r.ids.contains(params['modalTarget'])).firstOrNull;
  String? get action => manage
      ? switch (params['modal']) {
          'create' => 'create',
          'edit' || 'delete' when target != null => params['modal'],
          _ => null,
        }
      : null;

  @override
  void onInit() {
    super.onInit();
    LxWorker.onChangeDistinct(lxComputed(() => term, isSensitive: true), (
      value,
    ) {
      if (current && search.text.trim() != value) {
        search.value = TextEditingValue(
          text: value,
          selection: TextSelection.collapsed(offset: value.length),
        );
      }
    });
  }

  @override
  Future<List<SchoolEventGroup>> read(LevitTaskContext task) async {
    if (!active) throw ApiError(403, null);
    if (work.yearId == null) return [];
    final events = await work.client.calendarEvents.listAll({
      'schoolId': work.schoolId,
      'academicYearId': work.yearId,
    });
    if (events.any(
      (r) =>
          r['schoolId'] != work.schoolId || r['academicYearId'] != work.yearId,
    )) {
      throw ApiError(403, null);
    }
    return groupCalendarEvents(events);
  }

  List<SchoolEventGroup> get filtered {
    final needle = term.toLowerCase();
    return (data ?? const <SchoolEventGroup>[])
        .where(
          (r) =>
              (type == 'all' || r.type == type) &&
              (needle.isEmpty ||
                  r.title.toLowerCase().contains(needle) ||
                  r.description.toLowerCase().contains(needle)),
        )
        .toList();
  }

  Map<String, List<SchoolEventGroup>> months(String language) {
    final result = <String, List<SchoolEventGroup>>{};
    for (final r in filtered) {
      final key = DateFormat.yMMMM(language).format(SchoolDates.parse(r.date)!);
      (result[key] ??= []).add(r);
    }
    return result;
  }

  void _go({String? filter, String? query, String? modal, String? id}) {
    if (!active || busy) return;
    cancelTimer('search');
    final key = filter ?? type, q = (query ?? term).trim();
    final next = Uri(
      path: uri.path,
      queryParameters: {
        if (q.isNotEmpty) 'q': q,
        if (key != 'all') 'type': key,
        'modal': ?modal,
        'modalTarget': ?id,
      },
    );
    if (modal == null) {
      shell.router.replaceQuery(next);
    } else {
      shell.router.open(next);
    }
  }

  void filter(String value) => _go(filter: value, query: search.text);
  void typeSearch(String value) => debounce(
    'search',
    const Duration(milliseconds: 260),
    () => _go(query: value),
  );
  void searchNow(String value) => _go(query: value);
  void open(String mode, [SchoolEventGroup? row]) {
    if (!manage || mode != 'create' && (row == null || !data!.contains(row))) {
      return;
    }
    _failed.value = false;
    _go(modal: mode, id: row?.id, query: search.text);
  }

  void close() => _go();
  void saved() {
    close();
    unawaited(refresh());
  }

  Future<void> remove() async {
    if (!manage || busy || action != 'delete' || target == null) return;
    _busy.value = true;
    _failed.value = false;
    final ids = target!.ids;
    try {
      if (ids.length == 1) {
        await work.client.calendarEvents.delete(id: ids.first);
      } else {
        await work.client.calendarEvents.batchDelete(ids: ids);
      }
      if (!active) return;
      _busy.value = false;
      saved();
    } catch (_) {
      if (active) _failed.value = true;
    } finally {
      if (current) _busy.value = false;
    }
  }

  void export(String all) {
    if (!active || filtered.isEmpty) return;
    downloadCsv('calendar.csv', [
      [
        'date',
        'endDate',
        'startTime',
        'endTime',
        'location',
        'type',
        'title',
        'scope',
      ],
      for (final e in filtered)
        [
          e.date,
          e.end,
          e.primary['startTime'],
          e.primary['endTime'],
          e.primary['location'],
          e.type,
          e.title,
          e.scope(classes, all),
        ],
    ]);
  }
}

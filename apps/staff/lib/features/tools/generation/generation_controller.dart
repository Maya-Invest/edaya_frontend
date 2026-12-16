import 'dart:async';
import 'dart:convert';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/models/school_today.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_staff/features/school_profile/timetable/school_timetable_controller.dart'
    show ScheduleRule, Span;
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';
import 'generation_service.dart';

const workloadKeys = ['periodsPerWeek', 'minPeriodSpan', 'maxPeriodSpan'];

enum GenerationIssue {
  missing,
  teacher,
  workload,
  unsatisfied,
  range,
  empty,
  conflict,
  denied,
  failed,
}

String _date(Object? s) => (s as String? ?? '').split('T').first;

class GenerationController extends ReadController<PlanningData>
    with LevitTimeMixin {
  GenerationController(this.shell, Workspace work, this.close)
    : super(shell.session, work);
  final AppShellController shell;
  final VoidCallback close;
  late final service = GenerationService(work);
  Uri get uri => shell.router.address;
  bool _here(Uri u) =>
      u.path == '/configuration/tools' &&
      (u.queryParameters['task'] == 'generate-timetable' ||
          u.queryParameters['modal'] == 'generate-timetable');
  @override
  bool get canLoad =>
      current &&
      _here(uri) &&
      work.yearId != null &&
      work.can('TIMETABLE_MANAGE');
  bool get canSaveDefaults =>
      canLoad &&
      work
          .scopes('SCHOOL_LIFECYCLE_MANAGE')
          .whereType<SchoolGrantScope>()
          .isNotEmpty;
  List<Json> get classReports => rows(report?['classGroups'] ?? []);
  List<String> get skipped =>
      List<String>.from(report?['skippedClassGroupIds'] ?? []);
  bool canOpen(String id) => included(id) && work.can('TIMETABLE_READ');
  final _draft = LxVar<Json>({}, isSensitive: true),
      _result = LxVar<Json?>(null, isSensitive: true);
  final _selected = LxVar(<String>{}, isSensitive: true);
  final _preferred = LxVar(<String>{}, isSensitive: true);
  final _active = LxVar('', isSensitive: true),
      _query = LxVar('', isSensitive: true),
      _expanded = LxVar<String?>(null, isSensitive: true);
  final _busy = LxVar(false),
      _review = LxVar(false),
      _defaults = LxVar(false),
      _saved = LxVar(false);
  final _error = LxVar<GenerationIssue?>(null);
  final _fields = <String, TextEditingController>{};
  late ({String run, String defaults}) _baseline;
  Json? _beforeDefaults;
  bool get busy => _busy.value;
  int? weekly(Json s) =>
      number("${s['id']}.periodsPerWeek") ?? s["periodsPerWeek"];
  bool get review => _review.value;
  bool get defaults => _defaults.value;
  bool get saved => _saved.value;
  final searchField = TextEditingController();
  bool get stale =>
      const ['success', 'error'].contains(uri.queryParameters['taskStep']) &&
      setup;
  final _elapsed = LxVar(0);
  int get elapsed => _elapsed.value;
  bool get noTeachers => subjects.every((s) => s['teacher'] == '');
  bool get noLoads => subjects.every((s) => weekly(s) == null);
  int count(String key) =>
      classReports.fold<int>(0, (sum, g) => sum + (g[key] as List).length);
  bool get stalePreferences =>
      (data!.school['timetablePreferredPeriodDefinitionIds'] as List? ?? [])
          .any((id) => !data!.periods.any((p) => p.id == id));
  void presetSlots(bool mornings) {
    if (!mutable) return;
    _preferred.value = {
      if (mornings)
        for (final s in data!.periods)
          if (s.time.start < 720) s.id,
    };
  }

  void resetSubject(String id) {
    if (!mutable) return;
    for (final key in workloadKeys) {
      final name = '$id.$key';
      change(name, '');
      _fields[name]?.clear();
    }
  }

  bool get setup => report == null && issue == null;
  Json? get report => _result.value;
  GenerationIssue? get issue => _error.value;
  bool get mutable =>
      !stale && canLoad && data != null && !busy && setup && !review;
  String get panel => switch (uri.queryParameters['taskPanel']) {
    'advanced' => 'advanced',
    'periods' => 'periods',
    _ => 'subjects',
  };
  String get start => _draft.value['start'];
  String get end => _draft.value['end'];
  String get mode => _draft.value['mode'];
  String get yearStart => _date(work.year?['startDate']);
  String get yearEnd => _date(work.year?['endDate']);
  List<Json> get periods => work.catalog['periods'] == null ? [] : work.periods;
  bool get validRange =>
      SchoolDates.parse(start) != null &&
      SchoolDates.parse(end) != null &&
      start.compareTo(end) <= 0 &&
      start.compareTo(yearStart) >= 0 &&
      end.compareTo(yearEnd) <= 0;
  List<Json> get selected =>
      data!.classes.where((c) => included(c['id'])).toList();
  List<Json> get visible => data!.classes
      .where(
        (c) => [
          c['name'],
          c['grade'],
        ].join(' ').toLowerCase().contains(_query.value),
      )
      .toList();
  String get active => _active.value;
  List<Json> get subjects =>
      data!.subjects.where((s) => s['classGroupId'] == active).toList();
  String? get expanded => _expanded.value;
  String label(String id) =>
      data!.classes.where((c) => c['id'] == id).firstOrNull?['name'] ?? id;
  String subject(String id) =>
      data!.subjects.where((s) => s['id'] == id).firstOrNull?['name'] ?? id;
  bool included(String id) => _selected.value.contains(id);
  bool preferred(String id) => _preferred.value.contains(id);
  bool rule(ScheduleRule key) => _draft.value[key.key] == true;
  String value(String key) => _draft.value[key]?.toString() ?? '';
  ({String run, String defaults}) get _signature => (
    run: jsonEncode([
      {
        for (final e in _draft.value.entries)
          if (!e.key.startsWith('timetable')) e.key: e.value,
      },
      _selected.value.toList()..sort(),
      _preferred.value.toList()..sort(),
    ]),
    defaults: jsonEncode([
      for (final r in ScheduleRule.values) rule(r),
      for (final s in Span.values) value(s.key),
    ]),
  );
  bool get dirty => data != null && _signature != _baseline;
  TextEditingController field(String key) => _fields.putIfAbsent(
    key,
    () => own(TextEditingController(text: value(key))),
  );
  @override
  void onInit() {
    super.onInit();
    own(searchField);
    own(
      shell.router.guardExit((next) async {
        if (!canLoad || _here(next)) return true;
        if (busy) return false;
        if (!dirty) return true;
        final context = shell
            .router
            .router
            .routerDelegate
            .navigatorKey
            .currentState
            ?.overlay
            ?.context;
        return context != null &&
            await confirmDiscard(context) &&
            canLoad &&
            !busy;
      }),
    );
  }

  @override
  Future<PlanningData> read(LevitTaskContext task) async {
    final input = await service.load();
    if (!canLoad) throw ApiError(403, null);
    task.throwIfCancelled();
    final school = input.school;
    if (!SchoolDates.ordered(yearStart, yearEnd)) {
      throw const FormatException('Academic year');
    }
    final today = schoolToday(work);
    final period = periods
        .where(
          (p) =>
              _date(p['startDate']).compareTo(today) <= 0 &&
              _date(p['endDate']).compareTo(today) >= 0,
        )
        .firstOrNull;
    _draft.value = {
      'start': _date(period?['startDate'] ?? yearStart),
      'end': _date(period?['endDate'] ?? yearEnd),
      'mode': school['timetableGenerationMode'] ?? 'weekly',
      for (final r in ScheduleRule.values)
        if (r != ScheduleRule.conflicts) r.key: school[r.key] ?? r.initial,
      for (final s in Span.values)
        s.key: (school[s.key] ?? (s == Span.gap ? 0 : 1)).toString(),
    };
    _selected.value = {for (final c in input.classes) c['id']};
    _active.value = input.classes.firstOrNull?['id'] ?? '';
    _preferred.value = {
      for (final slot in input.periods)
        if ((school['timetablePreferredPeriodDefinitionIds'] ?? []).contains(
          slot.id,
        ))
          slot.id,
    };
    _baseline = _signature;
    return input;
  }

  void _location(String step, String p) {
    if (canLoad) {
      shell.router.replaceQuery(
        uri.replace(
          queryParameters: {
            ...uri.queryParametersAll,
            'task': 'generate-timetable',
            'taskStep': step,
            'taskPanel': p,
          },
        ),
      );
    }
  }

  void selectPanel(String p) {
    if (mutable && !defaults) _location('setup', p);
  }

  void change(String key, Object val) {
    if (!mutable) return;
    _saved.value = false;
    final next = {..._draft.value};
    if (val == '') {
      next.remove(key);
    } else {
      next[key] = val;
    }
    _draft.value = next;
  }

  void range(Json? term) {
    if (!mutable) return;
    change('start', _date(term?['startDate'] ?? yearStart));
    change('end', _date(term?['endDate'] ?? yearEnd));
  }

  void date(String field, DateTime? date) {
    if (date != null) change(field, SchoolDates.iso(date));
  }

  void search(String text) => _query.value = text.trim().toLowerCase();
  void focus(String id) {
    if (mutable && included(id)) {
      _active.value = id;
      _expanded.value = null;
    }
  }

  void include(String? id, bool yes) {
    if (!mutable) return;
    final all = data!.classes.map((c) => c['id'] as String).toList();
    if (id != null && !all.contains(id)) return;
    final ids = {..._selected.value};
    if (yes) {
      ids.addAll(id == null ? all : [id]);
    } else {
      ids.removeAll(id == null ? all : [id]);
    }
    _selected.value = ids;
    if (id != null && yes) {
      focus(id);
    } else if (!ids.contains(active)) {
      final index = all.indexOf(active);
      _active.value =
          [
            ...all.skip(index + 1),
            ...all.take(index + 1),
          ].where(ids.contains).firstOrNull ??
          '';
      _expanded.value = null;
    }
  }

  void expand(String key) {
    if (mutable) _expanded.value = expanded == key ? null : key;
  }

  void prefer(String id) {
    if (!mutable || !data!.periods.any((p) => p.id == id)) return;
    final ids = {..._preferred.value};
    if (!ids.remove(id)) ids.add(id);
    _preferred.value = ids;
  }

  int? number(String key) => int.tryParse(value(key).trim());
  bool valid(String key, int min) {
    final n = number(key);
    return n != null && n >= min && n <= 4294967295;
  }

  bool get rulesValid => value(Span.gap.key).isEmpty || valid(Span.gap.key, 0);
  bool get defaultsValid =>
      rulesValid &&
      valid(Span.gap.key, 0) &&
      valid(Span.minimum.key, 1) &&
      valid(Span.maximum.key, 1) &&
      number(Span.minimum.key)! <= number(Span.maximum.key)!;
  int? inherited(Json row, String key) =>
      row[key] ??
      (key == 'minPeriodSpan'
          ? number(Span.minimum.key)
          : key == 'maxPeriodSpan'
          ? number(Span.maximum.key)
          : null);
  bool validSubject(Json s) {
    int? effective(String name) =>
        number('${s['id']}.$name') ?? inherited(s, name);
    for (final key in workloadKeys) {
      final k = '${s['id']}.$key';
      if (value(k).isNotEmpty && !valid(k, 1)) return false;
    }
    return (effective('minPeriodSpan') ?? 1) <=
        (effective('maxPeriodSpan') ?? 1);
  }

  Json? get invalidSubject => data!.subjects
      .where((s) => included(s['classGroupId']) && !validSubject(s))
      .firstOrNull;
  bool get ready =>
      !stale &&
      canLoad &&
      !busy &&
      data != null &&
      selected.isNotEmpty &&
      rulesValid &&
      validRange &&
      invalidSubject == null &&
      !defaults &&
      setup;
  void preview(bool enabled) {
    if (!busy && (!enabled || ready)) _review.value = enabled;
  }

  Map<String, int> overrides(String key) => {
    for (final s in data!.subjects)
      if (included(s['classGroupId']) && number('${s['id']}.$key') != null)
        s['id']: number('${s['id']}.$key')!,
  };
  Json get command => {
    'academicYearId': work.yearId,
    'startDate': start,
    'endDate': end,
    'classGroupIds': selected.map((c) => c['id']).toList(),
    'options': {
      'generationMode': mode,
      'preferredPeriodDefinitionIds': _preferred.value.toList(),
      if (number(Span.gap.key) != null)
        'minDayGapSameSubject': number(Span.gap.key),
      for (final r in ScheduleRule.values)
        if (r != ScheduleRule.conflicts)
          r.key.substring(9, 10).toLowerCase() + r.key.substring(10): rule(r),
    },
    'placementParameters': {
      for (final key in workloadKeys) '${key}ByClassSubjectId': overrides(key),
    },
  };
  void reset() {
    if (busy) return;
    _error.value = null;
    _result.value = null;
    _review.value = false;
    _location('setup', panel);
  }

  void toggleDefaults(bool value) {
    if (!mutable || !canSaveDefaults || defaults == value) return;
    if (value) {
      _beforeDefaults = _draft.value;
    } else {
      _draft.value = _beforeDefaults!;
      _beforeDefaults = null;
      for (final span in Span.values) {
        _fields[span.key]?.text = this.value(span.key);
      }
    }
    _defaults.value = value;
  }

  Future<void> saveDefaults() async {
    if (!canSaveDefaults || !defaults || !mutable || !defaultsValid) return;
    _busy.value = true;
    try {
      final school = await work.client.updateSchoolConfiguration({
        'schoolId': work.schoolId,
        for (final r in ScheduleRule.values)
          if (r != ScheduleRule.conflicts) r.key: rule(r),
        for (final s in Span.values) s.key: number(s.key),
      });
      if (!canLoad) return;
      if (school['id'] != work.schoolId) throw ApiError(403, null);
      scope?.findOrNull<ShellDataController>()?.updateSchool(school);
      _saved.value = true;
      _beforeDefaults = null;
      _baseline = (run: _baseline.run, defaults: _signature.defaults);
      _defaults.value = false;
    } catch (error) {
      if (canLoad) _error.value = GenerationIssue.failed;
    } finally {
      if (current) _busy.value = false;
    }
  }

  Future<void> generate() async {
    if (!ready || !review || !selected.every(service.scoped)) return;
    _busy.value = true;
    final ids = {..._selected.value};
    _elapsed.value = 0;
    final clock = Stopwatch()..start();
    startInterval('elapsed', const Duration(seconds: 1), (timer) {
      if (!canLoad) {
        timer.cancel();
        return;
      }
      _elapsed.value = clock.elapsed.inSeconds;
    });
    try {
      final response = await work.client.generateSchoolTimetable(command);
      if (!canLoad) return;
      if (response['academicYearId'] != work.yearId ||
          rows(
            response['classGroups'],
          ).any((g) => !ids.contains(g['classGroupId'])) ||
          (response['skippedClassGroupIds'] as List).any(
            (id) => !ids.contains(id),
          )) {
        throw ApiError(409, null);
      }
      _result.value = response;
      _baseline = _signature;
      _location('success', panel);
    } catch (error) {
      if (!canLoad) return;
      _error.value = switch (error) {
        ApiError(status: 401 || 403) => GenerationIssue.denied,
        ApiError(body: {'code': 'TIMETABLE_WORKLOAD_UNSATISFIED'}) =>
          GenerationIssue.unsatisfied,
        ApiError(body: {'code': 'TIMETABLE_NO_TEACHING_SLOTS'}) =>
          GenerationIssue.empty,
        ApiError(body: {'code': 'TIMETABLE_TEACHER_ASSIGNMENT_REQUIRED'}) =>
          GenerationIssue.teacher,
        ApiError(body: {'code': 'TIMETABLE_WORKLOAD_REQUIRED'}) =>
          GenerationIssue.workload,
        ApiError(body: {'code': 'TIMETABLE_SCOPE_NOT_FOUND'}) =>
          GenerationIssue.missing,
        ApiError(body: {'code': 'TIMETABLE_RANGE_OUTSIDE_ACADEMIC_YEAR'}) =>
          GenerationIssue.range,
        ApiError(status: 409) => GenerationIssue.conflict,
        _ => GenerationIssue.failed,
      };
      _location('error', panel);
    } finally {
      cancelTimer('elapsed');
      if (current) {
        _busy.value = false;
        _review.value = false;
      }
    }
  }

  void open(String id) {
    if (!canLoad || busy || !canOpen(id)) return;
    shell.router.openRelated(
      Uri(
        pathSegments: ['', 'classes', id, 'timetable'],
        queryParameters: {'week': start},
      ),
    );
  }
}

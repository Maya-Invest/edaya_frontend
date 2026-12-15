import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';

enum ScheduleRule {
  conflicts('enforceScheduleConflicts'),
  workload('timetableEnforceWorkloadFulfillment', true),
  breaks('timetableExcludeBreakSlots', true),
  unassigned('timetableAllowUnassignedTeacherPlacements'),
  homeroom('timetableUseHomeroomTeacherFallback');

  const ScheduleRule(this.key, [this.initial = false]);
  final String key;
  final bool initial;
}

enum Span {
  gap('timetableMinDayGapSameSubject'),
  minimum('timetableMinPeriodSpan'),
  maximum('timetableMaxPeriodSpan');

  const Span(this.key);
  final String key;
}

typedef Day = ({String year, String weekday});
typedef Period = ({String id, String label});
typedef Choices = Map<Day, List<Period>>;
const _periodIds = 'timetablePreferredPeriodDefinitionIds';
const _modeKey = 'timetableGenerationMode';

class SchoolTimetableController extends LevitController with LevitTasksMixin {
  SchoolTimetableController(
    this.work,
    this.school,
    this.editing,
    this.session,
    this.router,
    this._confirm,
  );
  final Workspace work;
  final Json school;
  final bool editing;
  final StaffSession session;
  final StaffRouter router;
  final Future<bool> Function(BuildContext) _confirm;

  final _changes = LxVar<Json>({}, isSensitive: true);
  final _periods = LxVar<LxStatus<Choices>>(LxWaiting(), isSensitive: true);
  final _expanded = LxVar<Day?>(null, isSensitive: true);
  final _saving = LxVar(false);
  final _failure = LxVar(false);
  Completer<bool>? _pending;
  final inputs = <Span, TextEditingController>{};
  late final List<String> _original = List<String>.from(
    school[_periodIds] ?? const [],
  );
  late final years = <String, String>{
    for (final y in rows(work.catalog['years'] ?? const []))
      if (y['schoolId'] == work.schoolId) y['id']: y['name'],
  };

  bool get current =>
      !isClosed &&
      !isClosing &&
      scope?.isClosing != true &&
      identical(session.work, work) &&
      session.account?.id == work.account.id &&
      school['id'] == work.schoolId;
  bool get editable =>
      editing && current && work.can('SCHOOL_LIFECYCLE_MANAGE');
  bool get dirty => _changes.value.isNotEmpty;
  bool get saving => _saving.value;
  bool get failed => _failure.value;
  bool get canSave =>
      dirty &&
      !saving &&
      editable &&
      !inverted &&
      Span.values.every((s) => number(s) != null);
  bool rule(ScheduleRule field) =>
      _changes.value[field.key] ?? school[field.key] ?? field.initial;
  String get mode => _changes.value[_modeKey] ?? school[_modeKey] ?? 'weekly';
  int? number(Span field) => _changes.value.containsKey(field.key)
      ? _changes.value[field.key]
      : school[field.key] ?? 1;
  bool tooLarge(Span field) =>
      (num.tryParse(inputs[field]!.text) ?? 0) > 0xffffffff;
  bool get inverted =>
      (number(Span.minimum) ?? 0) > (number(Span.maximum) ?? 0) &&
      number(Span.maximum) != null;
  LxStatus<Choices> get periods => _periods.value;
  Day? get expanded => _expanded.value;
  List<String> get selected => _changes.value[_periodIds] ?? _original;
  int count(List<Period> periods) =>
      periods.where((p) => selected.contains(p.id)).length;
  int get unavailable {
    if (periods case LxSuccess<Choices>(:final value)) {
      final ids = value.values.expand((rows) => rows).map((p) => p.id).toSet();
      return selected.where((id) => !ids.contains(id)).length;
    }
    return 0;
  }

  @override
  void onInit() {
    super.onInit();
    if (!editable) return;
    for (final span in Span.values) {
      inputs[span] = own(TextEditingController(text: number(span).toString()));
    }
    own(router.guardExit(_checkExit));
    unawaited(load());
  }

  Future<bool> _checkExit(Uri next) async {
    if (!current || next == router.address) return true;
    final pending = _pending;
    if (pending != null) return pending.future;
    if (!dirty) return true;
    final context = router
        .router
        .routerDelegate
        .navigatorKey
        .currentState
        ?.overlay
        ?.context;
    return context != null && await _confirm(context) && current && !saving;
  }

  Future<void> load() async {
    if (!editable || saving) return;
    _periods.value = LxWaiting();
    await runLatestOrNull<void>('periods', (task) async {
      try {
        // Rust stores preferences school-wide, including other years and breaks.
        final rows = await work.client.periodDefinitions.listAll({
          'schoolId': work.schoolId,
        });
        if (!editable || task.isCancelled) return;
        final groups = <Day, List<Period>>{};
        final ids = <String>{};
        for (final row in rows) {
          final String id = row['id'];
          if (row['schoolId'] != work.schoolId || id.isEmpty || !ids.add(id)) {
            throw const FormatException('Invalid period identity');
          }
          final Day day = (
            year: row['academicYearId'],
            weekday: row['dayOfWeek'],
          );
          (groups[day] ??= []).add((
            id: id,
            label: '${row['name']} · ${row['startTime']}–${row['endTime']}',
          ));
        }
        _periods.value = LxSuccess(groups);
      } catch (error, stack) {
        if (editable && !task.isCancelled) {
          _periods.value = LxError(error, stack);
        }
      }
    }, metadata: privateTask);
  }

  void _change(String key, Object? value, Object original) {
    if (!editable || saving) return;
    final next = {..._changes.value};
    if (value == original) {
      next.remove(key);
    } else {
      next[key] = value;
    }
    _failure.value = false;
    _changes.value = next;
  }

  void setRule(ScheduleRule field, bool checked) =>
      _change(field.key, checked, school[field.key] ?? field.initial);
  void setMode(String mode) {
    if (mode == 'weekly' || mode == 'free') {
      _change(_modeKey, mode, school[_modeKey] ?? 'weekly');
    }
  }

  void setNumber(Span field, String text) {
    final n = int.tryParse(text, radix: 10);
    // These fields are unsigned 32-bit values in the Rust contract.
    final valid =
        n != null && n >= (field == Span.gap ? 0 : 1) && n <= 0xffffffff;
    _change(field.key, valid ? n : null, school[field.key] ?? 1);
  }

  void toggleDay(Day day) => _expanded.value = expanded == day ? null : day;
  void togglePeriod(String id) {
    final next = [...selected];
    if (!next.remove(id)) next.add(id);
    _select(next);
  }

  void clearPeriods() => _select([]);
  void _select(List<String> ids) {
    _change(
      _periodIds,
      listEquals(ids, _original) ? _original : ids,
      _original,
    );
  }

  Future<void> submit(Future<bool> Function(Json) save) async {
    if (!canSave) return;
    await runJoin<void>('timetable-save', (task) async {
      if (!canSave) return;
      final patch = <String, dynamic>{
        for (final field in ScheduleRule.values) field.key: rule(field),
        for (final field in Span.values) field.key: number(field),
        _modeKey: mode,
        _periodIds: [...selected],
      };
      // The parent starts navigation before its save callback completes.
      final pending = _pending = Completer<bool>();
      _saving.value = true;
      _failure.value = false;
      var saved = false;
      try {
        saved = await save(patch) && current && !task.isCancelled;
        if (saved) {
          _changes.value = {};
        }
      } catch (_) {
        if (current) _failure.value = true;
      } finally {
        _pending = null;
        if (current) _saving.value = false;
        pending.complete(saved);
      }
    }, metadata: privateTask);
  }
}

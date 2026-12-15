import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'period_definition.dart';

typedef Definitions = List<PeriodSlot>;

class PeriodGridController extends LevitController with LevitTasksMixin {
  PeriodGridController(this.work, this.session, this.router);
  final Workspace work;
  final StaffSession session;
  final StaffRouter router;
  final _records = LxVar<LxStatus<Definitions>>(LxWaiting(), isSensitive: true);
  final _saving = LxVar(false);
  final _done = LxVar(0);
  final _issue = LxVar<PeriodIssue?>(null);
  final _weekends = LxVar(false);
  final _day = LxVar(Weekday.monday);
  final _conflict = LxVar<String?>(null, isSensitive: true);
  late final addFocus = own(FocusNode());
  late final setupFocus = own(FocusNode());
  late final selectFocus = own(FocusNode());
  late final years = yearsFor(work.catalog, work.member);
  late final _visible = lxComputed(() => slots(yearId), isSensitive: true);
  TimeRange? _seed;
  TimeRange? get defaults => _seed;

  bool get current =>
      !isClosed &&
      !isClosing &&
      scope?.isClosing != true &&
      identical(session.work, work) &&
      session.account?.id == work.account.id &&
      work.grants.actorId == work.member.actor &&
      work.grants.schoolId == work.schoolId &&
      work.can('WORKSPACE_ACCESS') &&
      WorkspaceLink.periodGrid.allows(work.can) &&
      router.address.path == '/configuration/period-grid';
  bool get editable => current && work.can('SCHOOL_CONFIGURE');
  bool get ready => _records.value is LxSuccess<Definitions>;
  bool get failed => _records.value is LxError<Definitions>;
  bool get saving => _saving.value;
  PeriodIssue? get issue => _issue.value;
  int get done => _done.value;
  String? get conflict => _conflict.value;
  Map<String, String> get _query => router.address.queryParameters;
  Json? get year =>
      years.where((y) => y['id'] == _query['year']).firstOrNull ??
      years.where((y) => y['id'] == work.yearId).firstOrNull ??
      years.firstOrNull;
  String? get yearId => year?['id'];
  Definitions get all => switch (_records.value) {
    LxSuccess<Definitions>(:final value) => value,
    _ => const [],
  };
  Definitions slots(String? year) => all.where((s) => s.year == year).toList();
  Definitions get visible => _visible.value;
  PeriodSlot? find(String? id) => all.where((s) => s.id == id).firstOrNull;
  bool get weekends => _weekends.value;
  List<Weekday> get days => Weekday.values
      .where(
        (d) => d.index < 5 || weekends || visible.any((s) => s.time.day == d),
      )
      .toList();
  bool get canShowWeekends =>
      Weekday.values.skip(5).any((d) => !visible.any((s) => s.time.day == d));
  Weekday get day => days.contains(_day.value) ? _day.value : Weekday.monday;
  void showWeekends(bool value) => _weekends.value = value;
  void selectDay(Weekday value) => _day.value = value;
  void toggleMenu(MenuController menu) =>
      menu.isOpen ? menu.close() : menu.open();

  GridAction? get _requested =>
      GridAction.values.where((v) => v.key == _query['modal']).firstOrNull;
  GridTarget? get target {
    final action = _requested;
    final key = _query['modalTarget'];
    if (action == null || !editable || key == null || !ready) return null;
    final existing = action == GridAction.wizard ? null : find(key);
    if (action == GridAction.remove && existing == null) return null;
    final year = existing?.year ?? key;
    if (!years.any((y) => y['id'] == year)) return null;
    return (action: action, year: year, slot: existing?.id);
  }

  SetupStep get step =>
      SetupStep.values
          .where((s) => s.name == _query['modalStep'])
          .firstOrNull ??
      SetupStep.preset;

  @override
  void onInit() {
    super.onInit();
    if (!current) return;
    own(router.guardExit((next) async => !current || !saving));
    LxWorker.onChangeDistinct(
      lxComputed(() => router.address, isSensitive: true),
      (_) => _sync(),
    );
    unawaited(load());
  }

  Future<void> load() async {
    if (!current || saving) return;
    _records.value = LxWaiting();
    _issue.value = null;
    _done.value = 0;
    await runLatestOrNull<void>('definitions', (task) async {
      try {
        final rows = await work.client.periodDefinitions.listAll({
          'schoolId': work.schoolId,
        });
        if (!current || task.isCancelled) return;
        final all = rows.map((r) => PeriodSlot.read(r, work.schoolId)).toList();
        if (all.map((s) => s.id).toSet().length != all.length) {
          throw const FormatException('Duplicate period');
        }
        _records.value = LxSuccess(all);
        _sync();
      } catch (e, trace) {
        if (current && !task.isCancelled) _records.value = LxError(e, trace);
      }
    }, metadata: privateTask);
  }

  static const _closed = {
    'modal': null,
    'modalTarget': null,
    'modalStep': null,
  };
  Uri _address(Map<String, String?> changes) {
    final params = {...router.address.queryParametersAll};
    for (final change in changes.entries) {
      if (change.value == null) {
        params.remove(change.key);
      } else {
        params[change.key] = [change.value!];
      }
    }
    return router.address.replace(queryParameters: params);
  }

  GridTarget? _previous;
  void _sync() {
    if (!current || !ready) return;
    final active = target;
    final previous = _previous;
    _previous = active;
    if (active?.action != GridAction.slot) _seed = null;
    if (previous != null && active == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!current || target != null) return;
        final node = previous.action == GridAction.wizard
            ? setupFocus
            : addFocus;
        if (node.context?.mounted == true) node.requestFocus();
      });
    }
    final uri = router.address;
    final update = <String, String?>{
      if (_query['year'] != yearId) 'year': yearId,
      if (_requested != null && active == null) ..._closed,
      if (active?.action == GridAction.wizard &&
          (previous != active || _query['modalStep'] != step.name))
        'modalStep': SetupStep.preset.name,
      if (active != null && active.action != GridAction.wizard)
        'modalStep': null,
    };
    if (update.isNotEmpty && _address(update) != uri) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (current && !saving && router.address == uri) {
          router.replaceQuery(_address(update));
        }
      });
    }
  }

  void selectYear(String id) {
    if (!current || saving || !years.any((y) => y['id'] == id)) return;
    _day.value = Weekday.monday;
    _issue.value = null;
    _done.value = 0;
    router.replaceQuery(_address({'year': id}));
  }

  void open(GridAction action, {String? id, TimeRange? seed}) {
    if (!editable || saving || !ready || yearId == null) return;
    if (id != null && find(id)?.year != yearId) return;
    _seed = seed;
    _issue.value = null;
    _done.value = 0;
    router.open(
      _address({
        'modal': action.key,
        'modalTarget': id ?? yearId,
        'modalStep': action == GridAction.wizard ? 'preset' : null,
      }),
    );
  }

  void replaceStep(SetupStep step) {
    if (editable && !saving && target?.action == GridAction.wizard) {
      router.replaceQuery(_address({'modalStep': step.name}));
    }
  }

  void close({String? year}) {
    if (!current || saving) return;
    router.replaceQuery(_address({..._closed, 'year': ?year}));
  }

  void warn(PeriodIssue issue, [String? name]) {
    _done.value = 0;
    _conflict.value = name;
    _issue.value = issue;
  }

  PeriodSlot? collision(String? year, TimeRange range, [String? except]) =>
      slots(
        year,
      ).where((s) => s.id != except && overlaps(s.time, range)).firstOrNull;
  void draw(TimeRange range) {
    if (!validRange(range)) {
      warn(PeriodIssue.time);
      return;
    }
    final other = collision(yearId, range);
    if (other != null) {
      warn(PeriodIssue.overlap, other.label);
      return;
    }
    open(GridAction.slot, seed: range);
  }

  Future<void> move(PeriodSlot slot, TimeRange range) async {
    if (!editable ||
        saving ||
        slot.year != yearId ||
        target != null ||
        slot.time == range) {
      return;
    }
    if (!identical(find(slot.id), slot)) {
      warn(PeriodIssue.stale);
      return;
    }
    if (!validRange(range)) {
      warn(PeriodIssue.time);
      return;
    }
    final other = collision(yearId, range, slot.id);
    if (other != null) {
      warn(PeriodIssue.overlap, other.label);
      return;
    }
    await save([slot.at(range)]);
  }

  Future<void> save(
    Definitions items, {
    String? delete,
    VoidCallback? saved,
  }) async {
    if (!editable || saving || !ready || items.isEmpty && delete == null) {
      return;
    }
    final request = target;
    final expected = request?.year ?? yearId;
    if (delete != null &&
        (request?.action != GridAction.remove || request?.slot != delete)) {
      return;
    }
    for (final item in items) {
      if (item.year != expected ||
          item.id.isNotEmpty && find(item.id)?.year != expected) {
        warn(PeriodIssue.stale);
        return;
      }
      if (item.issue != null) {
        warn(item.issue!);
        return;
      }
    }
    await runJoin<void>('period-write', (task) async {
      if (!editable || saving || request != target) return;
      bool valid() => editable && !task.isCancelled;
      _saving.value = true;
      _issue.value = null;
      _done.value = 0;
      try {
        if (delete != null) {
          await work.client.periodDefinitions.delete(id: delete);
          if (!valid()) return;
          _records.value = LxSuccess(all.where((s) => s.id != delete).toList());
          _done.value = 1;
        }
        for (final item in items) {
          if (!valid()) return;
          final id = item.id.isEmpty ? newUuid() : item.id;
          final data = await work.client.configurePeriodDefinition({
            ...item.payload,
            'id': id,
          });
          if (!valid()) return;
          final value = PeriodSlot.read(data, work.schoolId);
          if (value.id != id || value.year != expected) {
            throw const FormatException('Period mismatch');
          }
          _records.value = LxSuccess([...all.where((s) => s.id != id), value]);
          _done.value++;
        }
      } catch (e) {
        if (!valid()) return;
        _issue.value = done > 0
            ? PeriodIssue.partial
            : e is ApiError && e.status == 403
            ? PeriodIssue.forbidden
            : PeriodIssue.failed;
      } finally {
        if (current) _saving.value = false;
      }
      if (!valid() || done == 0) return;
      if (items.length == 1) _day.value = items.first.time.day;
      if (request != null) {
        saved?.call();
        close(year: expected);
      }
    }, metadata: privateTask);
  }
}

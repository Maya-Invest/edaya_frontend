import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:edaya_staff/services/csv.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';

import 'academic_calendar_service.dart';
import 'academic_catalog.dart';

enum CalendarNotice { saved, incomplete, exportFailed }

class AcademicCalendarController extends LevitController
    with LevitTasksMixin, LevitTimeMixin {
  AcademicCalendarController(this.work, this.shell, this.router);
  final Workspace work;
  final ShellDataController shell;
  final StaffRouter router;
  late final searchField = own(TextEditingController());
  late final createFocus = own(FocusNode());
  late final filterFocus = own(FocusNode());
  void toggleMenu(MenuController controller) =>
      controller.isOpen ? controller.close() : controller.open();
  final _buttons = <String, FocusNode>{};
  FocusNode anchor(String? id) => _buttons[id] ?? createFocus;
  final _catalog = LxVar<AcademicCatalog?>(null, isSensitive: true);
  final _busy = LxVar(false);
  final _notice = LxVar<CalendarNotice?>(null);
  final _refreshFailed = LxVar(false);
  final _error = LxVar<CalendarIssue?>(null);

  bool get current =>
      !isClosing &&
      !isClosed &&
      scope?.isClosing != true &&
      shell.current &&
      identical(work, shell.work) &&
      shell.session.account?.id == work.account.id &&
      WorkspaceLink.academic.allows(work.can) &&
      router.address.path == '/configuration/academic';
  bool get busy => _busy.value;
  bool get retryNeeded => _refreshFailed.value;
  CalendarIssue? get error => _error.value;
  CalendarNotice? get notice => _notice.value;
  AcademicCatalog? get catalog => _catalog.value;
  Map<String, String> get _query => router.address.queryParameters;
  String get search => _query['q']?.trim() ?? '';
  static const statuses = ['all', 'draft', 'published', 'archived'];
  String get status =>
      statuses.contains(_query['status']) ? _query['status']! : 'all';
  bool get filtered => search.isNotEmpty || status != 'all';
  String? get expanded {
    final year = _query['year'];
    if (year == 'none') return null;
    if (catalog?.years.containsKey(year) == true) return year;
    return catalog?.years.containsKey(work.yearId) == true ? work.yearId : null;
  }

  List<CalendarRecord> get years {
    final needle = search.toLowerCase();
    return catalog?.years.values
            .where(
              (y) =>
                  (status == 'all' || status == y.status) && y.matches(needle),
            )
            .toList() ??
        [];
  }

  bool can(CalendarAction action) => current && work.can(action.permission);
  List<CalendarAction> actions(CalendarRecord row) => CalendarAction.values
      .where(
        (a) =>
            a != CalendarAction.create &&
            a.period == (row.yearId != null) &&
            can(a),
      )
      .toList();
  CalendarTarget? get _requested {
    final action = CalendarAction.values
        .where((a) => a.query == _query['modal'])
        .firstOrNull;
    return action == null
        ? null
        : (
            action: action,
            id: action == CalendarAction.create ? null : _query['modalTarget'],
          );
  }

  CalendarTarget? get target {
    final request = _requested;
    if (request == null ||
        !can(request.action) ||
        catalog == null ||
        catalog!.locked(request) != null) {
      return null;
    }
    return request;
  }

  @override
  void onInit() {
    super.onInit();
    if (!current) return;
    own(router.guardExit((_) async => !current || !busy));
    _apply();
    _sync(null);
    LxWorker.onChangeDistinct(
      lxComputed(() => router.address, isSensitive: true),
      (uri) => _sync(uri),
    );
  }

  void _apply() {
    try {
      final next = AcademicCatalog(work);
      for (final id in [...next.years.keys, ...next.periods.keys]) {
        _buttons.putIfAbsent(id, () => own(FocusNode()));
      }
      _catalog.value = next;
    } on Object {
      _refreshFailed.value = true;
    }
  }

  CalendarTarget? _previous;
  void _sync(Uri? _) {
    if (!current) return;
    cancelTimer('search');
    if (searchField.text.trim() != search) searchField.text = search;
    final active = target;
    final previous = _previous;
    _previous = active;
    if (previous != active) {
      _error.value = null;
      if (previous != null && active == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!current || target != null) return;
          // A deleted row's FocusNode still remembers its old context.
          // Return to the containing year or the create action instead.
          for (final node in [
            anchor(previous.id),
            anchor(expanded),
            createFocus,
          ]) {
            final context = node.context;
            if (node.parent == null || context == null || !context.mounted) {
              continue;
            }
            node.requestFocus();
            Scrollable.ensureVisible(context, alignment: .45);
            break;
          }
        });
      }
    }
    final original = router.address;
    final invalid = _requested != null && active == null;
    final year = expanded ?? 'none';
    if (catalog != null &&
        (invalid ||
            _query['year'] != year ||
            (_query['status'] != null && status == 'all'))) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!current || router.address != original || busy) return;
        _replace({
          'year': year,
          if (status == 'all') 'status': null,
          if (invalid) ..._closed,
        });
      });
    }
  }

  static const _closed = {'modal': null, 'modalTarget': null, 'modalTab': null};
  Uri _address(Map<String, String?> updates) {
    final values = {...router.address.queryParametersAll};
    for (final entry in updates.entries) {
      if (entry.value == null || entry.value!.isEmpty) {
        values.remove(entry.key);
      } else {
        values[entry.key] = [entry.value!];
      }
    }
    return router.address.replace(queryParameters: values);
  }

  void _replace(Map<String, String?> updates) {
    if (!current || busy) return;
    final uri = _address(updates);
    if (uri != router.address) router.replaceQuery(uri);
  }

  void searchChanged(String value) {
    if (value.trim().isEmpty) return submitSearch('');
    debounce(
      'search',
      const Duration(milliseconds: 250),
      () => submitSearch(value),
    );
  }

  void submitSearch(String value) {
    cancelTimer('search');
    if (target == null) _replace({'q': value.trim()});
  }

  void filter(String value) => _replace({
    'q': searchField.text.trim(),
    'status': value == 'all' ? null : value,
  });
  void reset() {
    cancelTimer('search');
    searchField.clear();
    _replace({'q': null, 'status': null});
  }

  void toggle(String id) => _replace({
    'year': id == expanded ? 'none' : id,
    'q': searchField.text.trim(),
  });
  void open(CalendarAction action, [String? id]) {
    if (!can(action) ||
        busy ||
        retryNeeded ||
        catalog == null ||
        catalog!.locked((action: action, id: id)) != null) {
      return;
    }
    cancelTimer('search');
    _notice.value = null;
    router.open(
      _address({
        'q': searchField.text.trim(),
        'modal': action.query,
        'modalTarget': id,
      }),
    );
  }

  void close() => _replace(_closed);

  void export() {
    if (!current) return;
    try {
      downloadCsv('academic-years.csv', [
        ['label', 'startDate', 'endDate', 'status'],
        for (final y in years)
          [y.name, y.data['startDate'], y.data['endDate'], y.status],
      ]);
    } catch (_) {
      _notice.value = CalendarNotice.exportFailed;
    }
  }

  Future<void> _refresh() async {
    try {
      await shell.refreshAcademicContext();
      if (!current) return;
      _refreshFailed.value = false;
      _apply();
    } catch (_) {
      if (current) _refreshFailed.value = true;
    }
  }

  Future<void> retry() async {
    if (!current || busy) return;
    await runJoin<void>('calendar-retry', (task) async {
      _busy.value = true;
      try {
        await _refresh();
      } finally {
        if (current && !task.isCancelled) {
          _busy.value = false;
          _sync(null);
        }
      }
    }, metadata: privateTask);
  }

  Future<void> commit(
    CalendarTarget action,
    CalendarFields fields,
    VoidCallback saved,
  ) async {
    if (!current || busy || target != action || retryNeeded) return;
    await runJoin<void>('calendar-write', (task) async {
      if (!current || busy || target != action) return;
      _busy.value = true;
      _error.value = null;
      try {
        final service = AcademicCalendarService(
          work,
          () => current && !task.isCancelled,
          newUuid,
        );
        final result = await service.commit(catalog!, action, fields);
        if (!current || task.isCancelled) return;
        saved();
        await _refresh();
        if (!current || task.isCancelled) return;
        _notice.value = result.incomplete
            ? CalendarNotice.incomplete
            : CalendarNotice.saved;
        _busy.value = false;
        _replace({
          ..._closed,
          'year': result.year ?? 'none',
          if (action.action == CalendarAction.create) ...{
            'q': null,
            'status': null,
          },
        });
      } on CalendarIssue catch (e) {
        if (current) _error.value = e;
      } on ApiError catch (e) {
        if (current) {
          _error.value = switch (e.status) {
            401 || 403 => CalendarIssue.denied,
            404 => CalendarIssue.unavailable,
            409 => CalendarIssue.conflict,
            _ => CalendarIssue.failed,
          };
        }
      } catch (_) {
        if (current) _error.value = CalendarIssue.failed;
      } finally {
        if (current) _busy.value = false;
      }
    }, metadata: privateTask);
  }
}

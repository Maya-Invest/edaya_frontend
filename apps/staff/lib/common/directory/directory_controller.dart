import 'dart:async';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';
import 'package:edaya_staff/common/controllers/paged_records_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/router/destination.dart';
import 'package:edaya_staff/router/directory_query.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/directory/grid_fields.dart';

typedef Batch = ({List<Json> records, int total, int offset});
typedef DirectoryData = ({List<Json> records, int total});

/// A page owns one directory, including its search, cursor and open menus.
/// An inspection changes the foreground record, never the list identity.
abstract class DirectoryController extends PagedReadController<Batch>
    with LevitTimeMixin {
  DirectoryController(this.shell, this.kind) : super(shell.session, shell.work);
  final AppShellController shell;
  final Destination kind;
  late final _query = lxComputed(
    () => DirectoryQuery(kind, shell.route.fields, classId: classId),
    isSensitive: true,
  );
  DirectoryQuery get query => _query.value;
  String? get classId =>
      kind == Destination.students ? shell.route.classId : null;
  String? get selected => shell.route.id;
  Destination get profileKind => shell.route.destination ?? kind;
  Map<String, String> get classes => const {};
  bool get showingList => query.fields['view'] == 'list';
  int get cardColumns => 1;
  List<Field> fields(StaffLabels labels) => fieldsFor(kind, classes, labels);
  Set<String>? get selection => null;
  void toggleRow(Json row) {}
  int get filterCount => const [
    'status',
    'class',
    'photoReview',
  ].where(query.fields.containsKey).length;
  List<String> get statuses => DirectoryQuery.statuses(kind);
  List<String> get sorts => DirectoryQuery.sorts(kind);
  bool get _inDirectory =>
      current && shell.route.allowed && shell.route.collection == kind;

  final menu = MenuController();
  late final searchField = own(TextEditingController(text: _searchText));
  String get _searchText => query.fields['q'] ?? '';
  late final trigger = own(FocusNode(debugLabel: 'Directory filters'));
  late final firstFilter = own(FocusNode(debugLabel: 'First filter'));

  @override
  void onInit() {
    super.onInit();
    // A profile, Back and a related guardian share the same list URI.
    final list = lxComputed(() => query.address(), isSensitive: true);
    LxWorker.onChangeDistinct(list, (_) {
      if (!_inDirectory) return;
      unawaited(refresh());
    });
    LxWorker.onChangeDistinct(
      lxComputed(() => _searchText, isSensitive: true),
      _syncSearch,
    );
    LxWorker.onChangeDistinct(lxComputed(() => selected != null), (inspecting) {
      if (!inspecting) return;
      _syncSearch(_searchText);
      if (menu.isOpen) menu.close();
    });
  }

  void _syncSearch(String text) {
    cancelTimer('search');
    if (isClosed || searchField.text.trim() == text) return;
    searchField.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void focusFilters() {
    Tooltip.dismissAllToolTips();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!isClosed && menu.isOpen) firstFilter.requestFocus();
    });
  }

  void toggleFilters() => menu.isOpen ? menu.close() : menu.open();

  void _change(Map<String, String?> updates) {
    if (!_inDirectory || selected != null) return;
    shell.router.replaceQuery(query.address(changes: updates));
  }

  void submit(String value) {
    cancelTimer('search');
    final text = value.trim();
    if (text != _searchText) _change({'q': text});
  }

  void search(String value) {
    if (value.trim().isEmpty) return submit('');
    debounce('search', const Duration(milliseconds: 250), () => submit(value));
  }

  void reset() {
    _syncSearch('');
    _change({for (final key in query.fields.keys) key: null});
  }

  void resetFilters() =>
      _change({'status': null, 'class': null, 'photoReview': null});
  void toggle(String key, String value) =>
      _change({key: query.fields[key] == value ? null : value});
  void chooseOption(String key) {
    if (key == 'view') return toggle('view', 'list');
    sort(key, clearDescending: false);
  }

  void sort(String key, {bool clearDescending = true}) {
    final active = query.fields['sort'] == key;
    final desc = active && query.fields['sortDir'] == 'desc';
    if (desc && clearDescending) {
      return _change({'sort': null, 'sortDir': null});
    }
    _change({'sort': key, 'sortDir': active && !desc ? 'desc' : 'asc'});
  }

  void open(Json row) {
    if (!_inDirectory || selected != null) return;
    cancelTimer('search');
    if (menu.isOpen) menu.close();
    shell.router.open(query.address(id: row['id']));
  }

  void closeProfile() {
    if (_inDirectory) shell.router.open(query.address());
  }

  Future<DirectoryData> fetch(Json input, LevitTaskContext task);
  DirectoryData unpack(Json response, String key) =>
      (records: rows(response[key]), total: response['total'] as int);

  @override
  Future<Batch> fetchPage(int offset, LevitTaskContext task) async {
    final response = await fetch(query.request(offset), task);
    return (
      records: response.records,
      total: response.total,
      offset: offset + response.records.length,
    );
  }

  bool get pending => more == Continuation.loading;
  bool get failed => more == Continuation.failed;

  @override
  bool get canAppend => _inDirectory;

  @override
  int? nextOffset(Batch batch) =>
      batch.offset < batch.total ? batch.offset : null;

  @override
  Batch mergePage(Batch batch, Batch next) {
    final unique = {
      for (final record in [...batch.records, ...next.records])
        record['id'] as String: record,
    };
    if (unique.length == batch.records.length && next.total > batch.offset) {
      throw const FormatException('Non-advancing page');
    }
    return (
      records: unique.values.toList(),
      total: next.total,
      offset: next.offset,
    );
  }

  void onScroll(int depth, ScrollMetrics metrics) {
    final batch = data;
    if (depth != 0 ||
        metrics.axis != Axis.vertical ||
        metrics.extentAfter >= 180 ||
        batch == null ||
        pending ||
        failed ||
        batch.offset >= batch.total) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (current && !failed && identical(data?.records, batch.records)) {
        unawaited(append());
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> append() => loadMore();
}

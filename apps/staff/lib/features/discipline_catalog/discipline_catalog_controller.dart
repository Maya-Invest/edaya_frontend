import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:edaya_staff/services/csv.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';

enum MeasureKind { sanction, reward }

enum DisciplineTask { create, edit, delete }

typedef TaskTarget = ({DisciplineTask task, Json? item});

class DisciplineCatalogController extends ReadController<List<Json>>
    with LevitTimeMixin {
  DisciplineCatalogController(this.shell) : super(shell.session, shell.work);
  final AppShellController shell;
  bool _school(String key) =>
      work.scopes(key).whereType<SchoolGrantScope>().isNotEmpty;
  bool get here => current && shell.route.milestone?.id == 'R045';
  @override
  bool get canLoad =>
      WorkspaceLink.referenceData.allows(work.can) &&
      _school('DISCIPLINE_READ');
  bool get manage => canLoad && _school('DISCIPLINE_VALIDATE');
  Uri get _uri => shell.router.address;
  String get _query => _uri.queryParameters['q'] ?? '';
  MeasureKind? get kind => MeasureKind.values
      .where((k) => k.name == _uri.queryParameters['kind'])
      .firstOrNull;
  late final search = own(TextEditingController(text: _query));
  late final _term = own(LxVar(_query, isSensitive: true));
  final _exported = LxVar<bool?>(null);
  bool? get exported => _exported.value;
  bool get filtered => kind != null || _term.value.trim().isNotEmpty;
  late final _matches = lxComputed(() {
    final needle = _term.value.trim().toLowerCase();
    final category = kind;
    return (data ?? const <Json>[])
        .where(
          (row) =>
              (category == null || row['kind'] == category.name) &&
              (needle.isEmpty ||
                  [row['name'], row['description']].whereType<String>().any(
                    (value) => value.toLowerCase().contains(needle),
                  )),
        )
        .toList();
  }, isSensitive: true);
  List<Json> get matches => _matches.value;

  @override
  Future<List<Json>> read(LevitTaskContext task) async {
    final actions = await work.client.disciplinaryActions.listAll({
      'schoolId': work.schoolId,
    });
    final keys = <String>{};
    for (final row in actions) {
      final id = row['id'];
      if (row['schoolId'] != work.schoolId ||
          id is! String ||
          id.isEmpty ||
          !keys.add(id) ||
          row['name'] is! String ||
          !MeasureKind.values.any((k) => k.name == row['kind'])) {
        throw const FormatException('Invalid action');
      }
    }
    return actions;
  }

  @override
  void onInit() {
    super.onInit();
    LxWorker.onChangeDistinct(lxComputed(() => _query, isSensitive: true), (q) {
      cancelTimer('query');
      _term.value = q;
      if (search.text != q) {
        search.value = TextEditingValue(
          text: q,
          selection: TextSelection.collapsed(offset: q.length),
        );
      }
    });
  }

  Uri _address(MeasureKind? category, {DisciplineTask? task, Json? item}) {
    final query = Map<String, dynamic>.of(_uri.queryParametersAll)
      ..removeWhere(
        (key, _) => const {
          'q',
          'kind',
          'modal',
          'modalTarget',
          'modalTab',
          'modalStep',
        }.contains(key),
      );
    if (_term.value.trim().isNotEmpty) query['q'] = _term.value.trim();
    if (category != null) query['kind'] = category.name;
    if (task != null) query['modal'] = task.name;
    if (item != null) query['modalTarget'] = item['id'];
    return _uri.replace(queryParameters: query);
  }

  void type(String text) {
    _term.value = text;
    _exported.value = null;
    debounce('query', const Duration(milliseconds: 250), () => submit(text));
  }

  void submit(String text) {
    _term.value = text;
    filter(kind);
  }

  void toggleKind(MeasureKind value) => filter(kind == value ? null : value);
  void filter(MeasureKind? category) {
    cancelTimer('query');
    if (!here || _uri.queryParameters.containsKey('modal')) return;
    _exported.value = null;
    shell.router.replaceQuery(_address(category));
  }

  void clear() {
    search.clear();
    _term.value = '';
    filter(null);
  }

  DisciplineTask? get action => DisciplineTask.values
      .where((task) => task.name == _uri.queryParameters['modal'])
      .firstOrNull;
  TaskTarget? get target {
    final task = action;
    if (task == null || !manage || data == null) return null;
    if (task == DisciplineTask.create) return (task: task, item: null);
    final id = _uri.queryParameters['modalTarget'];
    final entry = data!.where((row) => row['id'] == id).firstOrNull;
    return entry == null ? null : (task: task, item: entry);
  }

  FocusNode? _previous;
  void open(DisciplineTask task, [Json? item]) {
    if (!here || !manage || data == null || action != null) return;
    if (task == DisciplineTask.create ? item != null : !data!.contains(item)) {
      return;
    }
    cancelTimer('query');
    _previous = FocusManager.instance.primaryFocus;
    _exported.value = null;
    shell.router.open(_address(kind, task: task, item: item));
  }

  void dismiss() {
    if (here && action != null) shell.router.replaceQuery(_address(kind));
  }

  void restoreFocus() {
    final focus = _previous;
    _previous = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (here && action == null && focus?.context != null) {
        focus?.requestFocus();
      }
    });
  }

  void committed() {
    dismiss();
    unawaited(refresh());
  }

  void export() {
    if (!here || !canLoad || data == null) return;
    try {
      downloadCsv('disciplinary-catalog.csv', [
        ['name', 'kind', 'severity', 'description'],
        for (final row in matches)
          [row['name'], row['kind'], row['severity'], row['description']],
      ]);
      _exported.value = true;
    } catch (_) {
      _exported.value = false;
    }
  }
}

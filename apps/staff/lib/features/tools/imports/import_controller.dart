import 'dart:async';
import 'dart:convert';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../tools_controller.dart';
import 'import_kind.dart';
import 'import_service.dart';
import 'import_file.dart';

enum ImportProblem {
  denied,
  unavailable,
  read,
  invalid,
  conflict,
  upload,
  uncertain,
  refresh,
  transfer,
}

typedef ImportSettings = ({String year, String mode, String date});
typedef ReviewChoices = ({String row, String field, List<Json> options});
typedef FieldChange = ({String field, String? old, String? next});

class ImportController extends LevitController with LevitTasksMixin {
  ImportController(
    this.tools,
    this.batchId,
    this.confirmDiscard, {
    FileTransfer files = const FileTransfer(),
  }) : service = ImportService(tools.work, files);
  final ToolsController tools;
  final String? batchId;
  final Future<bool> Function(BuildContext) confirmDiscard;
  final ImportService service;
  final _detail = LxVar<ImportDetail?>(null, isSensitive: true);
  final _history = LxVar<List<Json>>([], isSensitive: true);
  final _older = LxVar(true);
  final _historyFailed = LxVar(false);
  final _busy = LxVar(false);
  final _error = LxVar<ImportProblem?>(null);
  final _stale = LxVar(false);
  final _filter = LxVar('');
  final _page = LxVar(0);
  final _focus = LxVar<String?>(null, isSensitive: true);
  final _showSource = LxVar(false);
  final _choices = LxVar<ReviewChoices?>(null, isSensitive: true);
  final _selected = LxVar<String?>(null, isSensitive: true);
  final _uploads = LxVar<List<ImportFile>>([], isSensitive: true);
  final _replacement = LxVar<String?>(null, isSensitive: true);
  final _stop = LxVar(false);
  late final _settings = own(LxVar(_baseline, isSensitive: true));
  late final dateInput = own(TextEditingController());
  late final scroll = own(ScrollController());
  Timer? _poll;

  ImportDetail? get data => _detail.value;
  bool get active =>
      !isClosed &&
      !isClosing &&
      tools.active &&
      tools.current?.task == importTask &&
      tools.current?.batch == batchId &&
      tools.imports;
  bool get busy => _busy.value;
  bool get stale => _stale.value;
  bool get confirmStop => _stop.value;
  bool get owner => data != null && service.owns(data!.batch);
  bool get editable => owner && data?.running == false && !stale;
  bool get canValidate => editable && !dirty && data!.files.isNotEmpty;
  bool get canRun =>
      canValidate &&
      data!.approval != null &&
      data!.lines
          .where((r) => r['outcome'] == 'pending')
          .every((r) => ImportKind.parse(r['type'])!.allowed(tools.work));
  bool get canStop => owner && data?.running == true;
  ImportProblem? get problem => _error.value;
  List<Json> get history => _history.value;
  bool get historyFailed => _historyFailed.value;
  bool get older => _older.value;
  ImportKind get kind =>
      ImportKind.parse(tools.current?.panel) ?? ImportKind.students;
  String get step => tools.current?.step ?? 'settings';
  List<ImportFile> get uploads => _uploads.value;
  String? get replacement => _replacement.value;
  Map<String, String> get years => service.years;
  ImportSettings get _baseline => (
    year:
        (data?.batch['academicYearId'] ??
                tools.work.yearId ??
                years.keys.firstOrNull ??
                '')
            as String,
    mode: (data?.batch['defaultOnExisting'] ?? 'M') as String,
    date: (data?.batch['enrollmentEffectiveDate'] ?? '') as String,
  );
  ImportSettings get draft => _settings.value;
  bool get settingsDirty => draft != _baseline;
  bool get dirty => settingsDirty || uploads.isNotEmpty;
  bool get valid =>
      years.containsKey(draft.year) &&
      importModes.contains(draft.mode) &&
      (draft.date.isEmpty || SchoolDates.parse(draft.date) != null);
  bool get settingAllowed => batchId == null || editable;

  void edit({String? year, String? mode, String? date}) {
    if (!active ||
        !settingAllowed ||
        busy ||
        (year != null && batchId != null)) {
      return;
    }
    _settings.value = (
      year: year ?? draft.year,
      mode: mode ?? draft.mode,
      date: date?.trim() ?? draft.date,
    );
  }

  @override
  void onInit() {
    super.onInit();
    own(tools.router.guardExit(_exit));
    if (batchId == null && ['preview', 'execution'].contains(step)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (active) show('settings');
      });
    }
    unawaited(refresh());
  }

  @override
  Future<void> onClose() async {
    _poll?.cancel();
    await super.onClose();
  }

  Future<bool> _exit(Uri next) async {
    if (!active) return true;
    final task = tools.parse(next);
    if (task?.task == importTask && task?.batch == batchId) {
      if (task!.panel == kind.key) return true;
      if (busy) return false;
      if (uploads.isEmpty) {
        _replacement.value = null;
        return true;
      }
      if (await _discard()) {
        discardFiles();
        return true;
      }
      return false;
    }
    if (busy) return false;
    return !dirty || await _discard();
  }

  Future<bool> _discard() async {
    final context = tools
        .router
        .router
        .routerDelegate
        .navigatorKey
        .currentState
        ?.overlay
        ?.context;
    return context != null && await confirmDiscard(context) && active && !busy;
  }

  void show(String next) {
    if (!active || !importSteps.contains(next) || busy) return;
    final effective = batchId == null && ['preview', 'execution'].contains(next)
        ? 'settings'
        : next;
    _stop.value = false;
    tools.openImport(step: effective, batch: batchId);
    if (scroll.hasClients) scroll.jumpTo(0);
    if (next == 'history' && history.isEmpty) unawaited(loadHistory());
  }

  void selectKind(ImportKind selected) {
    if (active && !busy && selected.allowed(tools.work)) {
      tools.openImport(step: step, batch: batchId, kind: selected.key);
    }
  }

  void openBatch(String? id) {
    if (!active || busy) return;
    if (id != null && !history.any((row) => row['id'] == id)) return;
    if (id == batchId) {
      show(id == null ? 'settings' : 'history');
      return;
    }
    tools.openImport(batch: id, step: id == null ? 'settings' : 'history');
  }

  void _apply(ImportDetail next, {bool reset = false}) {
    if (!active || next.id != batchId) return;
    final prior = data;
    final wasDirty = settingsDirty;
    if (prior == null ||
        next.revision != prior.revision ||
        next.state != prior.state) {
      _resetRows();
      _stop.value = false;
    }
    _detail.value = next;
    if (!wasDirty || reset || prior == null) {
      _settings.value = _baseline;
      dateInput.text = draft.date;
    }
    _stale.value = false;
    _history.value = [
      for (final row in history) row['id'] == next.id ? next.batch : row,
    ];
    if (prior != null && prior.running && !next.running) {
      unawaited(scope?.findOrNull<ShellDataController>()?.refreshClasses());
    }
  }

  void _schedule() {
    _poll?.cancel();
    if (active && data?.running == true) {
      _poll = Timer(const Duration(seconds: 3), () {
        if (active) {
          unawaited(refresh(progress: true));
        }
      });
    }
  }

  Future<void> _run(
    String name,
    Future<void> Function() action, {
    bool mutation = false,
    bool download = false,
  }) async {
    if (!active || busy) return;
    _poll?.cancel();
    _busy.value = true;
    _error.value = null;
    try {
      await runJoin<void>(name, (task) async {
        try {
          await action();
        } catch (e) {
          if (!active || task.isCancelled) return;
          final status = e is ApiError ? e.status : null;
          if (status == 401) {
            unawaited(tools.shell.session.restore());
            return;
          }
          if (status == 403 || status == 404) {
            if (!download) {
              _detail.value = null;
              _history.value = [];
              _resetRows();
              _stale.value = true;
            }
            _error.value = status == 403
                ? ImportProblem.denied
                : ImportProblem.unavailable;
          } else if (download) {
            _error.value = ImportProblem.transfer;
          } else if (status == 409) {
            _stale.value = true;
            _error.value = ImportProblem.conflict;
          } else if (status == 400 || status == 422) {
            _error.value = ImportProblem.invalid;
          } else if (mutation) {
            _error.value = ImportProblem.uncertain;
            _stale.value = true;
          } else {
            _error.value = ImportProblem.read;
            _stale.value = true;
          }
        }
      }, metadata: privateTask);
    } finally {
      if (active) {
        _busy.value = false;
        _schedule();
      }
    }
  }

  Future<void> refresh({bool progress = false}) =>
      _run('read-import', () async {
        if (batchId != null) {
          final next = progress && data?.running == true
              ? await service.status(data!)
              : await service.detail(batchId!);
          _apply(next);
        }
        if (active && step == 'history' && !progress) await _historyPage(false);
      });
  Future<void> _historyPage(bool extend) async {
    _historyFailed.value = false;
    try {
      final list = await service.history(
        before: extend ? history.last['id'] : null,
      );
      if (!active) return;
      final values = <String, Json>{
        for (final item in [if (extend) ...history, ...list]) item['id']: item,
      };
      _older.value =
          list.isNotEmpty && (!extend || values.length > history.length);
      _history.value = values.values.toList();
      if (!extend && batchId == null) _stale.value = false;
    } catch (_) {
      if (active) _historyFailed.value = true;
    }
  }

  Future<void> loadHistory({bool extend = false}) => _run('history', () async {
    if (!extend || older && history.isNotEmpty) await _historyPage(extend);
  });

  Future<void> saveSettings() async {
    if (!active ||
        busy ||
        !valid ||
        !settingAllowed ||
        batchId != null && !settingsDirty) {
      return;
    }
    final args = <String, dynamic>{
      'defaultOnExisting': draft.mode,
      'enrollmentEffectiveDate': draft.date.isEmpty ? null : draft.date,
    };
    if (batchId == null) {
      if (stale) return;
      String? id;
      await _run('create-import', () async {
        final row = await service.create({
          ...args,
          'academicYearId': draft.year,
        });
        if (!active) return;
        id = row['id'];
        _settings.value = _baseline;
      }, mutation: true);
      if (active && id != null) tools.openImport(batch: id, step: 'files');
      return;
    }
    await _change('settings', args: args, then: 'files');
  }

  Future<void> validate() =>
      canValidate ? _change('validate', then: 'preview') : Future.value();
  Future<void> execute() =>
      canRun && step == 'execution' ? _change('confirm') : Future.value();
  Future<void> retry() => canValidate && data!.state == 'completed'
      ? _change('retry', then: 'preview')
      : Future.value();
  void askStop(bool value) {
    if (active && canStop && !busy) _stop.value = value;
  }

  Future<void> stop() =>
      canStop && confirmStop ? _change('cancel') : Future.value();

  Future<void> _change(
    String action, {
    Json args = const {},
    String? then,
  }) async {
    if (!active || !owner || busy) return;
    var ok = false;
    await _run(action, () async {
      final next = await service.change(data!, action, args);
      if (!active) return;
      _apply(next, reset: action == 'settings');
      _resetRows();
      ok = true;
      if (['settings', 'cancel', 'confirm'].contains(action)) {
        await _readAfterWrite();
      }
    }, mutation: true);
    if (active && ok && then != null) show(then);
  }

  Future<void> _readAfterWrite() async {
    if (!active || batchId == null) return;
    try {
      _apply(await service.detail(batchId!));
    } catch (e) {
      if (e is ApiError && [401, 403, 404].contains(e.status)) rethrow;
      if (active) {
        _stale.value = true;
        _error.value = ImportProblem.refresh;
      }
    }
  }

  void discardFiles() {
    if (busy) return;
    _uploads.value = [];
    _replacement.value = null;
  }

  void replaceFile(String? id) {
    if (!editable || busy || uploads.isNotEmpty) return;
    if (id != null && data?.files[id]?['type'] != kind.key) return;
    _replacement.value = id;
  }

  Future<void> pick() async {
    if (!active || busy || !editable || uploads.isNotEmpty) return;
    await _run('choose-import', () async {
      try {
        final items = await service.transfer.pick(
          multiple: replacement == null,
        );
        for (final file in items) {
          ImportFile.validate(file.name, file.bytes.length);
        }
        if (active) _uploads.value = items;
      } catch (_) {
        if (active) _error.value = ImportProblem.upload;
      }
    });
  }

  Future<void> upload() async {
    if (!active || busy || !editable || settingsDirty || uploads.isEmpty) {
      return;
    }
    await _run('upload-import', () async {
      for (final file in uploads) {
        await service.upload(data!, kind, file, replacement);
        if (!active) return;
        _uploads.value = uploads.skip(1).toList();
      }
      _replacement.value = null;
      await _readAfterWrite();
    }, mutation: true);
  }

  Future<void> download(String action, String format, {String? file}) async {
    if (!active ||
        busy ||
        action == 'report' &&
            (file == null || data?.files.containsKey(file) != true)) {
      return;
    }
    await _run(
      'download',
      () => service.download(action, format, {
        if (action == 'report') ...{
          'batchId': batchId,
          'fileId': file,
        } else ...{
          'type': kind.key,
          if (action == 'export') 'academicYearId': draft.year,
        },
      }, () => active),
      download: true,
    );
  }

  String get filter => _filter.value;
  String? get focus => _focus.value;
  ReviewChoices? get choices => _choices.value;
  String? get selected => _selected.value;
  List<Json> get lines => data?.lines ?? const [];
  int get warnings => lines.where(_warns).length;
  bool _warns(Json row) =>
      rows(row['issues']).any((i) => i['severity'] == 'warning');
  List<Json> get matched => filter.isEmpty
      ? lines
      : lines
            .where(
              (row) =>
                  filter == 'warnings' ? _warns(row) : row['outcome'] == filter,
            )
            .toList();
  int get page => _page.value.clamp(0, lastPage);
  int get lastPage => matched.isEmpty ? 0 : (matched.length - 1) ~/ 50;
  List<Json> get visible => matched.skip(page * 50).take(50).toList();
  void _resetRows() {
    _filter.value = '';
    _page.value = 0;
    expand(null);
  }

  void changeFilter(String next) {
    _filter.value = next;
    _page.value = 0;
    expand(null);
  }

  void move(int delta) {
    _page.value = (page + delta).clamp(0, lastPage);
    expand(null);
  }

  void expand(String? id) {
    _focus.value = id == focus ? null : id;
    _showSource.value = false;
    _choices.value = null;
    _selected.value = null;
  }

  bool get showSource => _showSource.value;
  void toggleSource() => _showSource.value = !showSource;

  /// A reference key includes a machine-readable scope. Only the submitted
  /// values identify the problem for the user. Preserve the key for resolution.
  String? issueColumn(Json issue) {
    final column = issue['column'];
    if (column is! String || column == 'target' || column.isEmpty) return null;
    if (!column.startsWith('[')) return column;
    try {
      if (jsonDecode(column) case [_, final List fields, ...]) {
        final values = [
          for (final field in fields)
            if (field case {'value': final String value} when value.isNotEmpty)
              value,
        ];
        if (values.isNotEmpty) return values.join(' · ');
      }
    } on FormatException {
      return null;
    }
    return null;
  }

  String? _display(Json? row, String field) {
    if (row == null || !row.containsKey(field)) return null;
    final value = row[field];
    return value == null
        ? ''
        : value is String
        ? value
        : jsonEncode(value);
  }

  List<FieldChange> changes(Json row) {
    final Json? before = row['current'], after = row['proposed'];
    return [
      for (final key in {...?before?.keys, ...?after?.keys})
        (field: key, old: _display(before, key), next: _display(after, key)),
    ];
  }

  Map<String, String> raw(Json row) {
    final Json fields = row['raw'];
    return {for (final key in fields.keys) key: _display(fields, key) ?? ''};
  }

  bool resolvable(Json issue) =>
      editable &&
      data!.validated &&
      issue['column'] != null &&
      const {
        'IMPORT_TARGET_DECISION_REQUIRED',
        'IMPORT_REFERENCE_AMBIGUOUS',
      }.contains(issue['code']);
  bool _candidate(String id, String field) => lines.any(
    (row) =>
        row['id'] == id &&
        rows(row['issues']).any((i) => i['column'] == field && resolvable(i)),
  );
  Future<void> loadChoices(String id, String field) async {
    if (!active || busy || !_candidate(id, field)) return;
    await _run('candidates', () async {
      _selected.value = null;
      _choices.value = null;
      final options = await service.candidates(data!, id, field);
      if (active) _choices.value = (row: id, field: field, options: options);
    });
  }

  void choose(String id) {
    if (choices?.options.any((e) => e['id'] == id) == true) {
      _selected.value = id;
    }
  }

  Future<void> resolve({bool create = false}) async {
    final c = choices;
    if (c == null ||
        !_candidate(c.row, c.field) ||
        dirty ||
        create && c.field != 'target' ||
        !create && selected == null) {
      return;
    }
    await _change(
      'resolve',
      args: {
        'revision': data!.revision,
        'rowId': c.row,
        'field': c.field,
        if (!create) 'targetId': selected,
        if (c.field == 'target') 'decision': create ? 'create' : 'update',
      },
    );
  }
}

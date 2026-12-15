import 'dart:async';

import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/services/table_preferences.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';

import 'reference_catalog_service.dart';

enum CatalogAction { create, edit, delete }

typedef CatalogTarget = ({CatalogAction action, CatalogEntry? entry});

class ReferenceCatalogController extends ReadController<List<CatalogEntry>>
    with LevitTimeMixin {
  ReferenceCatalogController(this.shell, this.kind)
    : super(shell.session, shell.work);
  final AppShellController shell;
  final ReferenceCatalogKind kind;
  late final api = ReferenceCatalogService(work, kind);
  late final _preferences = TablePreferences(work, kind.name, const [
    'shortName',
    'status',
  ]);
  late final _columns = own(LxVar<Set<String>>(_preferences.read()));
  bool get showStatus => !kind.categories && _columns.value.contains('status');
  bool get showShort =>
      !kind.categories && _columns.value.contains('shortName');
  void toggleColumn(String key) {
    if (!current || kind.categories) return;
    final next = {..._columns.value};
    if (key == 'reset') {
      next.addAll(_preferences.optional);
    } else if (_preferences.optional.contains(key) && !next.remove(key)) {
      next.add(key);
    }
    _columns.value = next;
    _preferences.save(next);
  }

  Uri get _uri => shell.router.address;
  String get _query => kind.categories ? _uri.queryParameters['q'] ?? '' : '';
  late final search = own(TextEditingController(text: _query));
  late final _needle = own(LxVar<String>(_query, isSensitive: true));
  bool get filtered => _needle.value.trim().isNotEmpty;
  bool get _here => current && shell.route.milestone?.id == kind.id;
  @override
  bool get canLoad => kind.canRead(work);
  bool get manage => kind.canManage(work);
  @override
  Future<List<CatalogEntry>> read(LevitTaskContext task) => api.load();

  @override
  void onInit() {
    super.onInit();
    if (kind.categories) {
      LxWorker.onChangeDistinct(lxComputed(() => _query, isSensitive: true), (
        value,
      ) {
        cancelTimer('query');
        _needle.value = value;
        if (search.text != value) {
          search.value = TextEditingValue(
            text: value,
            selection: TextSelection.collapsed(offset: value.length),
          );
        }
      });
    }
  }

  List<CatalogEntry> visible(StaffLabels labels) {
    final needle = _needle.value.trim().toLowerCase();
    final rows = data ?? const <CatalogEntry>[];
    if (needle.isEmpty) return rows;
    return rows
        .where(
          (e) =>
              e.name.toLowerCase().contains(needle) ||
              (kind.categories
                      ? e.label(kind, labels)
                      : '${e.shortName} ${e.name}')
                  .toLowerCase()
                  .contains(needle),
        )
        .toList();
  }

  void type(String value) {
    _needle.value = value;
    if (!kind.categories) return;
    if (value.trim().isEmpty) return submit(value);
    debounce('query', const Duration(milliseconds: 250), () => submit(value));
  }

  void clear() {
    search.clear();
    submit('');
  }

  void submit(String value) {
    cancelTimer('query');
    if (!_here || _uri.queryParameters.containsKey('modal')) return;
    _needle.value = value;
    if (kind.categories && value.trim() != _query) {
      shell.router.replaceQuery(_address());
    }
  }

  Uri _address({CatalogAction? action, CatalogEntry? entry}) {
    final query = Map<String, dynamic>.of(_uri.queryParametersAll)
      ..remove('modal')
      ..remove('modalTarget')
      ..remove('modalTab')
      ..remove('modalStep');
    if (kind.categories) {
      final value = _needle.value.trim();
      if (value.isEmpty) {
        query.remove('q');
      } else {
        query['q'] = value;
      }
    }
    if (action != null) query['modal'] = action.name;
    if (entry != null) query['modalTarget'] = entry.id;
    return _uri.replace(queryParameters: query);
  }

  CatalogAction? get _action => CatalogAction.values
      .where((a) => a.name == _uri.queryParameters['modal'])
      .firstOrNull;
  CatalogTarget? get target {
    final action = _action;
    if (!manage || action == null || data == null) return null;
    if (action == CatalogAction.create) return (action: action, entry: null);
    final id = _uri.queryParameters['modalTarget'];
    final entry = data!.where((e) => e.id == id).firstOrNull;
    return entry == null ? null : (action: action, entry: entry);
  }

  bool get invalidTarget => _action != null && data != null && target == null;

  FocusNode? _returnTo;
  void create() => open(CatalogAction.create);
  void open(CatalogAction action, [CatalogEntry? entry]) {
    if (!_here || !manage || data == null || _action != null) return;
    if (action == CatalogAction.create
        ? entry != null
        : !data!.contains(entry)) {
      return;
    }
    cancelTimer('query');
    _returnTo = FocusManager.instance.primaryFocus;
    shell.router.open(_address(action: action, entry: entry));
  }

  void dismiss() {
    if (!_here || _action == null) return;
    shell.router.replaceQuery(_address());
  }

  void focusPrevious() {
    final previous = _returnTo;
    if (previous == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_here && _action == null && previous.context != null) {
        previous.requestFocus();
      }
    });
    _returnTo = null;
  }

  void committed() {
    dismiss();
    unawaited(refresh());
  }
}

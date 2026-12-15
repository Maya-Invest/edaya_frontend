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
import 'announcement_records.dart';

enum AnnouncementAction {
  create('create'),
  edit('edit'),
  target('add-target'),
  remove('remove-target'),
  publish('publish'),
  archive('archive'),
  delete('delete');

  const AnnouncementAction(this.key);
  final String key;
}

typedef ActionRequest = ({AnnouncementAction action, Json? item, Json? target});

class AnnouncementsController extends ReadController<List<Json>>
    with LevitTimeMixin {
  AnnouncementsController(this.shell) : super(shell.session, shell.work);
  final AppShellController shell;
  late final records = AnnouncementRecords(work);
  @override
  bool get canLoad => work.can('WORKSPACE_ACCESS');
  bool get active =>
      current &&
      canLoad &&
      const {'R083', 'R083D'}.contains(shell.route.milestone?.id);
  bool school(String grant) => work
      .scopes('COMMUNICATION_$grant')
      .whereType<SchoolGrantScope>()
      .isNotEmpty;
  bool get manage => school('DRAFT_MANAGE');
  bool get history => school('READ');
  Uri get uri => shell.router.address;
  String? get selected => uri.pathSegments.elementAtOrNull(2);
  Json? get item => data?.where((r) => r['id'] == selected).firstOrNull;
  Uri? get origin {
    final address = Uri.tryParse(shell.router.location.value.origin ?? '');
    return address != null &&
            !address.hasScheme &&
            !address.hasAuthority &&
            WorkspaceNavigation.resolve(address)?.id == 'R001D'
        ? address
        : null;
  }

  String get _q => uri.queryParameters['q'] ?? '';
  String get status =>
      stages.where((v) => v == uri.queryParameters['status']).firstOrNull ??
      'all';
  String get priority =>
      priorities
          .where((v) => v == uri.queryParameters['priority'])
          .firstOrNull ??
      'all';
  late final search = own(TextEditingController(text: _q));
  late final _term = own(LxVar(_q, isSensitive: true));
  late final scroll = own(ScrollController());
  final _limit = LxVar(30);
  final _history = LxVar<String?>(null, isSensitive: true);
  bool get showHistory =>
      history && selected != null && _history.value == selected;
  void toggleHistory() => _history.value = showHistory ? null : selected;
  bool get filtered =>
      status != 'all' || priority != 'all' || _term.value.isNotEmpty;
  List<Json> get matched {
    final needle = _term.value.toLowerCase().trim();
    return (data ?? <Json>[])
        .where(
          (row) =>
              (status == 'all' || status == row['status']) &&
              (priority == 'all' || priority == row['priority']) &&
              ['title', 'content'].any(
                (key) => row[key].toString().toLowerCase().contains(needle),
              ),
        )
        .toList();
  }

  int get limit => _limit.value;
  void more() => _limit.value += 30;
  void export() {
    if (active) {
      downloadCsv('announcements.csv', [
        ['title', 'status', 'date', 'targets'],
        for (final r in matched)
          [r['title'], r['status'], dateOf(r), audience(r).length],
      ]);
    }
  }

  @override
  Future<List<Json>> read(LevitTaskContext task) => records.load();
  @override
  void onInit() {
    super.onInit();
    LxWorker.onChangeDistinct(lxComputed(() => _q, isSensitive: true), (value) {
      cancelTimer('filter');
      _term.value = value;
      if (search.text != value) {
        search.value = TextEditingValue(
          text: value,
          selection: TextSelection.collapsed(offset: value.length),
        );
      }
    });
  }

  void type(String value) {
    _term.value = value;
    _limit.value = 30;
    debounce('filter', const Duration(milliseconds: 250), () => submit(value));
  }

  void submit(String value) {
    _term.value = value;
    filter();
  }

  int get additionalFilterCount =>
      (priority == 'all' ? 0 : 1) + (status == 'all' ? 0 : 1);
  void filter({String? stage, String? level, bool reset = false}) {
    cancelTimer('filter');
    if (!active || selected != null || modal != null) return;
    if (reset) {
      _term.value = '';
      search.clear();
    }
    _limit.value = 30;
    shell.router.replaceQuery(
      _uri(null, stage: reset ? 'all' : stage, level: reset ? 'all' : level),
    );
  }

  Uri _uri(
    String? id, {
    AnnouncementAction? action,
    String? target,
    String? stage,
    String? level,
  }) {
    final params = Map<String, dynamic>.of(uri.queryParametersAll)
      ..removeWhere(
        (k, _) => const {
          'q',
          'priority',
          'status',
          'modal',
          'modalTarget',
        }.contains(k),
      );
    if (_term.value.trim().isNotEmpty) params['q'] = _term.value.trim();
    if ((stage ?? status) != 'all') params['status'] = stage ?? status;
    if ((level ?? priority) != 'all') params['priority'] = level ?? priority;
    if (action != null) params['modal'] = action.key;
    if (target != null) params['modalTarget'] = target;
    return Uri(
      pathSegments: ['', 'school', 'announcements', ?id],
      queryParameters: params.isEmpty ? null : params,
    );
  }

  void view(String id) {
    if (!active) return;
    cancelTimer('filter');
    shell.router.open(_uri(id));
  }

  void back() {
    if (active) shell.router.open(origin ?? _uri(null));
  }

  AnnouncementAction? get modal => AnnouncementAction.values
      .where((a) => a.key == uri.queryParameters['modal'])
      .firstOrNull;
  ActionRequest? get request {
    final action = modal;
    if (!manage || action == null) return null;
    if (action == AnnouncementAction.create) {
      return (action: action, item: null, target: null);
    }
    final row = item;
    if (row == null ||
        row['status'] !=
            (action == AnnouncementAction.archive ? 'published' : 'draft')) {
      return null;
    }
    Json? target;
    if (action == AnnouncementAction.remove) {
      target = audience(
        row,
      ).where((r) => r['id'] == uri.queryParameters['modalTarget']).firstOrNull;
      if (target == null) return null;
    }
    return (action: action, item: row, target: target);
  }

  bool get canPublish {
    final row = item;
    if (!manage ||
        row == null ||
        row['status'] != 'draft' ||
        audience(row).isEmpty) {
      return false;
    }
    // Class and grade membership is rechecked against the live year by Rust.
    return audience(row).every(
      (t) => switch (t['targetKind']) {
        'class_group' || 'grade_level' => work.can('COMMUNICATION_SEND'),
        _ => school('SEND_BROADCAST'),
      },
    );
  }

  void open(AnnouncementAction action, [String? target]) {
    if (!active || !manage) return;
    cancelTimer('filter');
    shell.router.open(
      _uri(selected, action: action, target: target),
      from: origin,
    );
  }

  void closeAction() {
    if (active) shell.router.open(_uri(selected), from: origin);
  }

  void finished(AnnouncementAction action, String id) {
    if (!active) return;
    final destination = action == AnnouncementAction.delete ? null : id;
    shell.router.open(
      _uri(destination),
      from: destination == selected ? origin : null,
    );
    unawaited(refresh());
  }
}

class AudienceNamesController extends ReadController<Map<PersonRef, String>> {
  AudienceNamesController(this.page, this.row) : super(page.session, page.work);
  final AnnouncementsController page;
  final Json row;
  @override
  Future<Map<PersonRef, String>> read(LevitTaskContext task) =>
      page.records.labels(audience(row));
  String? label(Json target) =>
      labelFor(data ?? {}, target['targetKind'], target['targetId']);
}

class DeliveryHistoryController extends ReadController<List<Json>> {
  DeliveryHistoryController(this.page, this.id)
    : super(page.session, page.work);
  final AnnouncementsController page;
  final String id;
  @override
  bool get canLoad => page.active && page.history && page.selected == id;
  @override
  Future<List<Json>> read(LevitTaskContext task) => page.records.deliveries(id);
}

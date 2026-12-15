import 'dart:async';

import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/features/billing/finance_editor.dart';
import 'package:edaya_staff/services/csv.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';
import 'ledger_service.dart';

enum LedgerAction { payment, refund, reverse }

enum LedgerNotice { more, document, requested, export }

class LedgerController extends ReadController<LedgerPageData>
    with LevitTimeMixin {
  LedgerController(this.shell) : super(shell.session, shell.work);
  final AppShellController shell;
  late final service = LedgerService(work);
  Uri get uri => shell.router.address;
  @override
  bool get canLoad => service.readable;
  bool get active => current && canLoad && uri.path == '/finance/payment';
  @override
  Future<LedgerPageData> read(LevitTaskContext task) =>
      service.page(query, abortTrigger: task.cancelled);
  late final search = own(TextEditingController(text: value('q')));
  late final scroll = own(ScrollController());
  final _open = LxVar(<String>{}, isSensitive: true);
  final _notice = LxVar<LedgerNotice?>(null);
  final _busy = LxVar(false);
  final _filters = LxVar(false);
  final _requested = LxVar(<(String, String)>{}, isSensitive: true);
  final _ids = <(String, String), String>{};
  int _version = 0;
  bool get busy => _busy.value;
  LedgerNotice? get notice => _notice.value;
  bool get filters => _filters.value;
  void toggleFilters() => _filters.value = !filters;
  int get count =>
      ['class', 'status'].where((key) => value(key).isNotEmpty).length;
  Set<String> get expanded => Set.unmodifiable(_open.value);
  void toggle(String id) {
    final set = <String>{..._open.value};
    if (!set.remove(id)) set.add(id);
    _open.value = set;
  }

  Map<String, String> get classes {
    final source = scope?.findOrNull<ShellDataController>();
    return source?.work == work && work.can('CLASS_READ')
        ? source!.classNames
        : {};
  }

  String value(String key) {
    final raw = uri.queryParameters[key] ?? '';
    if (raw == 'all' && key != 'q') return '';
    if (key == 'status' && !['recorded', 'reversed'].contains(raw)) return '';
    return raw;
  }

  Json get query => {
    for (final (key, name) in [
      ('q', 'search'),
      ('class', 'classGroupId'),
      ('status', 'status'),
      ('student', 'studentId'),
      ('sort', 'sort'),
      ('direction', 'direction'),
    ])
      if (value(key).isNotEmpty) name: value(key),
  };
  LedgerAction? get action => LedgerAction.values
      .where((mode) => value('modal') == mode.name)
      .firstOrNull;
  String get target => value('modalTarget');
  bool allowed(LedgerAction mode) =>
      active &&
      work.can(
        mode == LedgerAction.payment ? 'PAYMENT_RECORD' : 'PAYMENT_REVERSE',
      );
  bool get hasMore => data != null && data!.rows.length < data!.total;
  @override
  void onInit() {
    _filters.value = count > 0;
    super.onInit();
    LxWorker.onChangeDistinct(
      lxComputed(() => query.toString(), isSensitive: true),
      (_) {
        cancelTimer('search');
        if (search.text != value('q')) search.text = value('q');
        unawaited(refresh());
      },
    );
  }

  @override
  Future<void> refresh() {
    _version++;
    _busy.value = false;
    _notice.value = null;
    _open.value = {};
    return super.refresh();
  }

  Uri destination({
    LedgerAction? mode,
    String? id,
    Map<String, String?> updates = const {},
  }) {
    final fields = Map<String, dynamic>.of(uri.queryParametersAll)
      ..remove('modal')
      ..remove('modalTarget');
    if (mode != null) fields['modal'] = mode.name;
    if (id != null) fields['modalTarget'] = id;
    for (final entry in updates.entries) {
      if (entry.value == null || entry.value!.isEmpty) {
        fields.remove(entry.key);
      } else {
        fields[entry.key] = entry.value;
      }
    }
    return Uri(
      path: '/finance/payment',
      queryParameters: fields.isEmpty ? null : fields,
    );
  }

  void type(String text) =>
      debounce('search', const Duration(milliseconds: 300), () => submit(text));
  void submit(String value) => filter({'q': value.trim()});
  void filter(Map<String, String?> updates) {
    cancelTimer('search');
    if (!active || action != null || busy) return;
    shell.router.replaceQuery(
      destination(updates: {'q': search.text.trim(), ...updates}),
    );
  }

  void reset() => filter({'class': null, 'status': null});
  void open(LedgerAction mode, [Json? row]) {
    if (!allowed(mode) ||
        mode == LedgerAction.reverse &&
            (row == null || !service.canReverse(row))) {
      return;
    }
    cancelTimer('search');
    shell.router.open(destination(mode: mode, id: row?['id']));
  }

  void close() {
    if (active) shell.router.replace(destination().toString());
  }

  void saved() {
    if (!active) return;
    close();
    unawaited(refresh());
  }

  Future<void> _run(
    LedgerNotice error,
    Future<void> Function(bool Function()) action,
  ) async {
    if (!active || busy) return;
    final snapshot = _version;
    _busy.value = true;
    _notice.value = null;
    await runJoin<void>('ledger-$snapshot', (task) async {
      bool valid() => active && !task.isCancelled && snapshot == _version;
      try {
        await action(valid);
      } catch (_) {
        if (valid()) _notice.value = error;
      } finally {
        if (valid()) _busy.value = false;
      }
    }, metadata: privateTask);
  }

  Future<void> more() => _run(LedgerNotice.more, (valid) async {
    final previous = data!;
    final next = await service.page(query, offset: previous.rows.length);
    if (!valid()) return;
    final identifiers = previous.rows.map((r) => r['id']).toSet();
    if (next.total != previous.total ||
        next.rows.any((row) => identifiers.contains(row['id']))) {
      await refresh();
      return;
    }
    publish((total: next.total, rows: [...previous.rows, ...next.rows]));
  });
  Future<void> export() => _run(LedgerNotice.export, (valid) async {
    final records = await service.all(query, valid);
    if (!valid()) return;
    downloadCsv('payments.csv', [
      ['date', 'student', 'kind', 'method', 'amount', 'currency', 'status'],
      for (final r in records)
        [
          r['paymentDate'],
          r['studentName'] ?? r['studentId'],
          r['kind'],
          r['method'],
          r['amount'],
          r['currency'],
          r['status'],
        ],
    ]);
  });
  List<String> documents(Json row) => [
    if (row['status'] == 'recorded' &&
        row['kind'] == 'receipt' &&
        service.billing.scoped('PAYMENT_READ', row)) ...[
      'receipt.v1',
      if (row['hasActiveAllocations'] == true) 'settlement-quittance.v1',
    ],
  ];
  bool requested(Json row, String key) =>
      _requested.value.contains((row['id'], key));
  Future<void> issue(Json row, String key, String language) =>
      _run(LedgerNotice.document, (valid) async {
        if (!documents(row).contains(key) ||
            requested(row, key) ||
            data?.rows.contains(row) != true) {
          return;
        }
        final pair = (row['id'] as String, key);
        await service.billing.document(
          row,
          key,
          pair.$1,
          _ids.putIfAbsent(pair, newUuid),
          language,
        );
        if (!valid()) return;
        _requested.value = {..._requested.value, pair};
        _notice.value = LedgerNotice.requested;
      });
}

class PayeeController extends ReadController<List<Json>> {
  PayeeController(this.list, this.mode) : super(list.session, list.work);
  final LedgerController list;
  final LedgerAction mode;
  bool get refund => mode == LedgerAction.refund;
  bool get active => current && list.action == mode && list.allowed(mode);
  @override
  Future<List<Json>> read(LevitTaskContext task) =>
      list.service.students(refund, () {
        task.throwIfCancelled();
        return active;
      }, abortTrigger: task.cancelled);
  final _query = LxVar('', isSensitive: true);
  final _limit = LxVar(15);
  late final search = own(TextEditingController());
  String get id => list.target;
  Json? get selection =>
      data?.where((row) => row['studentId'] == id).firstOrNull;
  bool get visible => active && selection != null;
  int get limit => _limit.value;
  List<Json> get matches {
    final q = _query.value;
    return (data ?? <Json>[])
        .where(
          (row) => [
            row['studentName'],
            row['identifier'],
            list.classes[row['classId']],
          ].whereType<String>().any((v) => v.toLowerCase().contains(q)),
        )
        .toList();
  }

  void type(String text) {
    _query.value = text.trim().toLowerCase();
    _limit.value = 15;
  }

  void more() => _limit.value += 30;
  void choose(Json row) {
    if (active && data?.contains(row) == true) {
      list.shell.router.open(
        list.destination(mode: mode, id: row['studentId']),
      );
    }
  }

  void back() {
    if (active) {
      list.shell.router.replace(list.destination(mode: mode).toString());
    }
  }
}

class ReverseController extends FinanceEditor<ReversalData> {
  ReverseController(
    this.list,
    this.id,
    Future<bool> Function(BuildContext) confirm,
  ) : super(list.shell, confirm, list.close, list.saved);
  final LedgerController list;
  final String id;
  @override
  bool get active =>
      current &&
      list.allowed(LedgerAction.reverse) &&
      list.action == LedgerAction.reverse &&
      list.target == id;
  @override
  Map<String, String> initial() => {'release': 'no'};
  @override
  Future<ReversalData> read(LevitTaskContext task) => list.service.reversal(
    id,
    () => !task.isCancelled && active,
    abortTrigger: task.cancelled,
  );
  bool get mayRelease =>
      data != null &&
      data!.active.isNotEmpty &&
      service.scoped('PAYMENT_ALLOCATE', data!.payment);
  bool get release => mayRelease && value('release') == 'yes';
  int get applied =>
      data!.active.fold<int>(0, (n, row) => n + (row['amount'] as int));
  int get after =>
      data!.available +
      (release ? applied : 0) -
      (data!.payment['amount'] as int);
  @override
  bool get valid =>
      data != null && after >= 0 && list.service.canReverse(data!.payment);
  @override
  Json payload(String request) => {
    'paymentId': id,
    if (release)
      'reverseAllocationIds': [for (final row in data!.active) row['id']],
  };
  @override
  Future<void> send(Json body) => list.service.reverse(data!.payment, body);
}

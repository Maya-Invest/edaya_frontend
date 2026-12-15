import 'dart:async';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/features/fees/fee.dart';
import 'package:edaya_staff/services/csv.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';
import 'billing_service.dart';

typedef BillingData = ({Charges charges, List<Fee> fees});

enum BillingIssue { more, export, reminders, empty }

class BillingController extends ReadController<BillingData>
    with LevitTimeMixin {
  BillingController(this.shell) : super(shell.session, shell.work);
  final AppShellController shell;
  late final service = BillingService(work);
  Uri get uri => shell.router.address;
  String? get id => uri.pathSegments.elementAtOrNull(2);
  bool get active =>
      current &&
      canLoad &&
      const {
        'R074',
        'R075',
        'R076',
        'R077',
      }.contains(shell.route.milestone?.id);
  @override
  bool get canLoad => service.readable;
  bool get assigning => uri.queryParameters['modal'] == 'assign-fee';
  bool get canAssign =>
      work.can('PAYMENT_RECORD') && data?.fees.any((f) => f.active) == true;
  Map<String, String> get classes {
    final source = scope?.findOrNull<ShellDataController>();
    return source?.work == work && work.can('CLASS_READ')
        ? source!.classNames
        : {};
  }

  String value(String key) {
    final raw = uri.queryParameters[key] ?? '';
    if (raw == 'all' && key != 'q') return '';
    return switch (key) {
      'status' when !invoiceStatuses.contains(raw) => '',
      'due' when !dueGroups.contains(raw) => '',
      'sort' when !invoiceSorts.contains(raw) => 'dueDate',
      'direction' when raw != 'asc' => 'desc',
      _ => raw,
    };
  }

  static const filters = [
    'fee',
    'class',
    'status',
    'due',
    'dueFrom',
    'dueTo',
    'student',
  ];
  static const keys = {
    'q': 'search',
    'class': 'classGroupId',
    'fee': 'feeId',
    'student': 'studentId',
  };
  Json get query => {
    for (final k in [...filters, 'q', 'sort', 'direction'])
      if (value(k).isNotEmpty) (keys[k] ?? k): value(k),
  };
  late final search = own(TextEditingController(text: value('q')));
  late final start = own(TextEditingController(text: value('dueFrom')));
  late final end = own(TextEditingController(text: value('dueTo')));
  late final scroll = own(ScrollController());
  final _open = LxVar(false);
  final _invalid = LxVar(false);
  final _busy = LxVar(false);
  final _issue = LxVar<BillingIssue?>(null);
  final _batch = LxVar<List<Json>?>(null, isSensitive: true);
  final _result = LxVar<ReminderResult?>(null, isSensitive: true);
  int _version = 0;
  bool get busy => _busy.value;
  bool get expanded => _open.value;
  int get count => filters.where((k) => value(k).isNotEmpty).length;
  bool get invalid => _invalid.value;
  BillingIssue? get issue => _issue.value;
  ReminderResult? get issued => _result.value;
  int get recipients =>
      _batch.value?.fold<int>(0, (n, row) => n + rows(row['items']).length) ??
      0;
  bool get hasMore =>
      data != null && data!.charges.total > data!.charges.rows.length;
  void toggle() => _open.value = !expanded;
  @override
  Future<BillingData> read(LevitTaskContext task) async {
    final page = await service.page(query, abortTrigger: task.cancelled);
    task.throwIfCancelled();
    final fees = await service.catalog();
    return (charges: page, fees: fees);
  }

  @override
  Future<void> refresh() {
    _version++;
    _issue.value = null;
    _batch.value = null;
    _result.value = null;
    _busy.value = false;
    return super.refresh();
  }

  @override
  void onInit() {
    _open.value = count > 0;
    super.onInit();
    LxWorker.onChangeDistinct(
      lxComputed(() => query.toString(), isSensitive: true),
      (_) {
        cancelTimer('search');
        for (final (key, field) in [
          ('q', search),
          ('dueFrom', start),
          ('dueTo', end),
        ]) {
          if (field.text != value(key)) field.text = value(key);
        }
        _invalid.value = false;
        unawaited(refresh());
      },
    );
  }

  Uri destination({
    String? charge,
    String? tab,
    String? modal,
    String? target,
    Map<String, String?> changes = const {},
  }) {
    final q = Map<String, dynamic>.of(uri.queryParametersAll)
      ..remove('modal')
      ..remove('modalTarget');
    for (final e in changes.entries) {
      if (e.value == null || e.value!.isEmpty) {
        q.remove(e.key);
      } else {
        q[e.key] = e.value;
      }
    }
    if (modal != null) q['modal'] = modal;
    if (target != null) q['modalTarget'] = target;
    return Uri(
      pathSegments: ['', 'finance', 'billing', ?charge, ?tab],
      queryParameters: q.isEmpty ? null : q,
    );
  }

  void filter(Map<String, String?> values) {
    cancelTimer('search');
    if (!active || id != null || assigning || busy) return;
    shell.router.replaceQuery(
      destination(changes: {'q': search.text.trim(), ...values}),
    );
  }

  void type(String value) => debounce(
    'search',
    const Duration(milliseconds: 300),
    () => submit(value),
  );
  void submit(String value) => filter({'q': value.trim()});
  void dates() {
    final a = start.text.trim(), b = end.text.trim();
    _invalid.value =
        a.isNotEmpty && SchoolDates.civil(a) == null ||
        b.isNotEmpty && SchoolDates.civil(b) == null ||
        a.isNotEmpty && b.isNotEmpty && a.compareTo(b) > 0;
    if (!invalid) filter({'dueFrom': a, 'dueTo': b});
  }

  void reset() {
    _invalid.value = false;
    start.clear();
    end.clear();
    filter({for (final key in filters) key: null});
  }

  void sort(String key) => filter({
    'sort': key,
    'direction': value('sort') == key && value('direction') == 'asc'
        ? 'desc'
        : 'asc',
  });
  void view([String? charge, String? tab]) {
    if (!active) return;
    cancelTimer('search');
    shell.router.open(destination(charge: charge, tab: tab));
  }

  void assign() {
    if (active && canAssign) {
      shell.router.open(destination(modal: 'assign-fee'));
    }
  }

  void close() {
    if (active) {
      shell.router.replace(
        destination(
          charge: id,
          tab: uri.pathSegments.elementAtOrNull(3),
        ).toString(),
      );
    }
  }

  void assigned(String? charge, String feeId) {
    if (!active) return;
    shell.router.replace(destination(charge: charge).toString());
    unawaited(refresh());
  }

  Future<void> _run(
    BillingIssue issue,
    Future<void> Function(bool Function()) action,
  ) async {
    if (!active || busy) return;
    final version = _version;
    _issue.value = null;
    _busy.value = true;
    await runJoin<void>('billing-list-$version', (task) async {
      bool valid() => active && !task.isCancelled && _version == version;
      try {
        await action(valid);
      } catch (_) {
        if (valid()) _issue.value = issue;
      } finally {
        if (valid()) _busy.value = false;
      }
    }, metadata: privateTask);
  }

  Future<void> more() => _run(BillingIssue.more, (valid) async {
    final current = data!;
    final list = current.charges.rows;
    final next = await service.page(query, offset: list.length);
    if (!valid()) return;
    final ids = list.map((r) => r['id']).toSet();
    if (next.total != current.charges.total ||
        next.rows.any((r) => ids.contains(r['id']))) {
      await refresh();
      return;
    }
    publish((
      charges: (total: next.total, rows: [...list, ...next.rows]),
      fees: current.fees,
    ));
  });
  Future<void> export() => _run(BillingIssue.export, (valid) async {
    final list = await service.all(query, valid);
    if (!valid()) return;
    downloadCsv('billing.csv', [
      [
        'student',
        'fee',
        'net',
        'applied',
        'remaining',
        'currency',
        'due',
        'status',
      ],
      for (final r in list)
        [
          r['studentName'],
          r['label'],
          r['netAmount'],
          r['allocatedAmount'],
          r['remaining'],
          r['currency'],
          Fee.day(r['dueDate']),
          r['status'],
        ],
    ]);
  });
  Future<void> prepare(String language) =>
      _run(BillingIssue.reminders, (valid) async {
        _result.value = null;
        final records = await service.all({...query, 'due': 'overdue'}, valid);
        if (!valid()) return;
        final batches = service.reminderRequests(records, language);
        if (batches.isEmpty) {
          _issue.value = BillingIssue.empty;
        } else {
          _batch.value = batches;
        }
      });
  void dismiss() {
    if (!busy) {
      _batch.value = null;
      _issue.value = null;
    }
  }

  Future<void> confirm() => _run(BillingIssue.reminders, (valid) async {
    final batches = _batch.value;
    if (batches == null) return;
    final outcome = await service.issue(batches, valid);
    if (valid()) {
      _result.value = outcome;
      _batch.value = null;
    }
  });
}

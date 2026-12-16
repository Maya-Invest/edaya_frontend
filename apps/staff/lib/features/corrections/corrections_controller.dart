import 'dart:async';
import 'package:edaya_staff/services/table_preferences.dart';
import 'dart:convert';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/models/school_period.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';

const correctionWorkflows = [
  'grades',
  'attendance',
  'report_comments',
  'logbook',
  'discipline',
];
const correctionStatuses = [
  'pending',
  'approved_pending_publication',
  'published',
  'approved',
  'rejected',
  'withdrawn',
];
const correctionFilters = {
  'classGroupId': 'classes',
  'teacherSubjectId': 'teachers',
  'studentId': 'students',
};
const decisions = ['approve', 'reject', 'withdraw', 'publish'];

class CorrectionBatch {
  CorrectionBatch(this.key, this.items, this.total, this.offset, this.filters);
  final String key;
  final List<Json> items;
  final int total, offset;
  final Json filters;
  bool get more => offset < total;
}

typedef CorrectionRead = ({CorrectionBatch batch, Json? detail});

class CorrectionsController extends ReadController<CorrectionRead>
    with LevitTimeMixin {
  CorrectionsController(this.shell) : super(shell.session, shell.work);
  final AppShellController shell;
  late final preferences = TablePreferences(work, 'corrections', const [
    'target',
    'requester',
    'workflow',
    'submitted',
    'status',
  ]);
  late final _columns = own(LxVar<Set<String>>(preferences.read()));
  bool shows(String key) => _columns.value.contains(key);
  void show(String key, bool value) {
    final next = {..._columns.value};
    if (value) {
      next.add(key);
    } else {
      next.remove(key);
    }
    _columns.value = next;
    preferences.save(next);
  }

  Uri get uri => shell.router.address;
  Map<String, String> get query => uri.queryParameters;
  String get workflow =>
      correctionWorkflows.contains(query['workflow']) ? query['workflow']! : '';
  String get status => correctionStatuses.contains(query['status'])
      ? query['status']!
      : 'pending';
  String? get id => _value('correction');
  String? _value(String key) {
    final raw = query[key]?.trim();
    return raw == null || raw.isEmpty ? null : raw;
  }

  bool get active =>
      current &&
      uri.path == '/school/corrections' &&
      !shell.route.denied &&
      WorkspaceLink.corrections.allows(work.can);
  List<Json> get periods => schoolPeriods(work);
  String? get period => workflow == 'grades' || workflow == 'report_comments'
      ? (schoolPeriod(work, uri)?['id'])
      : null;
  Json get input => {
    if (workflow.isNotEmpty) 'workflow': workflow,
    'periodId': ?period,
    'status': status,
    for (final key in [...correctionFilters.keys, 'search']) key: ?_value(key),
    if (SchoolDates.parse(query['from'] ?? '') != null)
      'from': '${query['from']}T00:00:00.000Z',
    if (SchoolDates.parse(query['to'] ?? '') != null)
      'to': '${query['to']}T23:59:59.999Z',
  };
  String get _listKey => jsonEncode([input, query['refresh']]);
  late final search = own(TextEditingController(text: query['search']));
  late final start = own(TextEditingController(text: query['from']));
  late final end = own(TextEditingController(text: query['to']));
  late final reason = own(TextEditingController());
  final _busy = LxVar(false),
      _more = LxVar(false),
      _failed = LxVar(false),
      _moreError = LxVar(false),
      _datesError = LxVar(false),
      _hasReason = LxVar(false),
      _success = LxVar(false);
  bool get busy => _busy.value;
  bool get loadingMore => _more.value;
  bool get failed => _failed.value;
  bool get moreError => _moreError.value;
  bool get datesError => _datesError.value;
  bool get success => _success.value;
  bool get canSubmit =>
      action != null && !busy && (action != 'reject' || _hasReason.value);
  final _expanded = LxVar(false);
  bool get expanded => _expanded.value;
  void toggle() => _expanded.value = !expanded;
  int get advancedCount => [
    ...correctionFilters.keys,
    'from',
    'to',
  ].where((k) => _value(k) != null).length;
  bool get filtered =>
      advancedCount != 0 || status != 'pending' || workflow.isNotEmpty;
  void updateReason(String value) => _hasReason.value = value.trim().isNotEmpty;

  CorrectionBatch? _cache;
  Json? get detail =>
      data?.detail?['correction']?['id'] == id ? data?.detail : null;
  Json? get row => detail?['correction'];
  Json? get outcome => detail?['original']?['documentOutcome'];
  List<String> get consequences =>
      (row?['consequences'] as List? ?? const []).cast<String>();
  bool allowed(String choice) =>
      active &&
      decisions.contains(choice) &&
      detail?['allowedActions']?[choice] == true;
  String? get action => allowed(query['action'] ?? '') ? query['action'] : null;
  int _generation = 0;

  @override
  void onInit() {
    super.onInit();

    LxWorker.onChangeDistinct(
      lxComputed(() => (_listKey, id), isSensitive: true),
      (_) {
        if (!active) return;
        cancelTimer('search');
        for (final (field, key) in [
          (search, 'search'),
          (start, 'from'),
          (end, 'to'),
        ]) {
          final v = query[key] ?? '';
          if (field.text.trim() != v) {
            field.value = TextEditingValue(
              text: v,
              selection: TextSelection.collapsed(offset: v.length),
            );
          }
        }
        _datesError.value = false;
        _failed.value = false;
        reason.clear();
        updateReason('');
        unawaited(refresh());
      },
    );
  }

  Future<CorrectionBatch> _list(String key, [CorrectionBatch? previous]) async {
    final offset = previous?.offset ?? 0;
    final response = await work.client.listTeacherCorrections({
      ...input,
      'offset': offset,
      'limit': 25,
    });
    final page = rows(response['items']);
    if (page.any((e) => e['schoolId'] != work.schoolId)) {
      throw ApiError(403, null);
    }
    final total = (response['total'] as num).toInt();
    final seen = {for (final item in previous?.items ?? <Json>[]) item['id']};
    return CorrectionBatch(
      key,
      [
        ...?previous?.items,
        for (final item in page)
          if (seen.add(item['id'])) item,
      ],
      total,
      page.isEmpty ? total : offset + page.length,
      response['filters'],
    );
  }

  @override
  Future<CorrectionRead> read(LevitTaskContext task) async {
    if (!active) throw ApiError(403, null);
    final generation = ++_generation, key = _listKey, target = id;
    _more.value = false;
    _moreError.value = false;
    final batch = _cache?.key == key ? _cache! : await _list(key);
    if (!active || generation != _generation || target != id) {
      throw ApiError(403, null);
    }
    final selected = target == null
        ? null
        : await work.client.getTeacherCorrection({
            'correctionId': target,
          }, abortTrigger: task.cancelled);
    if (selected != null &&
        (selected['correction']['id'] != target ||
            selected['correction']['schoolId'] != work.schoolId)) {
      throw ApiError(403, null);
    }
    task.throwIfCancelled();
    if (active && generation == _generation) _cache = batch;
    return (batch: batch, detail: selected);
  }

  Future<void> more() async {
    final previous = data?.batch;
    if (!active ||
        busy ||
        loadingMore ||
        previous == null ||
        !previous.more ||
        previous.key != _listKey) {
      return;
    }
    final selected = detail, generation = _generation;
    _more.value = true;
    _moreError.value = false;
    try {
      final page = await _list(previous.key, previous);
      if (!active || generation != _generation || _listKey != previous.key) {
        return;
      }
      _cache = page;
      publish((batch: page, detail: selected));
    } catch (_) {
      if (active && generation == _generation) _moreError.value = true;
    } finally {
      if (active && generation == _generation) _more.value = false;
    }
  }

  String? get nextId => data?.batch.items
      .where((i) => i['id'] != id && i['status'] == 'pending')
      .firstOrNull?['id'];
  bool get hasNext =>
      nextId != null || status == 'pending' && data?.batch.more == true;
  Future<void> next() async {
    if (!active || busy || loadingMore || detail == null) return;
    final generation = _generation;
    while (nextId == null && hasNext) {
      final before = data?.batch.offset;
      await more();
      if (!active ||
          generation != _generation ||
          moreError ||
          before == data?.batch.offset) {
        return;
      }
    }
    if (nextId != null) open(nextId!);
  }

  void _go(
    Map<String, String?> changes, {
    bool replace = false,
    bool completed = false,
  }) {
    if (!active || busy) return;
    cancelTimer('search');
    _success.value = completed;
    _failed.value = false;
    final values = {...query};
    for (final e in changes.entries) {
      if (e.value == null || e.value!.isEmpty) {
        values.remove(e.key);
      } else {
        values[e.key] = e.value!;
      }
    }
    final next = Uri(
      path: uri.path,
      queryParameters: values.isEmpty ? null : values,
    );
    if (replace) {
      shell.router.replaceQuery(next);
    } else {
      shell.router.open(
        next,
        from: id != null && changes['correction'] != null
            ? uri
            : !changes.containsKey('correction')
            ? parent
            : null,
      );
    }
  }

  void filter(String key, String? value) {
    if (!active || busy) return;
    if (key == 'periodId') rememberSchoolPeriod(work, value);
    _go({
      key: value,
      'offset': null,
      'correction': null,
      'action': null,
    }, replace: key == 'search');
  }

  void searchNow(String value) => filter('search', value.trim());
  void typeSearch(String value) => debounce(
    'search',
    const Duration(milliseconds: 270),
    () => searchNow(value),
  );
  void dates() {
    final from = start.text.trim(), to = end.text.trim();
    _datesError.value =
        from.isNotEmpty && SchoolDates.parse(from) == null ||
        to.isNotEmpty && SchoolDates.parse(to) == null ||
        from.isNotEmpty && to.isNotEmpty && from.compareTo(to) > 0;
    if (!datesError) {
      _go({
        'from': from,
        'to': to,
        'offset': null,
        'correction': null,
        'action': null,
      });
    }
  }

  void reset() => _go({
    for (final k in [
      'workflow',
      'status',
      ...correctionFilters.keys,
      'from',
      'to',
      'offset',
      'correction',
      'action',
    ])
      k: null,
  }, replace: true);
  void open(String value) => _go({'correction': value, 'action': null});
  Uri? get parent {
    final origin = Uri.tryParse(shell.router.location.value.origin ?? '');
    return origin != null &&
            !origin.hasAuthority &&
            !origin.hasScheme &&
            origin.path == uri.path &&
            origin.queryParameters['correction'] != null
        ? origin
        : null;
  }

  void back() {
    if (active && !busy && parent != null) shell.router.returnTo(parent!);
  }

  void close() => _go({'correction': null, 'action': null});
  void cancel() => _go({'action': null}, replace: true);
  void choose(String value) {
    if (!allowed(value) || busy) return;
    if (value == 'approve' &&
        !consequences.any((c) => c != 'review_discipline_outcomes')) {
      unawaited(_decide(value, false));
    } else {
      _go({'action': value});
    }
  }

  Future<void> submit() async {
    final chosen = action;
    if (chosen == null || !canSubmit) return;
    await _decide(chosen, chosen != 'reject');
  }

  Future<void> retryDocument() async {
    final issuance = outcome?['issuanceId'];
    if (!active ||
        busy ||
        outcome?['status'] != 'failed' ||
        issuance is! String ||
        issuance.isEmpty) {
      return;
    }
    await _run(
      () => work.client.retryDocumentIssuance({
        'requestId': newUuid(),
        'issuanceId': issuance,
      }),
      stay: true,
    );
  }

  Future<void> _decide(String choice, bool confirmed) async {
    if (busy ||
        !allowed(choice) ||
        row == null ||
        choice == 'reject' && reason.text.trim().isEmpty) {
      return;
    }
    final grades = row!['workflow'] == 'grades';
    final payload = <String, dynamic>{
      'requestId': newUuid(),
      'correctionId': id!,
      'expectedVersion': row!['version'],
      if (choice == 'reject') 'reason': reason.text.trim(),
      if (!grades) 'confirmConsequences': confirmed,
    };
    final commands = work.client;
    await _run(
      () => switch (choice) {
        'publish' => commands.publishReportCommentCorrection(payload),
        'approve' =>
          grades
              ? commands.approveAssessmentMarksCorrection(payload)
              : commands.approveTeacherCorrection(payload),
        'withdraw' =>
          grades
              ? commands.withdrawAssessmentMarksCorrection(payload)
              : commands.withdrawTeacherCorrection(payload),
        _ =>
          grades
              ? commands.rejectAssessmentMarksCorrection(payload)
              : commands.rejectTeacherCorrection(payload),
      },
    );
  }

  Future<void> _run(
    Future<Json> Function() request, {
    bool stay = false,
  }) async {
    final before = uri;
    _busy.value = true;
    _failed.value = false;
    try {
      await request();
      if (!active) return;
      _cache = null;
      _busy.value = false;
      if (before != uri) {
        await refresh();
        return;
      }
      _go(
        {
          'refresh': DateTime.now().microsecondsSinceEpoch.toString(),
          if (!stay) 'correction': null,
          if (!stay) 'action': null,
        },
        replace: true,
        completed: true,
      );
    } catch (_) {
      if (active && uri == before) _failed.value = true;
    } finally {
      if (current) _busy.value = false;
    }
  }
}

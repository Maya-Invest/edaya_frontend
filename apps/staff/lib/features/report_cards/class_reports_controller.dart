import 'dart:async';
import 'dart:convert';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/class_context.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_period.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';

typedef ReportRoster = ({
  ClassContext group,
  List<Json> items,
  int total,
  String? cursor,
  bool missing,
});

class ClassReportsController extends ReadController<ReportRoster> {
  ClassReportsController(this.shell, this.group)
    : super(shell.session, shell.work);
  final AppShellController shell;
  final String group;
  Uri get uri => shell.router.address;
  List<Json> get periods => schoolPeriods(work);
  String? get term => schoolPeriod(work, uri)?['id'];
  String get search => uri.queryParameters['q']?.trim() ?? '';
  String get status => switch (uri.queryParameters['status']) {
    'draft' || 'generated' => 'generated',
    'published' => 'published',
    'none' => 'none',
    _ => 'all',
  };
  late final field = own(TextEditingController(text: search));
  final _busy = LxVar(false),
      _loading = LxVar(false),
      _error = LxVar<String?>(null);
  final _action = LxVar<String?>(null), _progress = LxVar(0), _count = LxVar(0);
  bool get busy => _busy.value;
  bool get loading => _loading.value;
  String? get issue => _error.value;
  String? get action => _action.value;
  int get done => _progress.value;
  int get count => _count.value;
  @override
  bool get canLoad =>
      work.yearId != null && term != null && work.can('REPORT_CARD_READ');
  bool get active =>
      current &&
      canLoad &&
      shell.route.classId == group &&
      shell.route.milestone?.id == 'R011';
  bool get generate => data?.group.allows('REPORT_CARD_GENERATE') == true;
  bool get export => data?.group.allows('REPORT_CARD_EXPORT') == true;
  bool can(String key, Json row) =>
      data?.group.allows(key) == true ||
      work.forStudent(key, row['studentId'], group);
  bool get interactive => active && !loading && !busy && action == null;
  @override
  void onInit() {
    super.onInit();
    LxWorker.onChangeDistinct(
      lxComputed(() => (term, status, search), isSensitive: true),
      (_) {
        if (!active) return;
        _reset();
        if (field.text != search) field.text = search;
        unawaited(refresh());
      },
    );
    own(shell.router.guardExit((_) async => !active || !busy));
  }

  void filter({String? period, String? query, String? state}) {
    if (!interactive) return;
    final params = {...uri.queryParameters};
    if (period != null && periods.any((v) => v['id'] == period)) {
      rememberSchoolPeriod(work, period);
      params['periodId'] = period;
    }
    if (query != null) {
      if (query.trim().isEmpty) {
        params.remove('q');
      } else {
        params['q'] = query.trim();
      }
    }
    if (state != null) {
      if (state == 'all') {
        params.remove('status');
      } else {
        params['status'] = state;
      }
    }
    shell.router.replaceQuery(uri.replace(queryParameters: params));
  }

  void detail(Json row) {
    if (!interactive ||
        !can('REPORT_CARD_READ', row) ||
        row['report'] == null) {
      return;
    }
    shell.router.open(
      Uri(
        pathSegments: [
          '',
          'classes',
          group,
          'report-cards',
          row['report']['id'],
        ],
        queryParameters: {...uri.queryParameters, 'periodId': term},
      ),
    );
  }

  Future<Json> _page({String? cursor, bool missing = false}) =>
      work.client.getClassReportRoster({
        'classGroupId': group,
        'periodId': term,
        if (!missing && search.isNotEmpty) 'q': search,
        if (missing || status != 'all')
          'status': missing
              ? 'none'
              : status == 'generated'
              ? 'draft'
              : status,
        'cursor': ?cursor,
      });
  @override
  Future<ReportRoster> read(LevitTaskContext task) async {
    final scope = await ClassContext.load(work, group);
    if (!scope.allows('REPORT_CARD_READ')) throw ApiError(403, null);
    final page = await _page();
    return (
      group: scope,
      items: rows(page['items']),
      total: page['matchedPupils'] as int,
      cursor: page['nextCursor'] as String?,
      missing: page['missingValues'] == true || page['missingGrading'] == true,
    );
  }

  Future<void> more() async {
    final first = data;
    if (!interactive || first == null || first.cursor == null) return;
    _loading.value = true;
    _error.value = null;
    try {
      final page = await _page(cursor: first.cursor);
      if (!active || first != data) return;
      if (page['nextCursor'] == first.cursor) throw const FormatException();
      final ids = first.items.map((v) => v['studentId']).toSet();
      publish((
        group: first.group,
        items: [
          ...first.items,
          ...rows(page['items']).where((r) => ids.add(r['studentId'])),
        ],
        total: first.total,
        cursor: page['nextCursor'] as String?,
        missing:
            first.missing ||
            page['missingValues'] == true ||
            page['missingGrading'] == true,
      ));
    } catch (_) {
      if (active && data == first) _error.value = 'more';
    } finally {
      if (current) _loading.value = false;
    }
  }

  final _pending = <String, Json>{};
  final _batches = <String, String>{};
  String? _student, _locale;
  bool _prepared = false;
  void _reset() {
    _action.value = null;
    _error.value = null;
    _loading.value = false;
    _progress.value = 0;
    _count.value = 0;
    _pending.clear();
    _batches.clear();
    _prepared = false;
    _student = null;
    _locale = null;
  }

  void prepare(String key, [Json? row]) {
    if (!interactive) return;
    if (row != null && data?.items.contains(row) != true) return;
    if (key == 'generate') {
      if (row == null
          ? !generate
          : row['report'] != null || !can('REPORT_CARD_GENERATE', row)) {
        return;
      }
    } else if (key != 'export' ||
        (row == null
            ? !export
            : row['report']?['status'] != 'published' ||
                  !can('REPORT_CARD_EXPORT', row))) {
      return;
    }
    _reset();
    _student = row?['studentId'];
    _action.value = key;
  }

  String? get selected => _student == null
      ? null
      : data?.items
            .where((v) => v['studentId'] == _student)
            .firstOrNull?['studentName'];
  Future<void> cancel() async {
    if (!active || busy) return;
    final reload = _prepared;
    _reset();
    if (reload) await refresh();
  }

  Future<void> _prepare() async {
    final api = work.client;
    if (action == 'generate') {
      final seen = <String?>{};
      String? cursor;
      do {
        if (!seen.add(cursor)) throw const FormatException();
        final page = await _page(missing: true, cursor: cursor);
        if (!active) return;
        for (final row in rows(page['items'])) {
          final String id = row['studentId'];
          if (row['report'] != null ||
              _student != null && id != _student ||
              !can('REPORT_CARD_GENERATE', row)) {
            continue;
          }
          _pending[id] = {
            'id': 'rcr-$id-$term',
            'studentId': id,
            'periodId': term,
            'generatedAt': DateTime.now().toUtc().toIso8601String(),
          };
        }
        cursor = page['nextCursor'];
      } while (cursor != null);
    } else {
      final published = await api.results.listAll({
        'classGroupId': group,
        'periodId': term,
        'status': 'published',
        if (_student != null) 'studentId': _student,
      });
      for (final row in published) {
        if (row['classGroupId'] != group ||
            row['periodId'] != term ||
            row['academicYearId'] != work.yearId ||
            row['status'] != 'published' ||
            _student != null && row['studentId'] != _student ||
            !can('REPORT_CARD_EXPORT', row)) {
          continue;
        }
        _pending[row['id']] = {
          'sourceId': row['id'],
          'studentId': row['studentId'],
          'classGroupId': group,
          'requestId': newUuid(),
        };
      }
    }
    if (!active) return;
    _count.value = _pending.length;
    _prepared = true;
  }

  Future<void> run(String locale) async {
    if (!active || busy || action == null || issue == 'complete') return;
    _locale ??= locale;
    _busy.value = true;
    _error.value = null;
    final api = work.client;
    try {
      if (!_prepared) await _prepare();
      if (!active) return;
      if (action == 'generate') {
        for (final id in _pending.keys.toList()) {
          if (!active || !can('REPORT_CARD_GENERATE', _pending[id]!)) return;
          await api.generateReportCardResult(_pending[id]!);
          if (!active) return;
          _pending.remove(id);
          _progress.value++;
        }
      } else {
        final items = _pending.values.toList();
        for (var i = 0; i < items.length; i += 50) {
          final chunk = items.skip(i).take(50).toList();
          if (!active ||
              !chunk.every((row) => can('REPORT_CARD_EXPORT', row))) {
            return;
          }
          final key = jsonEncode(chunk);
          final result = await api.requestDocumentIssuanceBatch({
            'templateKey': 'report-card.v1',
            'academicYearId': work.yearId,
            'locale': _locale,
            'requestId': _batches.putIfAbsent(key, newUuid),
            'items': chunk,
          });
          if (!active) return;
          _batches.remove(key);
          for (final row in rows(result['items'])) {
            if (row['issuanceId'] != null &&
                row['status'] != 'failed' &&
                chunk.any((v) => v['sourceId'] == row['sourceId'])) {
              _pending.remove(row['sourceId']);
            }
          }
          _progress.value = count - _pending.length;
        }
      }
      _error.value = _pending.isEmpty ? 'complete' : 'partial';
    } catch (_) {
      if (active) _error.value = 'partial';
    } finally {
      if (current) _busy.value = false;
    }
  }
}

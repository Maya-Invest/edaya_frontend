import 'package:edaya_shared/edaya_shared.dart'
    show SchoolClock, WorkspaceBound;
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:levit_flutter/levit_flutter.dart';

int byStartDate(Map<String, dynamic> a, Map<String, dynamic> b) =>
    '${a['startDate']}'.compareTo('${b['startDate']}');

/// The period [now] falls in, or the latest one. [rows] are in date order.
Map<String, dynamic>? currentPeriod(
  List<Map<String, dynamic>> rows,
  DateTime now,
) =>
    rows.where((p) {
      final start = DateTime.tryParse('${p['startDate']}');
      final end = DateTime.tryParse('${p['endDate']}');
      return start != null &&
          end != null &&
          !now.isBefore(start) &&
          now.isBefore(end.add(const Duration(days: 1)));
    }).firstOrNull ??
    rows.lastOrNull;

/// The period's averages. Older servers answer the same through a query.
Future<Map<String, dynamic>> readPeriodOverview(
  SchoolClient client,
  String studentId,
  String periodId,
) async {
  final key = {'studentId': studentId, 'periodId': periodId};
  try {
    return await client.getGuardianPeriodOverview(key);
  } on ApiError catch (error) {
    if (error.status != 404 && error.status != 405) rethrow;
    return client.runQuery('get-guardian-period-results', key);
  }
}

class PeriodResultsController extends LevitController with WorkspaceBound {
  PeriodResultsController({
    this.client,
    this.periodLoader,
    this.resultLoader,
    required this.studentId,
    required this.yearId,
    this.initialPeriod,
    this.subjectId,
    this.focusMarkId,
  });
  final SchoolClient? client;
  final Future<List<Map<String, dynamic>>> Function()? periodLoader;
  final Future<Map<String, dynamic>> Function(String)? resultLoader;
  final String studentId, yearId;
  final String? initialPeriod, subjectId, focusMarkId;
  final _periods = LxVar<List<Map<String, dynamic>>>([]);
  late final periods = _periods.asReadable;
  final _selectedPeriod = LxVar<String?>(null);
  late final selectedPeriod = _selectedPeriod.asReadable;
  final _readStatus = LxVar<LxStatus<Map<String, dynamic>?>>(
    LxWaiting(),
    isSensitive: true,
  );
  final _appendStatus = LxVar<LxStatus<void>>(LxIdle(), isSensitive: true);
  late final result = lxComputed(
    () => _readStatus.value.valueOrNull,
    isSensitive: true,
  );
  late final loading = lxComputed(() => _readStatus.value.isWaiting);
  late final failed = lxComputed(() => _readStatus.value.hasError);
  late final loadingMore = lxComputed(() => _appendStatus.value.isWaiting);
  late final pageFailed = lxComputed(() => _appendStatus.value.hasError);

  late final Future<void> initialized;
  // Paging shares the selected period's generation, including A -> B -> A.
  int _generation = 0;
  @override
  void onInit() {
    super.onInit();

    initialized = initialize();
  }

  Future<void> initialize() async {
    final generation = ++_generation;
    Levit.batch(() {
      _readStatus.value = LxWaiting();
      _appendStatus.value = LxIdle();
    });
    try {
      if (client != null && subjectId != null && initialPeriod != null) {
        await select(initialPeriod!);
        return;
      }
      final rows =
          await (periodLoader?.call() ??
              client!.academicPeriods.listAll({'academicYearId': yearId}));
      rows.sort(byStartDate);
      if (workspaceExpired || generation != _generation) return;
      _periods.value = rows;
      if (initialPeriod != null &&
          !rows.any((row) => row['id'] == initialPeriod)) {
        _readStatus.value = LxError(StateError('Unknown period'));
        return;
      }
      final selected =
          rows.where((p) => p['id'] == initialPeriod).firstOrNull ??
          currentPeriod(rows, SchoolClock.of(scope).read());
      if (selected == null) {
        _readStatus.value = const LxSuccess(null);
        return;
      }
      await select(selected['id'] as String);
    } catch (error, stack) {
      if (!workspaceExpired && generation == _generation) {
        _readStatus.value = LxError(error, stack);
      }
    }
  }

  Future<Map<String, dynamic>> _read(String period) async {
    if (resultLoader != null) return resultLoader!(period);
    final key = {'studentId': studentId, 'periodId': period};
    try {
      if (subjectId == null) {
        return await client!.getGuardianPeriodOverview(key);
      }
      final page = await client!.getGuardianSubjectMarks({
        ...key,
        'subjectId': subjectId,
        if (focusMarkId != null) 'focusMarkId': focusMarkId,
      });
      if (page['academicYearId'] != yearId || page['periodId'] != period) {
        throw StateError('Unexpected period');
      }
      return {
        ...page,
        'sections': [if (page['section'] != null) page['section']],
        'marks': [
          ...page['marks'] as List,
          if (page['focusedMark'] != null) page['focusedMark'],
        ],
      };
    } on ApiError catch (error) {
      if (error.status != 404 && error.status != 405) rethrow;
      final legacy = await client!.runQuery('get-guardian-period-results', key);
      if (subjectId == null) return legacy;
      final catalog = await client!.academicPeriods.listAll({
        'academicYearId': yearId,
      });
      final selected = catalog.where((row) => row['id'] == period).firstOrNull;
      if (selected == null) throw StateError('Unknown period');
      return {...legacy, 'periodName': selected['name']};
    }
  }

  Future<void> select(String id) async {
    final generation = ++_generation;
    Levit.batch(() {
      _selectedPeriod.value = id;
      _readStatus.value = LxWaiting();
      _appendStatus.value = LxIdle();
    });
    try {
      final response = await _read(id);
      if (workspaceExpired || generation != _generation) return;
      _readStatus.value = LxSuccess(response);
    } catch (error, stack) {
      if (!workspaceExpired && generation == _generation) {
        _readStatus.value = LxError(error, stack);
      }
    }
  }

  Future<void> loadMore() async {
    final data = result.value;
    final cursor = data?['nextCursor'];
    if (loadingMore.value || data == null || cursor is! String) return;
    final generation = _generation;
    _appendStatus.value = LxWaiting();
    try {
      final page = await client!.getGuardianSubjectMarks({
        'studentId': studentId,
        'periodId': selectedPeriod.value,
        'subjectId': subjectId,
        'cursor': cursor,
      });
      if (workspaceExpired || generation != _generation) return;
      if (page['academicYearId'] != yearId ||
          page['periodId'] != selectedPeriod.value) {
        throw StateError('Unexpected period');
      }
      if (page['section'] == null || page['state'] != data['state']) {
        await select(selectedPeriod.value!);
        return;
      }
      final combined = {
        for (final row in [...data['marks'] as List, ...page['marks'] as List])
          row['id']: row,
      };
      Levit.batch(() {
        _readStatus.value = LxSuccess({
          ...data,
          'section': page['section'],
          'sections': [page['section']],
          'marks': combined.values.toList(),
          'nextCursor': page['nextCursor'],
        });
        _appendStatus.value = const LxSuccess(null);
      });
    } catch (error, stack) {
      if (workspaceExpired || generation != _generation) return;
      if (error is ApiError && (error.status == 401 || error.status == 403)) {
        Levit.batch(() {
          _readStatus.value = LxError(error, stack);
          _appendStatus.value = LxIdle();
        });
      } else {
        _appendStatus.value = LxError(error, stack);
      }
    }
  }

  List<Map<String, dynamic>> get sections =>
      (result.value?['sections'] as List? ?? [])
          .map((r) => Map<String, dynamic>.from(r as Map))
          .toList();
  List<Map<String, dynamic>> get marks =>
      (result.value?['marks'] as List? ?? [])
          .map((r) => Map<String, dynamic>.from(r as Map))
          .toList()
        ..sort((a, b) {
          final date = '${b['date'] ?? ''}'.compareTo('${a['date'] ?? ''}');
          return date == 0 ? '${a['id']}'.compareTo('${b['id']}') : date;
        });
  @override
  Future<void> onClose() async {
    _generation++;
    await super.onClose();
  }
}

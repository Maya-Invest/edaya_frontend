import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/services/document_download.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'attendance_writer.dart';

const completions = ['all', 'marked', 'partial', 'unmarked'];

class DailyAttendanceController extends ReadController<Json> {
  DailyAttendanceController(this.shell)
    : group = shell.route.classId!,
      super(shell.session, shell.work);
  final AppShellController shell;
  final String group;
  String? _grade;
  late final writer = AttendanceWriter(
    work,
    gradeOf: (id) => group == id ? _grade : null,
  );
  bool get active =>
      current &&
      !shell.route.denied &&
      work.can('ATTENDANCE_READ') &&
      group == shell.route.classId &&
      shell.router.address.pathSegments.elementAtOrNull(2) == 'attendance';
  Map<String, String> get query => shell.router.address.queryParameters;
  String? get id => shell.route.id;
  String get completion =>
      completions.contains(query['completion']) ? query['completion']! : 'all';
  bool get daily => data?['mode'] == 'daily';
  bool get canCreate =>
      active && daily && writer.allowed('ATTENDANCE_RECORD', group);
  bool get creating =>
      id == null &&
      canCreate &&
      [
        'attendance-roll-call',
        'create-roll-call',
      ].any((m) => query['modal'] == m || query['task'] == m);
  int get total => data?['studentCount'] ?? 0;
  String progress(Json row) => total == 0 || row['recordedCount'] == 0
      ? 'unmarked'
      : row['recordedCount'] >= total
      ? 'marked'
      : 'partial';
  List<Json> get days => rows(data?['days'] ?? const []);
  Json? get selected => days.where((d) => d['id'] == id).firstOrNull;
  List<Json> get matching => completion == 'all'
      ? days
      : days.where((r) => progress(r) == completion).toList();
  final _busy = LxVar(false),
      _failed = LxVar(false),
      _issued = LxVar<String?>(null);
  bool get busy => _busy.value;
  bool get failed => _failed.value;
  String? get issued => _issued.value;
  final _requests = <String, String>{};

  @override
  Future<Json> read(LevitTaskContext task) async {
    if (!active) throw ApiError(403, null);
    final api = work.client;
    final cls =
        scope
            ?.findOrNull<ShellDataController>()
            ?.classes
            .where((c) => c['id'] == group)
            .firstOrNull ??
        await api.classGroups.get(group);
    if (cls['id'] != group ||
        cls['academicYearId'] != work.yearId ||
        cls['schoolId'] != work.schoolId) {
      throw ApiError(403, null);
    }
    task.throwIfCancelled();
    _grade = cls['gradeLevelId'];
    if (!writer.allowed('ATTENDANCE_READ', group)) throw ApiError(403, null);
    final result = await api.getClassAttendanceOverview({
      'classGroupId': group,
    }, abortTrigger: task.cancelled);
    final days = <Json>[];
    for (final row in rows(result['days'])) {
      final day = (row['date'] as String).split('T').first;
      if (SchoolDates.parse(day) == null || row['id'] != 'daily:$group:$day') {
        throw ApiError(403, null);
      }
      days.add({...row, 'date': day});
    }
    days.sort((a, b) => (b['date'] as String).compareTo(a['date']));
    return {...result, 'mode': cls['attendanceMode'], 'days': days};
  }

  Uri _uri({String? record, String? filter, bool create = false}) {
    final params = {
      'completion': ?(filter ?? completion) == 'all'
          ? null
          : filter ?? completion,
      if (create) ...{'modal': 'attendance-roll-call', 'tab': 'create'},
    };
    return Uri(
      pathSegments: ['', 'classes', group, 'attendance', ?record],
      queryParameters: params.isEmpty ? null : params,
    );
  }

  void filter(String value) {
    if (active && completions.contains(value)) {
      shell.router.replaceQuery(_uri(filter: value));
    }
  }

  void open(Json row) {
    if (active && matching.contains(row)) {
      shell.router.open(_uri(record: row['id']));
    }
  }

  void create() {
    if (canCreate) shell.router.open(_uri(create: true));
  }

  void close() {
    if (active) shell.router.replace(_uri().toString());
  }

  void saved(Occurrence occurrence) {
    if (!active) return;
    if (creating) shell.router.replace(_uri(record: occurrence.key).toString());
    refresh();
  }

  Future<void> export(Json day, String language) async {
    if (!active ||
        busy ||
        !days.contains(day) ||
        !writer.allowed('ATTENDANCE_READ', group)) {
      return;
    }
    _busy.value = true;
    _failed.value = false;
    final key = day['id'] as String;
    try {
      final result = await work.client.requestDocumentIssuance({
        'requestId': _requests.putIfAbsent(key, newUuid),
        'templateKey': 'attendance-sheet.v1',
        'classGroupId': group,
        'academicYearId': work.yearId,
        'sourceId': '$group:${day['date']}',
        'locale': language,
      });
      if (!active) return;
      if (result['status'] == 'failed') throw ApiError(422, null);
      if ({'ready', 'preview'}.contains(result['status'])) {
        await DocumentDownload.save(
          session,
          work,
          result['id'],
          'attendance',
          () => active,
        );
      }
      _requests.remove(key);
      if (active) _issued.value = key;
    } catch (_) {
      if (active) _failed.value = true;
    } finally {
      if (current) _busy.value = false;
    }
  }
}

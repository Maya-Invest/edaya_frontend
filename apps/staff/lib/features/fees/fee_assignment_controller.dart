import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'fee.dart';
import 'fees_service.dart';

enum AssignmentIssue { denied, duplicate, invalid, uncertain }

typedef AssignmentDone = void Function(String? chargeId, String feeId);
typedef Candidates = ({List<Json> students, Set<(String, String)> assigned});

class FeeAssignmentController extends ReadController<Candidates> {
  FeeAssignmentController(
    this.shell,
    List<Fee> all,
    this.fixed,
    this.cancel,
    this.done,
    this.confirm,
  ) : fees = all
          .where((f) => f.active && (fixed == null || fixed == f.id))
          .toList(),
      super(shell.session, shell.work);
  final AppShellController shell;
  final List<Fee> fees;
  final String? fixed;
  final VoidCallback cancel;
  final AssignmentDone done;
  final Future<bool> Function(BuildContext) confirm;
  late final service = FeesService(work);
  late final search = own(TextEditingController());
  late final due = own(TextEditingController());
  late final amount = own(TextEditingController());
  late final _fee = own(LxVar(fees.firstOrNull, isSensitive: true));
  final _class = LxVar<String?>(null, isSensitive: true);
  final _due = LxVar('', isSensitive: true);
  final _amount = LxVar('', isSensitive: true);
  final _query = LxVar('', isSensitive: true);
  final _batch = LxVar(false);
  final _busy = LxVar(false);
  final _selected = LxVar(<String>{}, isSensitive: true);
  final _limit = LxVar(12);
  final _issue = LxVar<AssignmentIssue?>(null);
  bool _saved = false;
  String _id = newUuid();
  bool get busy => _busy.value;
  bool get batch => _batch.value;
  bool get locked => busy || issue == AssignmentIssue.uncertain;
  bool get active =>
      current &&
      shell.router.address.queryParameters['modal'] == 'assign-fee' &&
      work.can('PAYMENT_RECORD');
  bool get dirty =>
      _selected.value.isNotEmpty ||
      _amount.value.isNotEmpty ||
      _due.value.isNotEmpty ||
      fee != fees.firstOrNull;
  AssignmentIssue? get issue => _issue.value;
  Fee? get fee => _fee.value;
  String? get classId => _class.value;
  int get count => _selected.value.length;
  int get limit => _limit.value;
  int? get price => fee?.currency.parse(_amount.value);
  bool get validAmount => _amount.value.isEmpty || (price ?? 0) > 0;
  bool get validDate =>
      _due.value.isEmpty || SchoolDates.civil(_due.value) != null;
  bool get ready =>
      active &&
      !busy &&
      !_saved &&
      fee != null &&
      validAmount &&
      validDate &&
      count > 0 &&
      count <= (batch ? 100 : 1) &&
      selected.length == count &&
      selected.every(eligible);
  bool checked(Json s) => _selected.value.contains(s['id']);
  bool eligible(Json s) =>
      work.forStudent('PAYMENT_RECORD', s['id'], s['classId']) &&
      data?.assigned.contains((fee!.id, s['id'] as String)) == false;
  List<Json> get selected => data?.students.where(checked).toList() ?? [];
  List<Json> get hiddenSelection {
    final visible = matched.take(limit).toSet();
    return selected.where((entry) => !visible.contains(entry)).toList();
  }

  Map<String, String> get classes {
    final shared = scope?.findOrNull<ShellDataController>();
    if (shared?.work != work || !work.can('CLASS_READ')) return {};
    return shared!.classNames;
  }

  List<Json> get matched {
    final needle = _query.value;
    final labels = classes;
    return (data?.students ?? <Json>[])
        .where(
          (s) =>
              eligible(s) &&
              (classId == null || s['classId'] == classId) &&
              [name(s), s['identifier'], labels[s['classId']]]
                  .whereType<String>()
                  .any((v) => v.toLowerCase().contains(needle)),
        )
        .toList();
  }

  @override
  void onInit() {
    super.onInit();
    own(shell.router.guardExit(_exit));
  }

  Future<bool> _exit(Uri next) async {
    if (_saved || !active) return true;
    if (busy) return false;
    if (!dirty) return true;
    final context = shell
        .router
        .router
        .routerDelegate
        .navigatorKey
        .currentState
        ?.overlay
        ?.context;
    return context != null && await confirm(context) && active && !busy;
  }

  @override
  Future<Candidates> read(LevitTaskContext task) async {
    if (!active || !work.can('STUDENT_READ')) throw ApiError(403, null);
    final result = <String, Json>{};
    while (active) {
      final response = await work.client.getStudentDirectory({
        'limit': 100,
        'offset': result.length,
        'sort': 'name',
      }, abortTrigger: task.cancelled);
      final part = rows(response['rows']);
      for (final s in part) {
        final id = s['id'] as String;
        if (result.containsKey(id) ||
            s['schoolId'] != null && s['schoolId'] != work.schoolId) {
          throw const FormatException('Wrong pupil');
        }
        result[id] = s;
      }
      if (result.length >= response['total']) break;
      if (part.isEmpty) throw const FormatException('Incomplete student list');
    }
    final assigned = <(String, String)>{};
    int offset = 0;
    while (active) {
      final records = await work.client
          .listEntityByPublicName('student-service-enrollments', {
            ...service.context,
            'status': 'active',
            'catalogServiceId': ?fixed,
            r'$limit': 500,
            r'$offset': offset,
          });
      for (final r in records) {
        service.check(r);
        if (!assigned.add((r['catalogServiceId'], r['studentId']))) {
          throw const FormatException('Duplicate assignment');
        }
      }
      if (records.length < 500) break;
      offset += records.length;
    }
    return (students: result.values.toList(), assigned: assigned);
  }

  void type(String value) {
    _query.value = value.trim().toLowerCase();
    _limit.value = 12;
  }

  void filterClass(String? value) {
    _class.value = value;
    _limit.value = 12;
  }

  void more() => _limit.value += 20;
  void _changed() {
    _issue.value = null;
    _id = newUuid();
  }

  void setBatch(bool value) {
    if (locked || batch == value) return;
    _batch.value = value;
    _selected.value = {};
    _changed();
  }

  void chooseFee(String? id) {
    if (locked || fixed != null) return;
    final next = fees.where((f) => f.id == id).firstOrNull;
    if (next == null || next == fee) return;
    _fee.value = next;
    _selected.value = {};
    _changed();
  }

  void toggle(Json s) {
    if (locked || !eligible(s)) return;
    final id = s['id'] as String;
    final values = <String>{..._selected.value};
    if (!values.remove(id)) {
      if (!batch) values.clear();
      if (values.length >= 100) return;
      values.add(id);
    }
    _selected.value = values;
    _changed();
  }

  void changePrice(String value) {
    if (!locked) {
      _amount.value = value.trim();
      _changed();
    }
  }

  void changeDate(String value) {
    if (!locked) {
      _due.value = value.trim();
      _changed();
    }
  }

  Future<void> submit() async {
    if (!ready) return;
    await runJoin<void>('assign-fee', (task) async {
      if (!ready) return;
      _busy.value = true;
      final charge = _id;
      final id = fee!.id;
      final ids = _selected.value;
      final payload = <String, dynamic>{
        'id': charge,
        'catalogServiceId': id,
        'priceOverride': ?price,
        if (batch) 'studentIds': ids.toList() else 'studentId': ids.single,
        if (_due.value.isNotEmpty) 'dueDate': _due.value,
      };
      try {
        final rows = batch
            ? await work.client.runListCommand(
                'enroll-students-in-service',
                payload,
              )
            : [
                await work.client.runCommand(
                  'enroll-student-in-service',
                  payload,
                ),
              ];
        if (!active || task.isCancelled) return;
        final pending = {...ids};
        for (final r in rows) {
          service.check(r);
          final expected = ids.length == 1
              ? charge
              : '$charge:${r["studentId"]}';
          if (r['id'] != expected ||
              r['catalogServiceId'] != id ||
              !pending.remove(r['studentId'])) {
            throw const FormatException('Wrong assignment');
          }
        }
        if (pending.isNotEmpty) {
          throw const FormatException('Missing assignment');
        }
        _saved = true;
        done(batch ? null : charge, id);
      } catch (e) {
        if (!active || task.isCancelled) return;
        _issue.value = switch (e) {
          ApiError(status: 401 || 403) => AssignmentIssue.denied,
          ApiError(status: 409) => AssignmentIssue.duplicate,
          ApiError(status: 400 || 422) => AssignmentIssue.invalid,
          _ => AssignmentIssue.uncertain,
        };
      } finally {
        if (current && !task.isCancelled) _busy.value = false;
      }
    }, metadata: privateTask);
  }
}

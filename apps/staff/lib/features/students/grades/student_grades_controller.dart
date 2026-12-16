import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/class_context.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/features/students/profile/student_profile_controller.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:levit_flutter/levit_flutter.dart';

class StudentGradesController extends ReadController<Json> {
  StudentGradesController(this.profile) : super(profile.session, profile.work);
  final StudentProfileController profile;
  final _loading = LxVar(false), _failed = LxVar(false);
  bool get loadingMore => _loading.value;
  bool get failed => _failed.value;
  bool get active =>
      current && profile.active && profile.grades && work.can('GRADE_READ');
  String? get group => profile.data?['classId'];
  Uri get address => profile.directory.shell.router.address;
  String? get subject {
    final value = address.queryParameters['subject'];
    return value == null || value.trim().isEmpty ? null : value;
  }

  List<Json> get groups => rows(data?['subjects'] ?? const []);
  List<Json> items(String key) => rows(
    data?['items'] ?? const [],
  ).where((r) => r['subject'] == key).toList();
  bool expandable(Json row) =>
      row['total'] > 1 || items(row['subject']).isEmpty;
  bool visible(Json row) => !expandable(row) || row['subject'] == subject;
  bool more(Json row) =>
      row['subject'] == subject && data?['nextCursor'] != null;
  bool get manage => group != null && _link(group!, manage: true);
  bool canOpen(Json item) => _link(item['classGroupId']);
  bool _link(String id, {bool manage = false}) {
    if (!active ||
        !WorkspaceNavigation.enabledLinks.contains(WorkspaceLink.evaluations)) {
      return false;
    }
    final c = scope
        ?.findOrNull<ShellDataController>()
        ?.classes
        .where((r) => r['id'] == id)
        .firstOrNull;
    final access = ClassContext(
      work,
      id,
      c?['gradeLevelId'] ?? '',
      c?['name'] ?? '',
    );
    return [
      'GRADE_MANAGE',
      'ASSESSMENT_READ',
      if (!manage) ...['GRADE_READ', 'ASSESSMENT_MANAGE'],
    ].any((p) => access.allows(p, anySubject: true));
  }

  void open([Json? item]) {
    if (item == null ? !manage : !canOpen(item)) return;
    profile.directory.shell.router.openRelated(
      Uri(
        pathSegments: [
          '',
          'classes',
          item?['classGroupId'] ?? group!,
          'evaluations',
          if (item != null) ...[item['assessmentId'], 'details'],
        ],
      ),
    );
  }

  String? period(Json item) {
    final date = (item['date'] as String).split('T').first;
    bool inPeriod(Json r) {
      final start = (r['startDate'] as String?)?.split('T').first;
      final end = (r['endDate'] as String?)?.split('T').first;
      return start != null &&
          end != null &&
          SchoolDates.parse(date) != null &&
          date.compareTo(start) >= 0 &&
          date.compareTo(end) <= 0;
    }

    final periods = work.periods.where(inPeriod);
    return periods.length == 1 ? periods.single['name'] : null;
  }

  void _select(String? value) {
    final params = {...address.queryParameters}..remove('subject');
    if (value != null) params['subject'] = value;
    profile.directory.shell.router.replaceQuery(
      address.replace(queryParameters: params),
    );
  }

  void toggle(Json row) {
    if (!active || !groups.contains(row) || !expandable(row)) return;
    _select(subject == row['subject'] ? null : row['subject']);
  }

  @override
  void onInit() {
    super.onInit();
    LxWorker.onChangeDistinct(lxComputed(() => subject, isSensitive: true), (
      _,
    ) {
      if (!active) return;
      _loading.value = false;
      _failed.value = false;
      unawaited(refresh());
    });
  }

  Future<Json> _fetch(String? key, [String? cursor]) =>
      work.client.getStudentGradeHistory({
        'studentId': profile.id,
        'subject': ?key,
        'cursor': ?cursor,
      });
  @override
  Future<Json> read(LevitTaskContext task) async {
    if (!active) throw ApiError(403, null);
    final key = subject;
    final page = await _fetch(key);
    if (active &&
        key != null &&
        subject == key &&
        !rows(page['subjects']).any((r) => r['subject'] == key)) {
      _select(null);
    }
    return page;
  }

  Future<void> loadMore() async {
    final key = subject, old = data;
    if (!active ||
        loadingMore ||
        old == null ||
        key == null ||
        old['nextCursor'] == null) {
      return;
    }
    bool valid() => active && data == old && subject == key;
    _loading.value = true;
    _failed.value = false;
    try {
      final page = await _fetch(key, old['nextCursor']);
      if (!valid()) return;
      final entries = rows(old['items']);
      final seen = entries.map((r) => r['id']).toSet();
      publish({
        ...page,
        'items': [
          ...entries,
          ...rows(page['items']).where((r) => seen.add(r['id'])),
        ],
      });
    } catch (e) {
      if (valid()) {
        if (e is ApiError && e.status == 403) {
          await refresh();
        } else {
          _failed.value = true;
        }
      }
    } finally {
      if (active && subject == key) _loading.value = false;
    }
  }
}

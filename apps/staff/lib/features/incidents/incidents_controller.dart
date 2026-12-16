import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/features/students/profile/student_profile_controller.dart';
import 'package:edaya_staff/services/csv.dart';
import 'package:edaya_staff/services/document_download.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';

typedef IncidentData = ({
  List<Json> records,
  Map<String, Json> students,
  List<Json> sanctions,
});
const incidentKinds = [
  'positive',
  'minor_infraction',
  'major_infraction',
  'emergency',
];
const categories = ['Behavior', 'Tardiness', 'Conflict', 'Other'];
const severities = ['low', 'medium', 'high'];
const incidentStatuses = ['open', 'resolved', 'cancelled'];
const eventRoles = ['subject', 'witness', 'victim'];
String category(Json row) => switch (row['kind']) {
  'positive' => 'Behavior',
  'minor_infraction' => 'Tardiness',
  'major_infraction' => 'Conflict',
  _ => 'Other',
};
String severity(Json row) => switch (row['kind']) {
  'positive' || 'minor_infraction' => 'low',
  'major_infraction' => 'medium',
  _ => 'high',
};
String summary(Json row) => row['title']?.toString().trim().isNotEmpty == true
    ? row['title']
    : row['description'] ?? '';
String incidentDate(Json row) => row['date']?.toString().split('T').first ?? '';
List<Json> participants(Json row) => rows(row['participants'] ?? []);

class IncidentsController extends ReadController<IncidentData>
    with LevitTimeMixin {
  IncidentsController(this.shell, {this.profile})
    : super(shell.session, shell.work);
  final AppShellController shell;
  final StudentProfileController? profile;
  late final search = own(TextEditingController(text: filters['q']));
  final _filters = LxVar(false),
      _busy = LxVar(false),
      _failed = LxVar(false),
      _issued = LxVar<String?>(null, isSensitive: true);
  bool get showFilters => _filters.value;
  bool get busy => _busy.value;
  bool get failed => _failed.value;
  String? get issued => _issued.value;
  final _ids = <String, String>{};
  Uri get uri => shell.router.address;
  String? get id =>
      profile != null ? null : uri.pathSegments.elementAtOrNull(2);
  Json? get record => data?.records.where((e) => e['id'] == id).firstOrNull;
  bool get resolved => record?['status'] == 'resolved';
  Map<String, String> get classes =>
      scope?.findOrNull<ShellDataController>()?.classNames ?? {};
  String student(String studentId) => data?.students[studentId] == null
      ? studentId
      : name(data!.students[studentId]!);
  String names(Json row) =>
      participants(row).map((p) => student(p['studentId'])).toSet().join(', ');
  bool get active =>
      current &&
      canLoad &&
      (profile != null
          ? profile!.currentTab == 'incidents'
          : uri.path == '/school/events' ||
                uri.path.startsWith('/school/events/'));
  @override
  bool get canLoad =>
      profile?.can('DISCIPLINE_READ') ?? work.can('DISCIPLINE_READ');
  bool can(String permission) {
    if (!active) return false;
    if (profile != null) return profile!.can(permission);
    if (record == null) return work.can(permission);
    final links = participants(record!);
    return links.isEmpty
        ? work.forStudent(permission, '', record!['classGroupId'])
        : links.every(
            (p) => work.forStudent(
              permission,
              p['studentId'],
              record!['classGroupId'] ??
                  data?.students[p['studentId']]?['classId'],
            ),
          );
  }

  String? get action => switch (uri.queryParameters['modal']) {
    'create' || 'add-incident' when can('DISCIPLINE_CREATE') => 'create',
    'edit' when record != null && can('DISCIPLINE_MANAGE') => 'edit',
    'delete' when record != null && can('DISCIPLINE_MANAGE') => 'delete',
    'resolve' when record != null && !resolved && can('DISCIPLINE_VALIDATE') =>
      'resolve',
    _ => null,
  };
  Map<String, String> get filters => {
    for (final e in uri.queryParameters.entries)
      if (e.value.trim().isNotEmpty &&
          switch (e.key) {
            'q' => true,
            'class' => e.value != 'all',
            'severity' => severities.contains(e.value),
            'category' => categories.contains(e.value),
            'status' => incidentStatuses.contains(e.value),
            _ => false,
          })
        e.key: e.value.trim(),
  };
  List<Json> get matching {
    final f = filters, q = filters['q']?.toLowerCase();
    final group = f['class'];
    return (data?.records ?? const <Json>[]).where((r) {
      final links = participants(r);
      return (group == null ||
              links.isEmpty ||
              links.any(
                (l) => data?.students[l['studentId']]?['classId'] == group,
              )) &&
          (q == null ||
              summary(r).toLowerCase().contains(q) ||
              names(r).toLowerCase().contains(q)) &&
          (f['category'] == null || f['category'] == category(r)) &&
          (f['severity'] == null || f['severity'] == severity(r)) &&
          (f['status'] == null || f['status'] == r['status']);
    }).toList();
  }

  Map<String, int> get counts => {
    for (final key in severities.reversed)
      key: data?.records.where((r) => severity(r) == key).length ?? 0,
  };
  void toggleFilters() => _filters.value = !showFilters;
  @override
  void onInit() {
    super.onInit();
    if (profile == null) {
      LxWorker.onChangeDistinct(lxComputed(() => id, isSensitive: true), (_) {
        if (active) {
          _filters.value = false;
          _failed.value = false;
          unawaited(refresh());
        }
      });
      LxWorker.onChangeDistinct(
        lxComputed(() => filters['q'] ?? '', isSensitive: true),
        (text) {
          if (active && search.text.trim() != text) search.text = text;
        },
      );
    }
  }

  void filter(String key, String? value) {
    if (!active || id != null || profile != null) return;
    final next = {...filters, key: value}
      ..removeWhere((k, v) => v == null || v.isEmpty || v == 'all');
    shell.router.replaceQuery(
      Uri(path: uri.path, queryParameters: next.isEmpty ? null : next),
    );
  }

  void input(String value) => debounce(
    'search',
    const Duration(milliseconds: 250),
    () => commit(value),
  );
  void commit(String value) {
    cancelTimer('search');
    filter('q', value.trim());
  }

  void resetFacets() {
    if (!active || id != null || profile != null) return;
    cancelTimer('search');
    final q = search.text.trim();
    shell.router.replaceQuery(
      Uri(path: uri.path, queryParameters: q.isEmpty ? null : {'q': q}),
    );
  }

  void reset() {
    cancelTimer('search');
    search.clear();
    shell.router.replaceQuery(Uri(path: '/school/events'));
  }

  void export() {
    if (!active || matching.isEmpty) return;
    downloadCsv('incidents.csv', [
      ['date', 'student', 'category', 'severity', 'status', 'summary'],
      for (final r in matching)
        [
          incidentDate(r),
          names(r),
          category(r),
          severity(r),
          r['status'],
          summary(r),
        ],
    ]);
  }

  void navigate({String? recordId, String? mode}) {
    if (!active || busy) return;
    cancelTimer('search');
    if (profile != null) {
      profile!.open(mode == null ? null : 'add-incident');
      return;
    }
    final params = {...filters, 'modal': ?mode};
    final path = recordId == null
        ? '/school/events'
        : '/school/events/${Uri.encodeComponent(recordId)}';
    final next = Uri(
      path: path,
      queryParameters: params.isEmpty ? null : params,
    );
    if (mode == null && path == uri.path) {
      shell.router.replaceQuery(next);
    } else {
      shell.router.open(next);
    }
  }

  void open(Json row) {
    if (data?.records.contains(row) == true) navigate(recordId: row['id']);
  }

  void form(String mode) => navigate(recordId: id, mode: mode);
  void close() => navigate(recordId: action == null ? null : id);
  void saved(String? recordId) {
    if (!active) return;
    final refreshHere = profile != null || id == recordId;
    navigate(recordId: recordId);
    if (refreshHere) unawaited(refresh());
  }

  Future<List<Json>> _lookup(
    List<String> ids,
    Future<List<Json>> Function(List<String>) fetch,
  ) async {
    final result = <Json>[];
    for (int i = 0; i < ids.length; i += 70) {
      if (!active) break;
      result.addAll(await fetch(ids.skip(i).take(70).toList()));
    }
    return result;
  }

  @override
  Future<IncidentData> read(LevitTaskContext task) async {
    final api = work.client, selected = id;
    final records = selected == null
        ? await api.incidents.listAll({'schoolId': work.schoolId})
        : [await api.incidents.get(selected)];
    if (records.any(
      (r) =>
          r['schoolId'] != work.schoolId ||
          selected != null && r['id'] != selected,
    )) {
      throw ApiError(403, null);
    }
    final links = await _lookup(
      records.map((r) => r['id'] as String).toList(),
      (ids) => api.studentIncidentInvolvements.listAll({
        'incidentId': {r'$in': ids},
        if (profile != null) 'studentId': profile!.id,
      }),
    );
    final byIncident = <String, List<Json>>{};
    for (final l in links) {
      if (l['schoolId'] != null && l['schoolId'] != work.schoolId) {
        throw ApiError(403, null);
      }
      if (profile == null || l['studentId'] == profile!.id) {
        (byIncident[l['incidentId']] ??= []).add(l);
      }
    }
    final ids = links.map((l) => l['studentId'] as String).toSet().toList();
    final students = <String, Json>{};
    if (profile == null && ids.isNotEmpty && work.can('STUDENT_READ')) {
      final (people, enrollments) = await (
        _lookup(
          ids,
          (ids) => api.students.listAll({
            'id': {r'$in': ids},
          }),
        ),
        _lookup(
          ids,
          (ids) => api.enrollments.listAll({
            'studentId': {r'$in': ids},
            'academicYearId': work.yearId,
            'status': 'active',
          }),
        ),
      ).wait;
      final groups = {
        for (final row in enrollments)
          if (row['academicYearId'] == work.yearId &&
              (row['schoolId'] == null || row['schoolId'] == work.schoolId))
            row['studentId']: row['classGroupId'],
      };
      for (final p in people) {
        if (p['schoolId'] == work.schoolId && ids.contains(p['id'])) {
          students[p['id']] = {...p, 'classId': groups[p['id']]};
        }
      }
    }
    final sanctions = <Json>[];
    if (selected != null && active) {
      final result = await api.getIncidentSanctions({
        'incidentId': selected,
      }, abortTrigger: task.cancelled);
      final actions = {
        for (final a in rows(result['actions']))
          if (a['schoolId'] == null || a['schoolId'] == work.schoolId)
            a['id']: a['name'],
      };
      for (final s in rows(result['sanctions'])) {
        if ((s['schoolId'] == null || s['schoolId'] == work.schoolId) &&
            (s['incidentId'] == null || s['incidentId'] == selected)) {
          sanctions.add({
            ...s,
            'actionName': actions[s['disciplinaryActionId']],
          });
        }
      }
    }
    final scoped = <Json>[
      for (final r in records)
        if (profile == null ||
            byIncident[r['id']]?.any((l) => l['studentId'] == profile!.id) ==
                true)
          {
            ...r,
            'status': r['status'] ?? 'open',
            'participants': byIncident[r['id']] ?? <Json>[],
          },
    ];
    scoped.sort((a, b) => incidentDate(b).compareTo(incidentDate(a)));
    return (records: scoped, students: students, sanctions: sanctions);
  }

  Future<void> perform(String verb, Json row, String language) async {
    if (busy || !active || data?.records.contains(row) != true) return;
    final item = row['id'] as String;
    final key = '$verb-$item-$language';
    final request = _ids.putIfAbsent(key, newUuid);
    final original = uri;
    bool valid() => active && uri == original;
    _busy.value = true;
    _failed.value = false;
    try {
      switch (verb) {
        case 'takeover':
          if (id != item || !can('DISCIPLINE_VALIDATE') || resolved) return;
          await work.client.takeOverTeacherIncident({
            'requestId': request,
            'incidentId': item,
          });
        case 'delete':
          if (id != item || action != 'delete') return;
          await work.client.removeIncident({'incidentId': item});
        case 'pdf':
          if (profile == null || !profile!.can('DISCIPLINE_READ')) return;
          final result = await work.client.requestDocumentIssuance({
            'requestId': request,
            'templateKey': 'incident-report.v1',
            'studentId': profile!.id,
            'sourceId': item,
            'academicYearId': work.yearId,
            'locale': language,
          });
          if (!valid()) return;
          if (result['status'] == 'failed') throw ApiError(422, null);
          if ({'ready', 'preview'}.contains(result['status'])) {
            await DocumentDownload.save(
              session,
              work,
              result['id'],
              'incident',
              valid,
            );
          }
          if (valid()) _issued.value = item;
      }
      if (!valid()) return;
      _ids.remove(key);
      _busy.value = false;
      if (verb == 'delete') {
        saved(null);
      } else if (verb == 'takeover') {
        await refresh();
      }
    } catch (_) {
      if (valid()) _failed.value = true;
    } finally {
      if (current) _busy.value = false;
    }
  }
}

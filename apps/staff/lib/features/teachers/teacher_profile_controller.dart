import 'dart:async';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/profile/profile_controller.dart';
import 'package:edaya_staff/router/destination.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'teachers_controller.dart';
import 'teacher_form.dart';
import 'package:edaya_staff/router/staff_router.dart';

class TeacherProfileController extends ProfileController
    implements TeacherFormHost {
  TeacherProfileController(this.page, String id)
    : super(page, Destination.teachers, id);
  final TeachersController page;
  @override
  StaffRouter get formRouter => page.shell.router;
  bool get active =>
      current &&
      page.selected == id &&
      page.profileKind == kind &&
      work.can('STAFF_READ');
  bool get manage => active && page.manage;
  bool get admin =>
      active &&
      work
          .scopes('ACCESS_CONTROL_MANAGE')
          .whereType<SchoolGrantScope>()
          .isNotEmpty;
  bool get quickLogin =>
      admin && data?['subjectId'] != null && data?['isActive'] == true;
  bool get unsent => page.unsent == id;
  int? get assignments =>
      page.data?.records
          .where((row) => row['id'] == id)
          .firstOrNull?['assignments'] ??
      data?['assignmentCount'];
  @override
  Future<Json> read(LevitTaskContext task) async {
    final record = await super.read(task);
    task.throwIfCancelled();
    if (!active) throw ApiError(403, null);
    if (page.data?.records.any((r) => r['id'] == id) == true ||
        work.yearId == null) {
      return record;
    }
    try {
      final matches = await work.client.teacherAssignments.listAll({
        'teacherId': id,
        'academicYearId': work.yearId,
      });
      record['assignmentCount'] = matches
          .where(
            (r) => r['teacherId'] == id && r['academicYearId'] == work.yearId,
          )
          .length;
    } catch (_) {
      /* Keep the teacher identity available when the optional count cannot load. */
    }
    return record;
  }

  String get displayName => name(data ?? {});
  String get tab => page.shell.route.uri.pathSegments.last;
  List<String> get tabs => [
    'profile',
    if (work.yearId != null) ...[
      'assignments',
      if (work.can('STAFF_READ') || work.can('ACCESS_CONTROL_READ'))
        'availability',
      if (WorkspaceLink.evaluations.allows(work.can)) 'evaluations',
      if (work.can('FAMILY_FEEDBACK_CAMPAIGN_READ')) 'family-feedback',
      if (work.can('TIMETABLE_READ')) ...['timetable', 'documents'],
    ],
  ];
  @override
  bool get permitted => active && tabs.contains(tab);
  String? get action {
    final mode = page.shell.route.uri.queryParameters['modal'];
    if (!permitted) return null;
    return switch (mode) {
      'edit-profile' || 'delete' when manage => mode,
      'edit-annual-profile' || 'remove-annual-profile'
          when tab == 'profile' && admin && work.yearId != null =>
        mode,
      'add-unavailability' ||
      'edit-unavailability' ||
      'delete-unavailability' when tab == 'availability' && admin => mode,
      'form' || 'delete-assignment' when tab == 'assignments' && manage => mode,
      'generate-document' when tab == 'documents' => mode,
      'void-document' when tab == 'documents' && work.can('DOCUMENT_VOID') =>
        mode,
      _ => null,
    };
  }

  String? get target => page.shell.route.uri.queryParameters['modalTarget'];
  void openAction(String? mode, {String? target}) {
    if (!active) return;
    final path = page.shell.route.uri.path;
    final q = {...page.query.fields, 'modal': ?mode, 'modalTarget': ?target};
    final next = Uri(path: path, queryParameters: q.isEmpty ? null : q);
    if (mode == null) {
      page.shell.router.replaceQuery(next);
    } else {
      page.shell.router.open(next);
    }
  }

  void choose(String key) {
    if (!active || !tabs.contains(key) || tab == key) return;
    page.shell.router.open(
      page.query
          .address(id: id)
          .replace(pathSegments: ['', 'school', 'teachers', id, key]),
    );
  }

  @override
  void dismiss() => openAction(null);
  void close() => page.closeProfile();
  @override
  void saved() {
    if (!active) return;
    unawaited(page.invalidate());
    unawaited(refresh());
    if (action != null) dismiss();
  }

  Future<void> photoSaved(String path) async {
    if (!manage) return;
    await work.client.updateTeacherProfile({'teacherId': id, 'photoUrl': path});
    saved();
  }

  final _busy = LxVar(false);
  final _failed = LxVar(false);
  bool get busy => _busy.value;
  bool get failed => _failed.value;
  Future<void> toggleStatus() async {
    if (!manage || busy || data == null) return;
    _busy.value = true;
    _failed.value = false;
    try {
      await work.client.updateTeacherStatus({
        'teacherId': id,
        'isActive': data!['isActive'] != true,
      });
      saved();
    } catch (_) {
      if (active) _failed.value = true;
    } finally {
      if (active) _busy.value = false;
    }
  }
}

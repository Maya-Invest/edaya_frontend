import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'student_profile_controller.dart';

typedef AnnualProfile = ({Json? row, Map<String, String> statuses});

class AnnualProfileController extends ReadController<AnnualProfile> {
  AnnualProfileController(this.profile) : super(profile.session, profile.work);
  final StudentProfileController profile;
  final _status = LxVar<String?>(null, isSensitive: true);
  final _repeating = LxVar<bool?>(null, isSensitive: true);
  final _busy = LxVar(false), _failed = LxVar(false);
  bool get busy => _busy.value;
  bool get failed => _failed.value;
  String? get status => _status.value;
  bool? get repeating => _repeating.value;
  bool get canManage => profile.can('STUDENT_MANAGE') && current;
  bool get editing => canManage && profile.action == 'edit-annual-profile';
  bool get removing =>
      canManage &&
      profile.action == 'remove-annual-profile' &&
      data?.row != null;
  bool get dirty =>
      editing &&
      (status != data?.row?['placementStatusId'] ||
          repeating != data?.row?['isRepeating']);
  bool _done = false;
  @override
  bool get canLoad =>
      profile.enrollments && profile.can('STUDENT_READ') && work.yearId != null;
  @override
  void onInit() {
    super.onInit();
    final router = profile.directory.shell.router;
    own(
      router.guardExit((next) async {
        if (!current || _done || next == router.address) return true;
        if (busy) return false;
        if (!dirty) return true;
        final context = router
            .router
            .routerDelegate
            .navigatorKey
            .currentState
            ?.overlay
            ?.context;
        return context != null &&
            await confirmDiscard(context) &&
            current &&
            !busy;
      }),
    );
  }

  @override
  Future<AnnualProfile> read(LevitTaskContext task) async {
    final rows = profile.checked(
      await work.client.studentAcademicYearProfiles.listAll({
        'schoolId': work.schoolId,
        'studentId': profile.id,
        'academicYearId': work.yearId,
      }),
    );
    if (rows.any((r) => r['academicYearId'] != work.yearId) ||
        rows.length > 1) {
      throw ApiError(403, null);
    }
    final statuses = await work.client.placementStatuses.listAll({
      'schoolId': work.schoolId,
    });
    final row = rows.firstOrNull;
    task.throwIfCancelled();
    if (current && canLoad) {
      _status.value = row?['placementStatusId'];
      _repeating.value = row?['isRepeating'];
    }
    return (
      row: row,
      statuses: {
        for (final s in statuses)
          if (s['schoolId'] == work.schoolId)
            s['id'] as String: s['name'] as String,
      },
    );
  }

  void setStatus(String? id) {
    if (editing && !busy && (id == null || data!.statuses.containsKey(id))) {
      _status.value = id;
    }
  }

  void setRepeating(bool? value) {
    if (editing && !busy) _repeating.value = value;
  }

  void cancel() {
    if (!busy) profile.open(null);
  }

  Future<void> save() async {
    if (!current ||
        !canLoad ||
        !canManage ||
        busy ||
        data == null ||
        !editing && !removing) {
      return;
    }
    _busy.value = true;
    _failed.value = false;
    try {
      if (removing) {
        await work.client.removeStudentAcademicYearProfile({
          'id': data!.row!['id'],
        });
      } else {
        await work.client.upsertStudentAcademicYearProfile({
          'studentId': profile.id,
          'academicYearId': work.yearId,
          'placementStatusId': status,
          'isRepeating': repeating,
        });
      }
      if (!current || !canLoad) return;
      _done = true;
      profile.saved();
    } catch (_) {
      if (current) _failed.value = true;
    } finally {
      if (current) _busy.value = false;
    }
  }
}

class StudentParticipationController extends ReadController<Json> {
  StudentParticipationController(this.profile)
    : super(profile.session, profile.work);
  final StudentProfileController profile;
  @override
  bool get canLoad =>
      profile.enrollments &&
      profile.can('ENROLLMENT_READ') &&
      work.yearId != null;
  @override
  Future<Json> read(LevitTaskContext task) async {
    final result = await work.client.getStudentSubjectEnrollments({
      'studentId': profile.id,
      'academicYearId': work.yearId,
    }, abortTrigger: task.cancelled);
    if (result['studentId'] != profile.id ||
        result['schoolId'] != null && result['schoolId'] != work.schoolId) {
      throw ApiError(403, null);
    }
    return result;
  }

  Json? get placement => rows(data?['placements'] ?? [])
      .where(
        (p) =>
            p['academicYearId'] == work.yearId &&
            p['status'] == 'active' &&
            (p['endedAt'] == null ||
                DateTime.parse(p['endedAt']).isAfter(DateTime.now())),
      )
      .firstOrNull;
  bool get canEdit =>
      current &&
      canLoad &&
      placement != null &&
      work.forStudent(
        'ENROLLMENT_MANAGE',
        profile.id,
        placement!['classGroupId'],
      ) &&
      offerings.isNotEmpty;
  bool get editing =>
      canEdit &&
      profile.action == 'subject-selection' &&
      profile.target == placement?['classGroupId'];
  void edit() {
    if (canEdit) {
      profile.open('subject-selection', target: placement!['classGroupId']);
    }
  }

  List<Json> get offerings => rows(data?['offerings'] ?? [])
      .where(
        (r) =>
            r['classGroupId'] == placement?['classGroupId'] &&
            r['isOptional'] == true &&
            r['isOffered'] == true,
      )
      .toList();
  Json? choice(Json item) => rows(data!['enrollments'])
      .where(
        (e) =>
            e['studentClassEnrollmentId'] == placement?['id'] &&
            e['classSubjectId'] == item['id'] &&
            e['deletedAt'] == null,
      )
      .firstOrNull;
  String periods(Json participation) {
    final periods = {
      for (final p in rows(data!['periods'])) p['id']: p['name'],
    };
    return rows(
      participation['periods'],
    ).map((p) => periods[p['periodId']] ?? p['periodId']).join(', ');
  }
}

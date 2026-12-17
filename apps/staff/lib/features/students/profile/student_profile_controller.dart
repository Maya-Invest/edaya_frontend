import 'package:levit_flutter/levit_flutter.dart';
import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/directory/directory_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/common/profile/profile_controller.dart';
import 'package:edaya_staff/router/destination.dart';
import '../students_controller.dart';

class StudentProfileController extends ProfileController {
  StudentProfileController(DirectoryController directory, String id)
    : super(directory, Destination.students, id);
  bool get active =>
      current &&
      directory.selected == id &&
      directory.profileKind == kind &&
      directory.shell.route.allowed;
  bool can(String permission) =>
      active &&
      data != null &&
      work.forStudent(permission, id, data!['classId']);
  bool get enrollments =>
      directory.shell.router.address.path.endsWith('/enrollments');
  String get currentTab => directory.shell.router.address.pathSegments.last;
  bool get documents => currentTab == 'documents';
  bool get finances => currentTab == 'finances';
  bool get canReadFinances => can('PAYMENT_READ');
  bool get incidents => currentTab == 'incidents';
  bool get attendance => currentTab == 'attendance';
  bool get canReadAttendance =>
      active &&
      const [
        'ATTENDANCE_READ',
        'ATTENDANCE_RECORD',
        'ATTENDANCE_MANAGE',
      ].any(work.can);
  bool get grades => currentTab == 'grades';
  bool get canReadGrades => active && work.can('GRADE_READ');
  bool get editingDocument => const {
    'generate-document',
    'void-document',
    'annual-report-card',
  }.contains(action);
  String? get target => directory
      .shell
      .router
      .address
      .queryParameters['modalTarget']
      ?.split(':')
      .last;
  String? get action {
    final m = directory.shell.router.address.queryParameters['modal'];
    return switch (m) {
      'add-absence' when attendance && work.can('ATTENDANCE_RECORD') => m,
      'add-incident' when incidents && can('DISCIPLINE_CREATE') =>
        'add-incident',
      'generate-document' ||
      'void-document' ||
      'annual-report-card' when documents && can('STUDENT_READ') => m,
      'annual-report-card' || 'report-comments' || 'homeroom-comment'
          when currentTab == 'report-card' && can('REPORT_CARD_READ') =>
        m,
      'edit-profile' ||
      'correct-identifier' ||
      'change-status' ||
      'review-photo' when can('STUDENT_MANAGE') => m,
      'change-class' when can('ENROLLMENT_MANAGE') && can('ENROLLMENT_READ') =>
        m,
      'placement-history' when can('ENROLLMENT_READ') => m,
      'subject-selection'
          when enrollments &&
              can('ENROLLMENT_READ') &&
              can('ENROLLMENT_MANAGE') =>
        m,
      'edit-annual-profile' ||
      'remove-annual-profile' when enrollments && can('STUDENT_MANAGE') => m,
      'link-guardian' ||
      'guardian-relationship' when can('PARENT_MANAGE') && showContacts => m,
      'edit-health'
          when can('STUDENT_HEALTH_READ') && can('STUDENT_HEALTH_UPDATE') =>
        m,
      'note' || 'edit-note'
          when can('STUDENT_NOTE_MANAGE') && can('STUDENT_NOTE_READ') =>
        m,
      _ => null,
    };
  }

  bool get editingAnnual =>
      action == 'edit-annual-profile' || action == 'remove-annual-profile';

  void open(String? mode, {String? target}) {
    if (!active) return;
    final router = directory.shell.router;
    final params = {...router.address.queryParameters}
      ..remove('modal')
      ..remove('modalTarget');
    if (mode != null) params['modal'] = mode;
    if (target != null) params['modalTarget'] = target;
    final next = Uri(
      path: router.address.path,
      queryParameters: params.isEmpty ? null : params,
    );
    if (mode == null) {
      router.replaceQuery(next);
    } else {
      router.open(next);
    }
  }

  void close() {
    if (action != null) {
      open(null);
    } else {
      directory.closeProfile();
    }
  }

  void tab(String name) {
    if (name == 'finances' && !canReadFinances) return;
    if (!active ||
        !{
          'profile',
          'enrollments',
          'documents',
          'finances',
          'incidents',
          'attendance',
          'grades',
          'report-card',
        }.contains(name)) {
      return;
    }
    final uri = directory.query.address(id: id);
    directory.shell.router.open(
      uri.replace(
        pathSegments: [
          ...uri.pathSegments.take(uri.pathSegments.length - 1),
          name,
        ],
      ),
    );
  }

  void saved({bool moved = false}) {
    if (!active) return;
    if (moved && directory.classId != null) {
      // This pupil no longer belongs to the open class. Keep the teacher's
      // current filters and return to the freshly loaded roster.
      (directory as StudentsController).select(false);
      directory.closeProfile();
    } else {
      open(null);
      unawaited(refresh());
    }
    unawaited(directory.invalidate());
    unawaited(scope?.findOrNull<ShellDataController>()?.refreshClasses());
  }

  Future<void> photoSaved(String path) async {
    if (!can('STUDENT_MANAGE')) throw ApiError(403, null);
    final url = Uri.parse(path);
    await work.client.publishStudentPhoto({
      'requestId': newUuid(),
      'studentId': id,
      'attachmentId': url.pathSegments[2],
    });
    if (active) saved();
  }

  @override
  Future<Json> read(LevitTaskContext task) async {
    final group = directory.classId;
    if (group != null && !work.forStudent('STUDENT_READ', id, group)) {
      throw ApiError(403, null);
    }
    final response = await work.client.getStudentProfile({
      'studentId': id,
      if (group != null)
        'classScope': {
          'classGroupId': group,
          'periodId': (directory as StudentsController).periodId ?? '',
        },
    }, abortTrigger: task.cancelled);
    final Json? p = response['profile'];
    if (p == null) throw ApiError(404, null);
    final Json student = p['student'];
    if (student['schoolId'] != work.schoolId ||
        group != null && p['classId'] != group ||
        student['id'] != id ||
        !work.forStudent('STUDENT_READ', id, p['classId'])) {
      throw ApiError(403, null);
    }
    return {
      ...student,
      'classId': p['classId'],
      'enrollmentId': p['enrollmentId'],
    };
  }

  Future<List<Json>> history() async {
    if (!can('ENROLLMENT_READ')) throw ApiError(403, null);
    final result = await work.client.getStudentPlacementHistory({
      'studentId': id,
    });
    final classes = {
      for (final c in rows(result['classes']))
        if (c['schoolId'] == null || c['schoolId'] == work.schoolId)
          c['id']: c['name'],
    };
    final years = {
      for (final y in rows(work.catalog['years']))
        if (y['schoolId'] == work.schoolId) y['id']: y['name'],
    };
    return [
      for (final entry in checked(result['enrollments']))
        {
          ...entry,
          'className':
              classes[entry['classGroupId']] ??
              directory.classes[entry['classGroupId']],
          'yearName': years[entry['academicYearId']],
        },
    ]..sort((a, b) => '${b['createdAt']}'.compareTo('${a['createdAt']}'));
  }

  List<Json> checked(Object? source) {
    final list = rows(source);
    if (list.any(
      (v) =>
          v['studentId'] != id ||
          v['schoolId'] != null && v['schoolId'] != work.schoolId,
    )) {
      throw ApiError(403, null);
    }
    return list;
  }
}

enum StudentSection { health, notes, photo, history }

class StudentSectionController extends ReadController<List<Json>> {
  StudentSectionController(this.profile, this.section)
    : super(profile.session, profile.work);
  final StudentProfileController profile;
  final StudentSection section;
  @override
  bool get canLoad => profile.can(switch (section) {
    StudentSection.health => 'STUDENT_HEALTH_READ',
    StudentSection.notes => 'STUDENT_NOTE_READ',
    StudentSection.photo => 'STUDENT_MANAGE',
    StudentSection.history => 'ENROLLMENT_READ',
  });
  @override
  Future<List<Json>> read(LevitTaskContext task) async {
    final api = work.client;
    final query = {'studentId': profile.id, 'schoolId': work.schoolId};
    switch (section) {
      case StudentSection.health:
        return profile.checked(await api.studentHealthProfiles.listAll(query));
      case StudentSection.notes:
        final result = await api.getStudentNotesWithAuthors({
          'studentId': profile.id,
          'includeAuthors': work.can('STAFF_READ') && work.yearId != null,
        }, abortTrigger: task.cancelled);
        final authors = {
          for (final a in rows(result['authors'] ?? []))
            if (a['schoolId'] == work.schoolId) a['id']: name(a),
        };
        return [
          for (final note in profile.checked(result['notes']))
            {...note, 'authorName': authors[note['authorId']]},
        ]..sort((a, b) => '${b['createdAt']}'.compareTo('${a['createdAt']}'));
      case StudentSection.photo:
        return profile
            .checked(
              await api.studentPhotoSubmissions.listAll({
                ...query,
                'status': 'pending',
              }),
            )
            .where((row) => row['status'] == 'pending')
            .toList();
      case StudentSection.history:
        return profile.history();
    }
  }
}

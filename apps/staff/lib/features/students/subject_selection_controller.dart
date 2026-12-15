import 'dart:async';
import 'dart:convert';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_today.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'students_controller.dart';
import 'profile/student_profile_controller.dart';

typedef Participation = ({
  List<Json> students,
  List<Json> offerings,
  List<Json> periods,
});

enum SubjectIssue { denied, stale, failed }

class SubjectChoice {
  const SubjectChoice(this.scope, [this.periods = const {}]);
  factory SubjectChoice.from(Json? row) => row == null
      ? const SubjectChoice('none')
      : row['scope'] == 'periods'
      ? SubjectChoice(
          'periods',
          rows(row['periods']).map((p) => p['periodId'] as String).toSet(),
        )
      : const SubjectChoice('annual');
  final String scope;
  final Set<String> periods;
  Json get json => {
    'scope': scope,
    if (scope == 'periods') 'periodIds': periods.toList()..sort(),
  };
  bool same(SubjectChoice other) =>
      scope == other.scope &&
      periods.length == other.periods.length &&
      periods.containsAll(other.periods);
  SubjectChoice preserve(SubjectChoice previous, Set<String> completed) {
    if (scope != 'periods') return this;
    final allowed = periods.difference(completed)
      ..addAll(previous.periods.intersection(completed));
    return allowed.isEmpty
        ? const SubjectChoice('none')
        : SubjectChoice('periods', allowed);
  }
}

abstract interface class ClassSubjectSelection {
  AppShellController get shell;
  String get classId;
  String get subjectId;
  String get className;
  bool get editing;
  List<Json> get selectedStudents;
  void dismiss();
  void saved();
}

class SubjectSelectionController extends ReadController<Participation> {
  SubjectSelectionController(StudentsController directory, {this.profile})
    : _directory = directory,
      roster = null,
      shell = directory.shell,
      super(directory.session, directory.work);
  SubjectSelectionController.forRoster(ClassSubjectSelection source)
    : _directory = null,
      profile = null,
      roster = source,
      shell = source.shell,
      super(source.shell.session, source.shell.work);
  final StudentsController? _directory;
  final ClassSubjectSelection? roster;
  final AppShellController shell;
  StudentsController get directory => _directory!;
  final StudentProfileController? profile;
  late final students =
      roster?.selectedStudents ??
      (profile == null
          ? directory.selectedStudents
          : [
              <String, dynamic>{...profile!.data!},
            ]);
  late final classId =
      roster?.classId ?? shell.router.address.queryParameters['modalTarget'];
  String? get className => roster?.className ?? directory.classes[classId];
  @override
  bool get canLoad =>
      classId != null &&
      students.isNotEmpty &&
      (roster != null
          ? roster!.editing
          : profile == null
          ? directory.subjectSelection && directory.selectedClass == classId
          : profile!.action == 'subject-selection' &&
                profile!.enrollments &&
                work.forStudent('ENROLLMENT_MANAGE', profile!.id, classId)) &&
      work.yearId != null;
  final _drafts = LxVar(<String, SubjectChoice>{}, isSensitive: true);
  final _issue = LxVar<SubjectIssue?>(null);
  final _saving = LxVar(false);
  bool get saving => _saving.value;
  SubjectIssue? get issue => _issue.value;
  String? _snapshot, _request;
  bool _done = false;
  bool get active => current && canLoad;
  SubjectChoice? draft(String id) => _drafts.value[id];
  Set<String> get completed {
    final today = schoolToday(work);
    return {
      for (final row in data!.periods)
        if ((row['endDate'] as String).split('T').first.compareTo(today) < 0)
          row['id'] as String,
    };
  }

  @override
  void onInit() {
    super.onInit();
    own(
      shell.router.guardExit((next) async {
        if (_done || !active || next == shell.router.address) {
          return true;
        }
        if (saving) return false;
        if (_drafts.value.isEmpty) return true;
        final context = shell
            .router
            .router
            .routerDelegate
            .navigatorKey
            .currentState
            ?.overlay
            ?.context;
        return context != null &&
            await confirmDiscard(context) &&
            active &&
            !saving;
      }),
    );
  }

  @override
  Future<Participation> read(LevitTaskContext task) async {
    schoolToday(work);
    final pages = <Json>[];
    for (var i = 0; i < students.length; i += 4) {
      if (!active) throw ApiError(403, null);
      pages.addAll(
        await Future.wait(
          students.skip(i).take(4).map((student) async {
            final row = await work.client.getStudentSubjectEnrollments({
              'studentId': student['id'],
              'academicYearId': work.yearId,
            }, abortTrigger: task.cancelled);
            if (profile != null) {
              final placements = rows(row['placements']).where(
                (p) =>
                    p['classGroupId'] == classId &&
                    p['academicYearId'] == work.yearId &&
                    p['status'] == 'active',
              );
              if (placements.length != 1) {
                throw const FormatException('Student placement changed');
              }
              student['enrollmentId'] = placements.single['id'];
            }
            if (row['studentId'] != student['id'] ||
                row['schoolId'] != null && row['schoolId'] != work.schoolId ||
                !hasPlacement(row, student['enrollmentId'])) {
              throw const FormatException('Student placement changed');
            }
            return row;
          }),
        ),
      );
    }
    final offerings = rows(pages.first['offerings'])
        .where(
          (row) =>
              row['classGroupId'] == classId &&
              (roster == null || row['id'] == roster!.subjectId) &&
              row['isOptional'] == true &&
              row['isOffered'] == true,
        )
        .toList();
    for (final subject in offerings) {
      if (pages.any(
        (row) => !rows(row['offerings']).any(
          (s) =>
              s['id'] == subject['id'] &&
              s['classGroupId'] == classId &&
              s['isOptional'] == true &&
              s['isOffered'] == true &&
              s['participationRevision'] == subject['participationRevision'],
        ),
      )) {
        throw const FormatException('Inconsistent subject offerings');
      }
    }
    final periods =
        rows(
            pages.first['periods'],
          ).where((row) => row['academicYearId'] == work.yearId).toList()
          ..sort((a, b) => a['startDate'].compareTo(b['startDate']));
    return (students: pages, offerings: offerings, periods: periods);
  }

  bool hasPlacement(Json row, String enrollment) =>
      rows(row['placements'])
          .where(
            (r) =>
                r['id'] == enrollment &&
                r['academicYearId'] == work.yearId &&
                r['classGroupId'] == classId &&
                r['status'] == 'active' &&
                (r['endedAt'] == null ||
                    DateTime.parse(r['endedAt']).isAfter(DateTime.now())),
          )
          .length ==
      1;
  SubjectChoice _prior(int index, String id) => SubjectChoice.from(
    rows(data!.students[index]['enrollments'])
        .where(
          (e) =>
              e['studentClassEnrollmentId'] ==
                  students[index]['enrollmentId'] &&
              e['classSubjectId'] == id &&
              e['deletedAt'] == null,
        )
        .firstOrNull,
  );
  SubjectChoice? common(String id) {
    final first = _prior(0, id);
    for (var i = 1; i < students.length; i++) {
      if (!first.same(_prior(i, id))) return null;
    }
    return first;
  }

  void choose(String id, SubjectChoice? choice) {
    if (!active ||
        saving ||
        data == null ||
        !data!.offerings.any((s) => s['id'] == id)) {
      return;
    }
    final next = {..._drafts.value}..remove(id);
    if (choice != null) next[id] = choice;
    _drafts.value = next;
  }

  void togglePeriod(String id, String period) {
    if (completed.contains(period)) return;
    final ids = <String>{...?draft(id)?.periods};
    if (!ids.remove(period)) ids.add(period);
    choose(
      id,
      ids.isEmpty ? const SubjectChoice('none') : SubjectChoice('periods', ids),
    );
  }

  List<Json> get operations {
    final source = data;
    if (source == null || !active) return [];
    final closed = completed;
    final operations = <Json>[];
    for (final (i, student) in students.indexed) {
      if (!hasPlacement(source.students[i], student['enrollmentId'])) return [];
      for (final entry in _drafts.value.entries) {
        final prior = _prior(i, entry.key);
        final choice = entry.value.preserve(prior, closed);
        if (!choice.same(prior)) {
          operations.add({
            'studentClassEnrollmentId': student['enrollmentId'],
            'classSubjectId': entry.key,
            'selection': choice.json,
          });
        }
      }
    }
    return operations;
  }

  bool get ready =>
      active &&
      !saving &&
      operations.isNotEmpty &&
      operations.length <= 500 &&
      issue != SubjectIssue.stale;
  void close() {
    if (saving) return;
    if (roster != null) {
      roster!.dismiss();
    } else if (profile != null) {
      profile!.open(null);
    } else {
      directory.dismiss();
    }
  }

  void reload() {
    if (!saving && active) {
      _drafts.value = {};
      _issue.value = null;
      _snapshot = null;
      unawaited(refresh());
    }
  }

  Future<void> save() async {
    if (!ready) return;
    final changes = operations;
    final ids = changes.map((op) => op['classSubjectId']).toSet();
    final Json command = {
      'operations': changes,
      'expectedRevisions': {
        for (final o in data!.offerings)
          if (ids.contains(o['id']))
            o['id'] as String: o['participationRevision'],
      },
    };
    final snapshot = jsonEncode(command);
    if (snapshot != _snapshot) {
      _request = newUuid();
      _snapshot = snapshot;
    }
    _saving.value = true;
    _issue.value = null;
    await runJoin<void>('participation', (task) async {
      try {
        await work.client.manageStudentSubjectEnrollments({
          ...command,
          'requestId': _request,
        });
        if (!active || task.isCancelled) return;
        _done = true;
        if (roster != null) {
          roster!.saved();
        } else if (profile != null) {
          profile!.saved();
        } else {
          directory.changedSubjects();
        }
      } catch (error) {
        if (!active || task.isCancelled) return;
        _issue.value = switch (error) {
          ApiError(status: 401 || 403) => SubjectIssue.denied,
          ApiError(status: 409) ||
          ApiError(
            body: {'code': 'SUBJECT_PARTICIPATION_REVISION_CONFLICT'},
          ) => SubjectIssue.stale,
          _ => SubjectIssue.failed,
        };
        if (error is ApiError && error.status == 401) {
          unawaited(session.restore());
        }
      } finally {
        if (current) _saving.value = false;
      }
    }, metadata: privateTask);
  }
}

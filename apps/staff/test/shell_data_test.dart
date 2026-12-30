import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/features/students/students_controller.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:flutter/widgets.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/testing.dart';

class _Session extends StaffSession {
  _Session(Workspace active)
    : _active = LxVar<Workspace?>(active),
      super(AuthClient(baseUrl: 'http://127.0.0.1:14984'));
  final LxVar<Workspace?> _active;
  @override
  Workspace? get work => _active.value;
  void leave() => _active.value = null;
}

class _Fixture implements Transport {
  final scope = LevitTestScope();
  final grants = <ActionGrant>[];
  late final _Session session;
  late final ShellDataController data;
  int messages = 0, profiles = 0, requests = 0, total = 4, students = 30;
  String groupSchool = 'school', countSchool = 'school', actor = 'staff';
  bool offline = false, aborted = false;
  Completer<void>? slow;

  void grant(String permission) => grants.add(
    ActionGrant(
      permission: permission,
      scopes: const [SchoolGrantScope()],
      source: GrantSource.owner,
    ),
  );
  void open({String? messages}) {
    for (final permission in [
      'WORKSPACE_ACCESS',
      'STUDENT_READ',
      'ENROLLMENT_READ',
      'CLASS_READ',
      'STAFF_READ',
      ?messages,
    ]) {
      grant(permission);
    }
    final member = Membership({
      'actorId': 'staff',
      'schoolId': 'school',
      'schoolName': 'Synthetic',
    });
    final work = Workspace(
      member,
      {},
      {'id': 'year'},
      EffectiveGrantsResponse(
        kind: 'staff',
        actorId: 'staff',
        schoolId: 'school',
        assuranceLevel: 'basic',
        grants: grants,
      ),
      SchoolClient(this),
      const AuthUser(id: 'synthetic', email: 'synthetic@example.test'),
      [member],
    );
    session = scope.put(() => _Session(work));
    data = scope.put(() => ShellDataController(session, work));
  }

  @override
  Future<T> request<T>(
    String method,
    String path, {
    TransportRequestOptions? options,
  }) async {
    switch (path) {
      case '/core/queries/get-academic-context':
        expectSync(options?.body, {'schoolId': 'school'});
        return <String, dynamic>{
              'school': {'id': groupSchool},
              'years': [
                {
                  'id': 'year',
                  'name': 'New title',
                  'schoolId': 'school',
                  'startDate': '2026-09-01',
                },
              ],
              'periods': [
                {'id': 'p', 'academicYearId': 'year', 'schoolId': 'school'},
              ],
            }
            as T;
      case '/core/directory/students':
        return <String, dynamic>{'rows': [], 'total': 0} as T;
      case '/core/queries/get-staff-shell-supplement':
        requests++;
        expectSync(method, 'POST');
        expectSync(options?.body, {'schoolId': 'school'});
        await slow?.future;
        return <String, dynamic>{
              'classes': [
                for (final year in ['year', 'other'])
                  {
                    'id': 'class-$year',
                    'academicYearId': year,
                    'schoolId': groupSchool,
                    'name': 'Grade 1',
                    'attendanceMode': 'daily',
                  },
              ],
              'counts': {
                'schoolId': countSchool,
                'studentCount': students,
                'guardianCount': 5,
                'teacherCount': 3,
                'staffCount': 10,
                'activeEnrollmentCountsByClass': {
                  'class-year': 7,
                  'class-other': 42,
                },
              },
            }
            as T;
      case '/core/entities/staff-members/staff':
        profiles++;
        expectSync(method, 'GET');
        await slow?.future;
        return <String, dynamic>{
              'id': actor,
              'schoolId': 'school',
              'isActive': true,
              'accountKind': 'human',
              'firstName': 'Ada',
              'subjectId': 'owner',
            }
            as T;
      case '/core/inbox/unresolved-count':
        messages++;
        expectSync(method, 'GET');
        if (slow != null) {
          unawaited(
            options!.abortTrigger!.then((_) {
              aborted = true;
            }),
          );
          await slow!.future;
        }
        if (offline) throw ApiError(503, null);
        return <String, dynamic>{'count': total} as T;
      default:
        throw StateError('Unexpected shell path $path');
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();
  testWidgets('refresh updates the active year and refuses foreign data', (
    tester,
  ) async {
    final f = _Fixture()..open();
    await tester.pump();
    await f.data.refreshAcademicContext();
    expect(f.data.yearLabel, 'New title');
    expect(f.data.work.year?['name'], 'New title');
    expect(f.data.work.periods.single['id'], 'p');
    f.groupSchool = 'another';
    await expectLater(f.data.refreshAcademicContext(), throwsA(anything));
    expect(f.data.yearLabel, 'New title');
    await f.scope.dispose();
  });
  testWidgets(
    'student filters share the shell data only for the active workspace',
    (tester) async {
      final f = _Fixture()..open();
      final router = f.scope.put(
        () => StaffRouter(f.session, const SizedBox(), '/school/students'),
      );
      final shell = f.scope.put(
        () => AppShellController(f.session, router, f.data.work),
      );
      final students = f.scope.put(() => StudentsController(shell));
      await tester.pump();
      expect(students.classes, {'class-year': 'Grade 1'});
      expect(f.requests, 1);
      f.session.leave();
      await tester.pump();
      expect(students.classes, isEmpty);
      await f.scope.dispose();
    },
  );

  testWidgets(
    'workspace data filters by active year, grant and school, retry recovers',
    (tester) async {
      final f = _Fixture()..open();
      await tester.pump();
      final c = f.data;
      expect(c.loading, isFalse);
      expect(c.failed, isFalse);
      expect(c.classNames, {'class-year': 'Grade 1'});
      expect(c.profile?['firstName'], 'Ada');
      expect(c.badge(WorkspaceLink.students), 30);
      expect(c.badge(WorkspaceLink.guardians), isNull);
      expect(c.badge(WorkspaceLink.staff), 10);
      expect(c.badge(WorkspaceLink.teachers), 3);
      expect(c.unresolvedCount, isNull);
      expect(f.messages, 0);
      f.actor = 'wrong';
      await c.refreshProfile();
      expect(c.profile, isNull);
      expect(f.requests, 1);
      f.groupSchool = 'wrong';
      f.actor = 'staff';
      await c.refresh();
      expect(c.failed, isTrue);
      expect(c.classNames, isEmpty);
      expect(c.badge(WorkspaceLink.students), isNull);
      expect(c.profile?['id'], 'staff');
      f.groupSchool = 'school';
      f.countSchool = 'wrong';
      await c.refresh();
      expect(c.failed, isTrue);
      f.countSchool = 'school';
      f.students = 0;
      await c.refresh();
      expect(c.failed, isFalse);
      expect(c.badge(WorkspaceLink.students), 7);
      expect(f.messages, 0);
      await f.scope.dispose();
    },
  );

  testWidgets(
    'inbox backoff, visibility and loss of oversight cancel polling',
    (tester) async {
      final f = _Fixture()..open(messages: 'TEACHER_MESSAGES_REVIEW');
      final c = f.data;
      Future<void> tick(int seconds) => tester.pump(Duration(seconds: seconds));
      await tick(0);
      expect(c.badge(WorkspaceLink.schoolMessages), 4);
      expect(f.messages, 1);
      await tick(15);
      expect(f.messages, 2);
      await tick(29);
      expect(f.messages, 2);
      await tick(1);
      expect(f.messages, 3);
      await tick(59);
      expect(f.messages, 3);
      f.total = 5;
      await tick(1);
      expect(f.messages, 4);
      expect(c.unresolvedCount, 5);
      c.onAppHidden();
      await tick(100);
      expect(f.messages, 4);
      f.offline = true;
      c.onAppResumed();
      await tick(0);
      expect(f.messages, 5);
      expect(c.unresolvedCount, isNull);
      expect(c.failed, isFalse);
      f.offline = false;
      await tick(15);
      expect(f.messages, 6);
      expect(c.unresolvedCount, 5);
      f.grants.removeWhere(
        (grant) => grant.permission == 'TEACHER_MESSAGES_REVIEW',
      );
      c.grantsChanged();
      await tick(0);
      await tick(90);
      expect(c.unresolvedCount, isNull);
      expect(f.messages, 6);
      await f.scope.dispose();
    },
  );

  testWidgets(
    'in-flight responses cannot cross workspace or visibility changes',
    (tester) async {
      final f = _Fixture()
        ..slow = Completer<void>()
        ..open(messages: 'SCHOOL_MESSAGES_READ');
      await tester.pump();
      expect(f.messages, 1);
      f.data.onAppHidden();
      f.session.leave();
      await tester.pump();
      expect(f.aborted, isTrue);
      f.slow!.complete();
      await tester.pump();
      expect(f.data.profile, isNull);
      expect(f.data.classNames, isEmpty);
      expect(f.data.unresolvedCount, isNull);
      expect(f.data.badge(WorkspaceLink.students), isNull);
      f.data.onAppResumed();
      await tester.pump(const Duration(minutes: 1));
      expect(f.messages, 1);
      await f.scope.dispose();
    },
  );
}

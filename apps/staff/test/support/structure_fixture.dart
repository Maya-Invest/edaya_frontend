import 'dart:async';
import 'package:edaya_staff/features/grade_levels/grade_level_links.dart';
import 'package:edaya_staff/features/grade_levels/grade_levels_page.dart';
import 'package:edaya_staff/features/grade_levels/grade_levels_controller.dart';
import 'package:edaya_staff/features/grade_levels/grade_level_editor_controller.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_shared/passwordless.dart' show AppLocalizations;
import 'package:edaya_web_design/edaya.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/material.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';

class StructureSession extends StaffSession {
  StructureSession(this.active)
    : super(AuthClient(baseUrl: 'http://127.0.0.1:14983'));
  Workspace? active;
  final _state = LxVar(Admission.ready);
  @override
  LxReadable<Admission> get admission => _state.asReadable;
  @override
  Workspace? get work => active;
  @override
  AuthUser? get account => active?.account;
}

class StructureFixture implements Transport {
  StructureFixture({
    this.grants = const ["SCHOOL_CONFIGURE", "REPORT_CARD_CONFIGURE"],
  });
  final List<String> grants;
  final lifecycle = LevitScopeLifecycleController();
  final writes = <Json>[];
  final paths = <String>[];
  final rows = <Json>[fakeLevel()];
  final groups = <Json>[];
  final teachers = <Json>[];
  final homerooms = <Json>[];
  bool failAssignment = false;
  final staff = <Json>[];
  final scales = <Json>[_scale()];
  Json year = {
    'id': 'year',
    'status': 'published',
    'name': 'Active',
    'startDate': '2020-01-01T00:00:00.000Z',
    'endDate': '2199-12-31T00:00:00.000Z',
  };
  bool failGrading = false;
  int? error;
  String? errorCode;
  Completer<void>? slow;
  late final StructureSession session;
  late final StaffRouter router;
  late final GradeLevelsController page;
  String path = detailsPath;

  Workspace work({String school = 'one', bool narrow = false}) {
    final member = Membership({
      'schoolId': school,
      'actorId': 'a',
      'schoolName': 'Fixture',
    });
    return Workspace(
      member,
      {},
      year,
      EffectiveGrantsResponse(
        kind: 'staff',
        actorId: 'a',
        schoolId: school,
        assuranceLevel: 'basic',
        grants: [
          for (final grant in ['WORKSPACE_ACCESS', ...grants])
            ActionGrant(
              permission: grant,
              scopes: narrow && grant != 'WORKSPACE_ACCESS'
                  ? const [ClassGroupGrantScope(classGroupId: 'class')]
                  : const [SchoolGrantScope()],
              source: GrantSource.owner,
            ),
        ],
      ),
      SchoolClient(this),
      const AuthUser(id: 'u', email: 'staff@example.test'),
      [member],
    );
  }

  @override
  Future<T> request<T>(
    String method,
    String path, {
    TransportRequestOptions? options,
  }) async {
    paths.add(path);
    if (method == 'GET') {
      return rows.singleWhere((r) => r['id'] == path.split('/').last) as T;
    }
    final body = options!.body as Json;
    if (path.endsWith('/list')) {
      if (path.contains('/teacher-assignments/')) {
        expectSync(body['academicYearId'], 'year');
        return homerooms as T;
      }
      expectSync(body['schoolId'], 'one');
      if (path.contains('/grade-scales/')) return scales as T;
      if (path.contains('/class-groups/')) return groups as T;
      if (path.contains('/teachers/')) return teachers as T;
      if (path.contains('/staff-members/')) return staff as T;
      return rows as T;
    }
    writes.add(body);
    await slow?.future;
    if (error != null) throw ApiError(error!, {'code': errorCode});
    if (path.endsWith('/create-class-group')) {
      groups.add(body);
    } else if (path.endsWith('/update-class-group-configuration')) {
      groups.singleWhere((g) => g['id'] == body['classGroupId']).addAll(body);
    } else if (path.endsWith('/remove-teacher-assignment')) {
      homerooms.removeWhere((r) => r['id'] == body['teacherAssignmentId']);
    } else if (path.endsWith('/assign-teacher')) {
      if (failAssignment) throw ApiError(500, {});
      homerooms.add(body);
    } else if (path.endsWith('configure-grade-level')) {
      rows.removeWhere((r) => r['id'] == body['id']);
      rows.add(body);
    } else if (path.endsWith('/delete')) {
      rows.removeWhere((r) => r['id'] == body['id']);
    } else if (path.endsWith('/configure-grading') && failGrading) {
      throw ApiError(502, {});
    }
    return <String, dynamic>{} as T;
  }

  Future<void> mount(
    WidgetTester tester, {
    Widget body = const GradeLevelsPage(),
    String query = '',
    bool narrow = false,
  }) async {
    if (narrow) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 800);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    }
    await tester.pumpWidget(
      LScope(
        lifecycle: lifecycle,
        configure: (scope) {
          session = scope.put(() => StructureSession(work()));
          router = scope.put(
            () => StaffRouter(session, Scaffold(body: body), path + query),
          );
          scope.put(() => AppShellController(session, router, session.work!));
        },
        child: Builder(
          builder: (_) => MaterialApp.router(
            routerConfig: router.router,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('en'),
            theme: edayaWebTheme(dark: narrow),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    page = tester
        .element(find.byType(Scrollable).first)
        .levit
        .find<GradeLevelsController>();
  }

  GradeLevelEditorController editor(WidgetTester tester) => tester
      .element(find.byType(FilledButton).last)
      .levit
      .find<GradeLevelEditorController>();
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await closeScopeLifecycleInTest(
      lifecycle,
      pump: tester.pump,
      runAsync: tester.runAsync,
    );
    expect(page.isClosed, isTrue);
  }
}

Json _scale() => {
  'id': 'scale',
  'schoolId': 'one',
  'name': 'Scale',
  'revision': 7,
  'minScore': 0,
  'maxScore': 20,
  'intervalConvention': 'continuous',
  'ranges': [
    {
      'id': 'low',
      'letter': 'D',
      'interpretation': 'Developing',
      'minScore': 0,
      'maxScore': 20,
    },
  ],
};
Json fakeLevel() => {
  'id': 'level',
  'schoolId': 'one',
  'name': 'Sixth',
  'shortName': '6th',
  'order': 1,
  'cycle': 'Middle',
};
Json fakePolicy(String status, int revision) => {
  'academicYearId': 'year',
  'revision': revision,
  'status': status,
  'scale': _scale(),
};

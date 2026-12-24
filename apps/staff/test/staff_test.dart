import 'dart:async';
import 'dart:convert';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_staff/app_shell/staff_app.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/common/directory/directory_controller.dart';
import 'package:edaya_staff/features/students/students_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:edaya_staff/router/destination.dart';
import 'package:edaya_staff/router/directory_query.dart';
import 'package:edaya_staff/services/rust_api.dart';
import 'package:edaya_staff/common/directory/directory_page.dart';
import 'package:edaya_staff/common/directory/grid_controller.dart';
import 'package:edaya_staff/common/profile/profile_controller.dart';
import 'package:edaya_staff/common/profile/contacts_controller.dart';
import 'package:edaya_staff/app_shell/widgets/school_picker_controller.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'support/feature_fields.dart';

class Fixture {
  final extraGrants = <String>[];
  final responses = <String, Future<Object> Function(http.Request)>{};
  bool completed = true;
  String expectedYear = 'y';
  bool sessionFailed = false;
  bool tokenExpired = false;
  int step = 4;
  String role = 'staff';
  String grantSource = 'owner';
  String actor = 'a';
  bool restricted = false;
  int directoryReads = 0;
  Future<Json> Function(Map<String, String>)? directory;
  Completer<void>? pending;
  final List<String> paths = [];
  AuthClient auth() => AuthClient(
    baseUrl: 'http://127.0.0.1:14986',
    client: MockClient((request) async {
      final path = request.url.path;
      paths.add(path);
      http.Response ok(Object data) => http.Response.bytes(
        utf8.encode(jsonEncode(data)),
        200,
        headers: {'content-type': 'application/json'},
      );
      const child = {
        'id': 's',
        'firstName': 'Aya',
        'lastName': 'Bamba',
        'schoolId': 'one',
        'identifier': 'ID-58',
        'status': 'active',
      };
      const adult = {
        'id': 'g',
        'firstName': 'Awa',
        'lastName': 'Bamba',
        'schoolId': 'one',
        'identifier': 'ID-92',
      };
      if (path.startsWith('/core/') && !path.endsWith('/profiles')) {
        expectSync(request.headers['X-Actor-Kind'], 'staff');
        expectSync(request.headers['X-School-Id'], 'one');
        expectSync(request.headers['X-Actor-Id'], 'a');
        // Standalone Support is available without a selected year.
        if (!path.endsWith('academic-context') &&
            !path.startsWith('/core/school-administration/support/')) {
          expectSync(request.headers['X-Academic-Year-Id'], expectedYear);
        }
      }
      final respond = responses[path];
      if (respond != null) return ok(await respond(request));
      switch (path) {
        case '/auth/edaya/session':
          if (sessionFailed) return http.Response('{}', 503);
          return ok({
            'session': {'id': 'm', 'userId': 'u'},
            'user': {'id': 'u', 'email': 'synthetic@example.test'},
          });
        case '/auth/edaya/access-token':
          if (tokenExpired) {
            return http.Response('{"code":"reauthentication_required"}', 401);
          }
          return ok({
            'accessToken': 'test.access.fixture',
            'tokenType': 'Bearer',
            'expiresAt': DateTime.now()
                .add(const Duration(hours: 1))
                .toUtc()
                .toIso8601String(),
          });
        case '/core/authorization/profiles':
          return ok({
            'profiles': [
              {
                'kind': role,
                'actorId': 'a',
                'schoolId': 'one',
                'schoolName': 'École A',
              },
            ],
          });
        case '/core/queries/get-academic-context':
          return ok({
            'school': {'id': 'one'},
            'periods': [],
            'years': [
              {
                'id': 'y',
                'schoolId': 'one',
                'name': '2026',
                'startDate': '2026-09-01',
                'endDate': '2027-06-01',
                'status': 'published',
              },
            ],
          });
        case '/core/authorization/effective-grants':
          return ok({
            'kind': 'staff',
            'actorId': actor,
            'schoolId': 'one',
            'assuranceLevel': 'basic',
            'grants': [
              for (final key in [
                'WORKSPACE_ACCESS',
                ...extraGrants,
                if (!restricted) ...['STUDENT_READ', 'PARENT_READ'],
              ])
                {
                  'permission': key,
                  'source': grantSource,
                  'scopes': [
                    {'kind': 'school'},
                  ],
                },
            ],
          });
        case '/core/onboarding/account-status':
          return ok({
            'wizardCompleted': completed,
            'maxReachedStep': step,
            'schoolStepSubmitted': true,
            'structureStepSubmitted': true,
          });
        case '/core/queries/get-staff-shell-supplement':
          return ok({
            'classes': [],
            'definitions': [],
            'grades': [],
            'counts': {
              'schoolId': 'one',
              'studentCount': 1,
              'guardianCount': 1,
              'staffCount': 1,
              'teacherCount': 0,
              'activeEnrollmentCountsByClass': {},
            },
          });
        case '/core/entities/staff-members/a':
          return ok({
            'id': 'a',
            'schoolId': 'one',
            'firstName': 'Staff',
            'lastName': 'Fixture',
            'accountKind': 'human',
            'role': 'owner',
          });
        case '/core/onboarding/datasets':
          return ok({'datasets': []});
        case '/core/directory/students':
          directoryReads++;
          if (directory != null) {
            return ok(await directory!(request.url.queryParameters));
          }
          if (pending != null) await pending!.future;
          return ok({
            'rows': [child],
            'total': 1,
          });
        case '/core/queries/get-student-profile':
          return ok({
            'profile': {
              'student': {...child, 'birthDate': '2012-03-21T00:00:00.000Z'},
              'classId': 'class',
            },
          });
        case '/core/queries/get-student-contacts':
          return ok({
            'guardians': [adult],
            'links': [
              {'guardianId': 'g', 'studentId': 's'},
            ],
          });
        case '/core/queries/get-guardian-profile':
          return ok({'guardian': adult, 'links': []});
        default:
          throw StateError('Unexpected operation $path');
      }
    }),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();
  test('reject a mismatched session before any school lookup', () async {
    final scope = LevitTestScope();
    addTearDown(scope.close);
    final fixture = Fixture();
    fixture.responses['/auth/edaya/session'] = (_) async => {
      'session': {'id': 'm', 'userId': 'other'},
      'user': {'id': 'u'},
    };
    final session = scope.put(() => StaffSession(fixture.auth()));
    await session.restore();
    expect(fixture.paths, ['/auth/edaya/session']);
    expect(session.admission.value, Admission.anonymous);
    expect(session.snapshot, isNull);
    expect(session.work, isNull);
  });

  test(
    'return to login if the session expires during token issuance',
    () async {
      final scope = LevitTestScope();
      addTearDown(scope.close);
      final fixture = Fixture()..tokenExpired = true;
      final session = scope.put(() => StaffSession(fixture.auth()));
      await session.restore();
      expect(fixture.paths, [
        '/auth/edaya/session',
        '/auth/edaya/access-token',
      ]);
      expect(session.admission.value, Admission.anonymous);
      expect(session.snapshot, isNull);
      expect(session.work, isNull);
    },
  );

  test('allow only Rust API origins and local fixtures', () {
    for (final value in [
      'http://127.0.0.1:14986',
      'https://api.edayaplus.com',
      'https://staging.api.edayaplus.com',
    ]) {
      expect(rustOrigin(value), value);
    }
    for (final value in [
      'https://api-rs.edayaplus.com',
      'https://staging.api-rs.edayaplus.com',
      'https://api-rs.edayaplus.com.evil.test',
      'https://api-rs.edayaplus.com/path',
      'http://example.test',
    ]) {
      expect(() => rustOrigin(value), throwsArgumentError);
    }
  });
  test(
    'directory filters never send modal state or unrelated keys to Rust',
    () {
      final query = DirectoryQuery(Destination.students, {
        'status': 'active',
        'q': ' Ana ',
        'sortDir': 'bad',
        'class': 'c',
        'view': 'list',
        'modal': 'edit',
        'token': 'secret',
      });
      expect(query.request(40), {
        'q': 'Ana',
        'status': 'active',
        'classGroupId': 'c',
        'offset': 40,
        'limit': 40,
      });
      expect(query.address(id: 's').path, '/school/students/s/profile');
      expect(query.address().queryParameters['view'], 'list');
      expect(query.address().queryParameters.containsKey('token'), isFalse);
    },
  );
  test(
    'deny portal profiles and mismatched grants before mounting content',
    () async {
      for (final role in ['guardian', 'teacher', 'student', 'staff']) {
        final testScope = LevitTestScope();
        addTearDown(testScope.close);
        final fixture = Fixture()
          ..role = role
          ..actor = 'different';
        final session = testScope.put(() => StaffSession(fixture.auth()));
        await session.restore();
        expect(session.admission.value, Admission.restricted);
        expect(session.work, isNull);
        if (role != 'staff') expect(fixture.paths.last, endsWith('profiles'));
      }
    },
  );
  test(
    'a late directory response cannot cross a new admission to the same school',
    () async {
      final scope = LevitTestScope();
      addTearDown(scope.close);
      final fixture = Fixture()..pending = Completer<void>();
      final session = scope.put(() => StaffSession(fixture.auth()));
      await session.restore();
      final work = session.work!;
      final navigation = scope.put(
        () => StaffRouter(session, const SizedBox(), null),
      );
      final shell = scope.put(
        () => AppShellController(session, navigation, work),
      );
      final page = scope.put(() => StudentsController(shell));
      await Future<void>.delayed(Duration.zero);
      await session.restore();
      expect(session.work, isNot(same(work)));
      fixture.pending!.complete();
      await Future<void>.delayed(Duration.zero);
      expect(page.current, isFalse);
      expect(page.state.value, isNot(isA<LxSuccess<Batch>>()));
    },
  );

  test(
    'a stale year choice revalidates the original membership and grants',
    () async {
      final scope = LevitTestScope();
      addTearDown(scope.close);
      final fixture = Fixture();
      final session = scope.put(() => StaffSession(fixture.auth()));
      await session.restore();
      final prior = session.work!;
      await session.restore(selected: prior.member, yearId: 'removed');
      expect(session.admission.value, Admission.ready);
      expect(session.work?.yearId, 'y');
      expect(session.work, isNot(same(prior)));
      expect(session.switchRejected, isTrue);
      expect(
        fixture.paths.where((p) => p.endsWith('effective-grants')),
        hasLength(2),
      );
    },
  );

  test(
    'only a local, authorized student inspection can be a guardian origin',
    () async {
      final scope = LevitTestScope();
      addTearDown(scope.close);
      final fixture = Fixture();
      final session = scope.put(() => StaffSession(fixture.auth()));
      await session.restore();
      StaffRoute parse(String origin) => StaffRoute((
        uri: Uri.parse('/school/guardians/g'),
        origin: origin,
      ), session.work!);
      for (final origin in [
        'https://other.test/school/students/s/profile',
        '//other.test/school/students/s/profile',
        '/school/students',
        '/school/staff/s/profile',
      ]) {
        expect(parse(origin).from, isNull);
      }
      final valid = parse('/school/students/s/profile?q=Aya&secret=discard');
      expect(valid.from.toString(), '/school/students/s/profile?q=Aya');
      expect(valid.collection, Destination.students);
      fixture.restricted = true;
      await session.restore();
      expect(parse('/school/students/s/profile').from, isNull);
    },
  );

  test(
    'a school year change replaces the grant set and prevents reusing the old picker',
    () async {
      final scope = LevitTestScope();
      addTearDown(scope.close);
      final f = Fixture();
      f.responses['/core/queries/get-academic-context'] = (_) async => {
        'school': {'id': 'one'},
        'periods': [],
        'years': [
          for (final year in [2026, 2025])
            {
              'id': year == 2026 ? 'y' : 'prior',
              'name': '$year',
              'startDate': '$year-01-01',
              'endDate': '$year-12-31',
              'schoolId': 'one',
              'status': 'published',
            },
        ],
      };
      final session = scope.put(() => StaffSession(f.auth()));
      await session.restore(yearId: 'y');
      final old = session.work!;
      expect(old.can('STUDENT_READ'), isTrue);
      final picker = scope.put(() => SchoolPickerController(session, old));
      await picker.preview(old.member);
      picker.chooseYear('prior');
      final choice = picker.selection!;
      f.restricted = true;
      f.expectedYear = 'prior';
      await session.restore(selected: choice.member, yearId: choice.year);
      expect(session.work!.yearId, 'prior');
      expect(session.work!.can('STUDENT_READ'), isFalse);
      expect(picker.selection, isNull);
    },
  );

  test('the school picker cannot apply after workspace replacement', () async {
    final scope = LevitTestScope();
    addTearDown(scope.close);
    final fixture = Fixture();
    final session = scope.put(() => StaffSession(fixture.auth()));
    await session.restore();
    final picker = scope.put(
      () => SchoolPickerController(session, session.work!),
    );
    await Future<void>.delayed(Duration.zero);
    expect(picker.year, 'y');
    expect(picker.selection, isNull, reason: 'The selection has not changed');
    picker.chooseYear('unavailable');
    expect(picker.selection, isNull);
    picker.chooseYear('y');
    await session.restore();
    expect(picker.selection, isNull);
  });

  testWidgets(
    'root retry resumes an incomplete owner, keeping workspace pages unmounted',
    (tester) async {
      final fixture = Fixture()
        ..sessionFailed = true
        ..completed = false
        ..step = 2;
      final lifecycle = LevitScopeLifecycleController();
      late StaffSession session;
      late StaffRouter router;
      await tester.pumpWidget(
        LScope(
          lifecycle: lifecycle,
          configure: (scope) {
            configureStaff(
              scope,
              createAuth: fixture.auth,
              initialLocation: '/',
            );
            session = scope.find<StaffSession>();
            router = scope.find<StaffRouter>();
          },
          child: const StaffApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(session.admission.value, Admission.error);
      expect(router.address.path, '/');
      final settings = find.text('Paramètres API');
      if (staffApi.targets.length > 1) {
        await tester.tap(settings);
        await tester.pumpAndSettle();
        expect(find.text('Serveur API'), findsOneWidget);
        await tester.tap(find.text('Annuler'));
        await tester.pumpAndSettle();
      } else {
        expect(settings, findsNothing);
      }
      fixture.sessionFailed = false;
      await session.retry();
      await tester.pumpAndSettle();
      expect(session.admission.value, Admission.onboarding);
      expect(router.address.toString(), '/onboarding?step=2');
      expect(session.setup!.registeredSchoolId, 'one');
      router.open(Uri.parse('/school/students'));
      await tester.pumpAndSettle();
      expect(router.address.toString(), '/onboarding?step=2');
      expect(fixture.directoryReads, 0);
      expect(fixture.paths.where((p) => p.endsWith('/session')), hasLength(2));
      await tester.pumpWidget(const SizedBox.shrink());
      await closeScopeLifecycleInTest(
        lifecycle,
        pump: tester.pump,
        runAsync: tester.runAsync,
      );
    },
  );

  Future<LevitScopeLifecycleController> openStudents(
    WidgetTester tester,
    Fixture fixture,
  ) async {
    final lifecycle = LevitScopeLifecycleController();
    await tester.pumpWidget(
      LScope(
        lifecycle: lifecycle,
        configure: (scope) => configureStaff(
          scope,
          createAuth: fixture.auth,
          initialLocation: '/school/students?view=list',
        ),
        child: const StaffApp(),
      ),
    );
    // Allow the initial directory to render while a continuation can be pending.
    await tester.pump();
    await tester.pump();
    await tester.pump();
    return lifecycle;
  }

  StudentsController students(WidgetTester tester) => tester
      .element(find.byType(DirectoryList))
      .levit
      .find<StudentsController>();

  testWidgets('workspace stays mounted until the year picker has exited', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fixture = Fixture();
    final lifecycle = await openStudents(tester, fixture);
    await tester.pumpAndSettle();
    final session = tester
        .element(find.byType(DirectoryList))
        .levit
        .find<StaffSession>();
    final original = session.work!;
    fixture.responses['/core/queries/get-academic-context'] = (_) async => {
      'school': {'id': 'one'},
      'periods': [],
      'years': [
        original.year!,
        {
          'id': 'prior',
          'name': '2025',
          'schoolId': 'one',
          'startDate': '2025-09-01',
          'endDate': '2026-06-01',
          'status': 'published',
        },
      ],
    };
    await tester.tap(find.text('École A'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2025'));
    await tester.pumpAndSettle();
    fixture.expectedYear = 'prior';
    await tester.tap(find.widgetWithText(FilledButton, 'Appliquer'));
    await tester.pump();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(session.work, same(original));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(session.work!.yearId, 'prior');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await closeScopeLifecycleInTest(
      lifecycle,
      pump: tester.pump,
      runAsync: tester.runAsync,
    );
  });

  testWidgets(
    'search debounces, Enter commits, and a stale page cannot overwrite a new query',
    (tester) async {
      final continuation = Completer<Json>();
      final queries = <Map<String, String>>[];
      final fixture = Fixture()
        ..directory = (params) async {
          queries.add(params);
          if (params['offset'] == '1') return continuation.future;
          final text = params['q'] ?? 'first';
          return {
            'rows': [
              {'id': text, 'firstName': text, 'schoolId': 'one'},
            ],
            'total': text == 'first' ? 2 : 1,
          };
        };
      final lifecycle = await openStudents(tester, fixture);
      final page = students(tester);
      // Short lists may have already requested the second page.
      unawaited(page.append());
      await tester.pump();
      expect(page.pending, isTrue);
      await tester.enterText(featureFields, 'An');
      await tester.pump(const Duration(milliseconds: 150));
      await tester.enterText(featureFields, 'Ana');
      await tester.pump(const Duration(milliseconds: 249));
      expect(queries.where((q) => q.containsKey('q')), isEmpty);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pumpAndSettle();
      expect(queries.last['q'], 'Ana');
      expect(students(tester), same(page));
      expect(page.pending, isFalse);
      continuation.complete({
        'rows': [
          {'id': 'old'},
        ],
        'total': 2,
      });
      await tester.pumpAndSettle();
      expect(page.data?.records.single['id'], 'Ana');
      await tester.enterText(featureFields, 'Awa');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(queries.last['q'], 'Awa');
      await tester.pump(const Duration(milliseconds: 300));
      expect(queries.where((q) => q['q'] == 'Awa'), hasLength(1));
      page.reset();
      await tester.pumpAndSettle();
      expect(page.searchField.text, isEmpty);
      expect(page.query.fields, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
      await closeScopeLifecycleInTest(
        lifecycle,
        pump: tester.pump,
        runAsync: tester.runAsync,
      );
      expect(page.isClosed, isTrue);
    },
  );

  testWidgets(
    'profile scopes close independently and re-admission replaces every workspace owner',
    (tester) async {
      final fixture = Fixture();
      final lifecycle = await openStudents(tester, fixture);
      final directory = students(tester);
      final grid = tester
          .element(find.text('Aya Bamba'))
          .levit
          .find<GridController>();
      final shell = directory.shell;
      expect(grid.directory, same(directory));
      expect(grid.scope, isNot(same(directory.scope)));
      directory.search('pending');
      final owner = directory.scope!;
      final children = owner
          .describe()
          .ownedChildren
          .map((child) => child.id)
          .toSet();
      final opened = <int>{};
      for (var attempt = 0; attempt < 3; attempt++) {
        directory.open(directory.data!.records.single);
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 300));
        final contact = tester.element(find.text('Awa Bamba')).levit;
        final profile = contact.find<ProfileController>();
        final links = contact.find<ContactsController>();
        expect(opened.add(profile.scope!.describe().id), isTrue);
        expect(links.profile, same(profile));
        expect(links.scope, isNot(same(profile.scope)));
        expect(directory.query.fields.containsKey('q'), isFalse);
        directory.closeProfile();
        await tester.pumpAndSettle();
        expect(links.isDisposed, isTrue);
        expect(profile.isDisposed, isTrue);
        expect(grid.isClosed, isFalse);
        expect(students(tester), same(directory));
        final after = owner.describe();
        expect(after.pendingInitializations, 0);
        expect(
          after.ownedChildren.map((child) => child.id),
          unorderedEquals(children),
        );
      }
      expect(fixture.directoryReads, 1);
      await shell.session.restore();
      await tester.pumpAndSettle();
      expect(shell.session.admission.value, Admission.ready);
      expect(shell.router.location.value.uri.path, '/school/students');
      expect(find.byType(DirectoryList), findsOneWidget);
      expect(students(tester), isNot(same(directory)));
      expect(shell.isClosed, isTrue);
      expect(directory.isClosed, isTrue);
      expect(grid.isClosed, isTrue);
      expect(shell.session.isClosed, isFalse);
      expect(fixture.directoryReads, 2);
      await tester.pumpWidget(const SizedBox.shrink());
      await closeScopeLifecycleInTest(
        lifecycle,
        pump: tester.pump,
        runAsync: tester.runAsync,
      );
      expect(shell.session.isClosed, isTrue);
    },
  );

  testWidgets('denied deep link never reads a directory or a profile', (
    tester,
  ) async {
    final fixture = Fixture()..restricted = true;
    final lifecycle = LevitScopeLifecycleController();
    await tester.pumpWidget(
      LScope(
        lifecycle: lifecycle,
        configure: (scope) => configureStaff(
          scope,
          createAuth: fixture.auth,
          initialLocation: '/school/students/s/profile',
        ),
        child: const StaffApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(fixture.directoryReads, 0);
    expect(fixture.paths.any((p) => p.endsWith('student-profile')), isFalse);
    expect(find.text('Accès refusé'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await closeScopeLifecycleInTest(
      lifecycle,
      pump: tester.pump,
      runAsync: tester.runAsync,
    );
  });
  for (final width in [
    320.0,
    390.0,
    719.0,
    720.0,
    768.0,
    943.0,
    944.0,
    951.0,
    1024.0,
    1179.0,
    1440.0,
  ]) {
    testWidgets('student to guardian and back at $width', (tester) async {
      tester.view.physicalSize = Size(width, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      if (width == 320 || width == 951) {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      }
      final fixture = Fixture();
      final lifecycle = LevitScopeLifecycleController();
      await tester.pumpWidget(
        LScope(
          lifecycle: lifecycle,
          configure: (scope) => configureStaff(
            scope,
            createAuth: fixture.auth,
            initialLocation: '/school/students?q=Bamba&view=list',
          ),
          child: const StaffApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Aya Bamba'), findsOneWidget);
      if (width == 1440) {
        await tester.tap(find.byIcon(Icons.filter_list));
        await tester.pumpAndSettle();
        expect(find.text('Photos en attente'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('Photos en attente'), findsNothing);
      }
      await tester.tap(find.text('Aya Bamba'));
      await tester.pumpAndSettle();
      expect(find.text('ID-58'), findsOneWidget);
      expect(find.text('2012-03-21'), findsOneWidget);
      expect(find.text('Awa Bamba'), findsOneWidget);
      expect(featureFields, findsNothing);
      await tester.ensureVisible(find.text('Awa Bamba'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Awa Bamba'));
      await tester.pumpAndSettle();
      expect(find.text('ID-92'), findsOneWidget);
      expect(find.text('ID-58'), findsNothing);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('ID-58'), findsOneWidget);
      if (width == 320 || width == 1440) {
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      } else {
        await tester.tap(find.byIcon(Icons.close).last);
      }
      await tester.pumpAndSettle();
      expect(find.text('Aya Bamba'), findsOneWidget);
      expect(find.text('Bamba'), findsOneWidget);
      expect(find.text('Awa Bamba'), findsNothing);
      expect(fixture.directoryReads, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await closeScopeLifecycleInTest(
        lifecycle,
        pump: tester.pump,
        runAsync: tester.runAsync,
      );
    });
  }
}

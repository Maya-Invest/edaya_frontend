import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_shared/passwordless.dart';
import 'package:edaya_staff/common/models/record.dart' show Json;
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/features/permission_profiles/permission_profile_editor_controller.dart';
import 'package:edaya_staff/features/permission_profiles/permission_profiles_controller.dart';
import 'package:edaya_staff/features/permission_profiles/permission_profiles_page.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';

const path = '/configuration/permission-profiles';
const editing = '$path/bursar?q=bursar&modal=edit&modalTarget=bursar';

class _Session extends StaffSession {
  _Session(super.auth, this.active);
  Workspace? active;
  @override
  Workspace? get work => active;
  @override
  AuthUser? get account => active?.account;
  final _ready = LxVar(Admission.ready);
  @override
  LxReadable<Admission> get admission => _ready.asReadable;
}

class _Fixture implements Transport {
  _Fixture({bool manager = true, bool read = true}) {
    final member = Membership({
      'schoolId': 'school',
      'actorId': 'staff',
      'schoolName': 'Test',
    });
    work = Workspace(
      member,
      {
        'years': [
          {'id': 'year', 'label': '2026-27'},
        ],
      },
      null,
      EffectiveGrantsResponse(
        kind: 'staff',
        actorId: 'staff',
        schoolId: 'school',
        assuranceLevel: 'basic',
        grants: [
          for (final grant in [
            'WORKSPACE_ACCESS',
            if (manager) 'ACCESS_CONTROL_MANAGE',
            if (read) 'ACCESS_CONTROL_READ',
          ])
            ActionGrant(
              permission: grant,
              scopes: const [SchoolGrantScope()],
              source: GrantSource.owner,
            ),
        ],
      ),
      SchoolClient(this),
      const AuthUser(id: 'u', email: 'owner@example.test'),
      [member],
    );
  }
  late final Workspace work;
  late final _Session session;
  final lifecycle = LevitScopeLifecycleController();
  late StaffRouter router;
  final calls = <String>[];
  final writes = <Json>[];
  bool reject = false;
  bool mismatch = false;
  Completer<void>? delay;
  final rendered = <int>[];
  int changes = 1;
  @override
  Future<T> request<T>(
    String method,
    String route, {
    TransportRequestOptions? options,
  }) async {
    calls.add(route);
    final body = options?.body as Json?;
    if (route.endsWith('/permission-catalog')) {
      return {
            'items': [
              for (final code in [
                'STUDENT_READ',
                'ATTENDANCE_READ',
                'STAFF_MANAGE',
              ])
                {
                  'permission': code,
                  'staffAssignable': code != 'STAFF_MANAGE',
                  'scopePolicy': {
                    'mode': 'resources',
                    'allowedKinds': ['grade_level', 'class_group', 'student'],
                  },
                },
            ],
          }
          as T;
    }
    if (route.endsWith('staff-permission-profiles/list')) {
      return [
            {
              'id': 'bursar',
              'name': 'Bursar',
              'description': 'Fees',
              'schoolId': mismatch ? 'other' : 'school',
              'permissions': ['STUDENT_READ', 'UNKNOWN'],
            },
            {
              'id': 'head',
              'name': 'Head',
              'schoolId': 'school',
              'permissions': [],
            },
          ]
          as T;
    }
    if (route.endsWith('bindings/list')) {
      return [
            for (final year in ['year', 'other'])
              {
                'profileId': 'bursar',
                'schoolId': 'school',
                'staffId': 'a',
                'academicYearId': year,
              },
          ]
          as T;
    }
    if (route.endsWith('/scope/render')) {
      final items = body!['items'] as List;
      rendered.add(items.length);
      return {
            'items': [
              for (final item in items)
                {
                  'scopes': [
                    {
                      'scope': {'kind': 'student'},
                      'label': item['scopes'][0]['label'],
                    },
                  ],
                },
            ],
          }
          as T;
    }
    writes.add(body!);
    await delay?.future;
    if (reject) throw ApiError(403, null);
    if (route.endsWith('/delete')) return {'ok': true} as T;
    final person = {
      'permission': 'STUDENT_READ',
      'academicYearId': 'year',
      'staffName': 'Staff member',
    };
    return {
          ...body,
          'resolution': {
            'changes': [
              for (int i = 0; i < changes; i++)
                {
                  ...person,
                  'change': 'changed',
                  'beforeScopes': [
                    {'label': 'First'},
                  ],
                  'afterScopes': [
                    {'label': 'Second'},
                  ],
                },
            ],
            'warnings': [
              {...person, 'reason': 'missing_scope'},
              {...person, 'reason': 'shadowed'},
            ],
          },
        }
        as T;
  }

  Future<void> open(
    WidgetTester tester,
    String uri, {
    bool narrow = false,
  }) async {
    tester.view.physicalSize = Size(narrow ? 320 : 1280, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      LScope(
        lifecycle: lifecycle,
        configure: (scope) {
          session =
              scope.put<StaffSession>(
                    () => _Session(
                      AuthClient(baseUrl: 'http://127.0.0.1:14985'),
                      work,
                    ),
                  )
                  as _Session;
          router = scope.put(
            () => StaffRouter(
              session,
              Scaffold(body: PermissionProfilesPage(work)),
              uri,
            ),
          );
        },
        child: Builder(
          builder: (ctx) => MaterialApp.router(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: edayaWebTheme(dark: false),
            routerConfig: ctx.levit.find<StaffRouter>().router,
            builder: (ctx, child) => MediaQuery(
              data: MediaQuery.of(
                ctx,
              ).copyWith(textScaler: TextScaler.linear(narrow ? 2 : 1)),
              child: child!,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await closeScopeLifecycleInTest(
      lifecycle,
      pump: tester.pump,
      runAsync: tester.runAsync,
    );
  }
}

PermissionProfileEditorController editor(WidgetTester tester) => tester
    .element(find.text('Cancel').first)
    .levit
    .find<PermissionProfileEditorController>();

void main() {
  testWidgets('catalog search, CSV, mixed scopes, profile return and focus', (
    tester,
  ) async {
    final f = _Fixture();
    await f.open(tester, path);
    final c = tester
        .element(find.text('Bursar'))
        .levit
        .find<PermissionProfilesController>();
    await tester.enterText(find.byType(TextField), 'Fees');
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pumpAndSettle();
    expect(f.router.address.queryParameters['q'], 'Fees');
    expect(c.exportRows.last, ['Bursar', 2, 1]);
    expect(c.exportRows, hasLength(2));
    await tester.tap(find.text('Bursar'));
    await tester.pumpAndSettle();
    expect(f.router.address.path, '$path/bursar');
    expect(find.text('Grade level · Class group · Student'), findsOneWidget);
    expect(find.text('UNKNOWN'), findsWidgets);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(f.router.address.toString(), '$path?q=Fees');
    expect(c.rowFocus('bursar').hasFocus, isTrue);
    expect(f.calls, hasLength(3));
    await f.close(tester);
  });
  testWidgets('access checks reject unauthorized edit and malformed target', (
    tester,
  ) async {
    final f = _Fixture(manager: false);
    await f.open(tester, editing);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Cancel'), findsNothing);
    expect(f.router.address.queryParameters.containsKey('modal'), isFalse);
    f.router.open(Uri.parse('$path/missing?q=head'));
    await tester.pumpAndSettle();
    expect(f.router.address.toString(), '$path?q=head');
    expect(f.writes, isEmpty);
    await f.close(tester);
  });
  testWidgets('no authorization starts no work', (tester) async {
    final f = _Fixture(manager: false, read: false);
    await f.open(tester, path);
    expect(f.calls, isEmpty);
    await f.close(tester);
  });
  testWidgets(
    'create at 320 px and 200%, suggest short name and preserve custom value',
    (tester) async {
      final f = _Fixture();
      await f.open(tester, '$path?modal=create', narrow: true);
      final c = editor(tester);
      await c.submit();
      await tester.pumpAndSettle();
      expect(c.invalid, 'name');
      await tester.enterText(find.byType(TextField).first, 'School  team');
      expect(c.shortName.text, 'School team');
      c.shortName.text = 'ST';
      c.rename('Next');
      expect(c.shortName.text, 'ST');
      c.toggle('STAFF_MANAGE');
      expect(c.selected, isEmpty);
      c.toggle('STUDENT_READ');
      await c.submit();
      await tester.pumpAndSettle();
      expect(f.writes.single['shortName'], 'ST');
      expect(f.writes.single['permissions'], ['STUDENT_READ']);
      expect(c.isClosed, isTrue);
      expect(tester.takeException(), isNull);
      await f.close(tester);
    },
  );
  testWidgets(
    'review becomes stale on any edit, batches rendered labels and saves only reviewed input',
    (tester) async {
      final f = _Fixture()..changes = 21;
      await f.open(tester, editing);
      final c = editor(tester);
      await c.submit();
      await tester.pumpAndSettle();
      expect(f.writes.single['previewOnly'], isTrue);
      expect(f.rendered, [40, 2]);
      expect(c.impact!.warnings, hasLength(1));
      expect(c.impact!.scope(0), 'First → Second');
      c.toggle('ATTENDANCE_READ');
      expect(c.impact, isNull);
      await c.submit();
      await tester.pumpAndSettle();
      expect(f.writes.last['previewOnly'], isTrue);
      await c.submit();
      await tester.pumpAndSettle();
      expect(f.writes, hasLength(3));
      expect(f.writes.last.containsKey('previewOnly'), isFalse);
      expect(f.writes.last['permissions'], [
        'STUDENT_READ',
        'UNKNOWN',
        'ATTENDANCE_READ',
      ]);
      expect(f.router.address.toString(), '$path/bursar?q=bursar');
      await f.close(tester);
    },
  );
  testWidgets('discard guard allows cancel without changing profile', (
    tester,
  ) async {
    final f = _Fixture();
    await f.open(tester, editing);
    final c = editor(tester);
    c.toggle('STUDENT_READ');
    c.cancel();
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(editor(tester), same(c));
    expect(f.writes, isEmpty);
    await f.close(tester);
  });
  testWidgets(
    'delete failure preserves profile and retry returns to prior filter',
    (tester) async {
      final f = _Fixture()..reject = true;
      await f.open(tester, editing.replaceFirst('modal=edit', 'modal=delete'));
      final c = editor(tester);
      await c.submit();
      await tester.pumpAndSettle();
      expect(c.failure, ProfileFailure.denied);
      expect(c.page.selected?.id, 'bursar');
      f.reject = false;
      await c.submit();
      await tester.pumpAndSettle();
      expect(f.router.address.toString(), '$path?q=bursar');
      expect(find.text('Profile deleted.'), findsOneWidget);
      await f.close(tester);
    },
  );
  testWidgets(
    'late preview and duplicate submit cannot affect another session',
    (tester) async {
      final f = _Fixture()..delay = Completer();
      await f.open(tester, editing);
      final c = editor(tester);
      final first = c.submit();
      await tester.pump();
      final next = c.submit();
      f.session.active = null;
      f.delay!.complete();
      await tester.pumpAndSettle();
      await Future.wait([first, next]);
      expect(c.impact, isNull);
      expect(f.writes, hasLength(1));
      await f.close(tester);
    },
  );
  testWidgets('wrong school fails closed and never renders profile data', (
    tester,
  ) async {
    final f = _Fixture()..mismatch = true;
    await f.open(tester, path);
    expect(find.text('Bursar'), findsNothing);
    expect(f.writes, isEmpty);
    await f.close(tester);
  });
  testWidgets(
    'list modal targets honor permission and keep unrelated filters',
    (tester) async {
      final f = _Fixture();
      await f.open(
        tester,
        '$path?q=fees&tag=a&tag=b&modal=edit&modalTarget=bursar',
      );
      final c = editor(tester);
      expect(c.name.text, 'Bursar');
      c.cancel();
      await tester.pumpAndSettle();
      expect(f.router.address.queryParametersAll['tag'], ['a', 'b']);
      expect(f.router.address.queryParameters['q'], 'fees');
      f.router.open(Uri.parse('$path?modal=delete&modalTarget=missing'));
      await tester.pumpAndSettle();
      expect(find.text('Delete'), findsNothing);
      expect(f.router.address.queryParameters, isEmpty);
      f.router.open(Uri.parse('$path?modal=delete&modalTarget=head'));
      await tester.pumpAndSettle();
      expect(editor(tester).target.profile?.name, 'Head');
      expect(f.writes, isEmpty);
      await f.close(tester);
    },
  );
  testWidgets(
    'creation from a detail URL strips a stray target then returns to the profile',
    (tester) async {
      final f = _Fixture();
      await f.open(
        tester,
        '$path/bursar?q=fees&modal=create&modalTarget=bogus',
      );
      expect(
        f.router.address.queryParameters.containsKey('modalTarget'),
        isFalse,
      );
      final c = editor(tester);
      expect(c.name.text, isEmpty);
      c.cancel();
      await tester.pumpAndSettle();
      expect(f.router.address.toString(), '$path/bursar?q=fees');
      expect(f.writes, isEmpty);
      await f.close(tester);
    },
  );
}

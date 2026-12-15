import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_shared/passwordless.dart' show AppLocalizations;
import 'package:edaya_web_design/edaya.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/short_name.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/features/reference_catalog/catalog_editor.dart';
import 'package:edaya_staff/features/reference_catalog/catalog_editor_controller.dart';
import 'package:edaya_staff/features/reference_catalog/reference_catalog_controller.dart';
import 'package:edaya_staff/features/reference_catalog/reference_catalog_page.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:edaya_staff/services/table_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';

class _Session extends StaffSession {
  _Session(this.active) : super(AuthClient(baseUrl: 'http://127.0.0.1:14983'));
  Workspace? active;
  final _state = LxVar(Admission.ready);
  @override
  LxReadable<Admission> get admission => _state.asReadable;
  @override
  Workspace? get work => active;
}

class _Catalog implements Transport {
  _Catalog(
    this.kind, {
    this.grants = const ['ACADEMIC_CATALOG_READ', 'ACADEMIC_CATALOG_MANAGE'],
  });
  final ReferenceCatalogKind kind;
  final List<String> grants;
  final lifecycle = LevitScopeLifecycleController();
  final writes = <Json>[];
  final paths = <String>[];
  final rows = <Json>[];
  int? error;
  String? errorCode;
  Completer<void>? slow;
  late final _Session session;
  late final StaffRouter router;
  late final ReferenceCatalogController page;
  String get path => WorkspaceNavigation.routes
      .firstWhere((route) => route.id == kind.id)
      .pattern;

  Workspace work({String school = 'one', bool narrow = false}) {
    final member = Membership({
      'schoolId': school,
      'actorId': 'a',
      'schoolName': 'Fixture',
    });
    return Workspace(
      member,
      {},
      null,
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
    final body = options!.body as Json;
    paths.add(path);
    expectSync(method, 'POST');
    if (path.endsWith('/list')) {
      expectSync(body['schoolId'], 'one');
      final offset = body[r'$offset'] as int;
      return rows.skip(offset).take(body[r'$limit']).toList() as T;
    }
    writes.add(body);
    await slow?.future;
    if (error != null) throw ApiError(error!, {'code': errorCode});
    rows.removeWhere((row) => row['id'] == body['id']);
    if (!path.endsWith('/delete')) rows.add({...body, 'schoolId': 'one'});
    return <String, dynamic>{'id': body['id'], 'schoolId': 'one'} as T;
  }

  Future<void> mount(
    WidgetTester tester, {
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
          session = scope.put(() => _Session(work()));
          router = scope.put(
            () => StaffRouter(
              session,
              Scaffold(body: ReferenceCatalogPage(kind)),
              path + query,
            ),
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
        .find<ReferenceCatalogController>();
  }

  CatalogEditorController editor(WidgetTester tester) => tester
      .element(find.byType(ModalBarrier).last)
      .levit
      .find<CatalogEditorController>();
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

void main() {
  test(
    'catalog operations require school scope and categories need explicit read access',
    () {
      for (final kind in ReferenceCatalogKind.values) {
        final f = _Catalog(kind);
        expect(kind.canRead(f.work(narrow: true)), isFalse);
        expect(kind.canManage(f.work(narrow: true)), isFalse);
        final manager = _Catalog(kind, grants: ['ACADEMIC_CATALOG_MANAGE']);
        expect(kind.canRead(manager.work()), !kind.categories);
      }
    },
  );
  test(
    'suggestions collapse spaces and truncate only at grapheme boundaries',
    () {
      expect(suggestShortName('  Alpha\u00a0\tBeta  '), 'Alpha Beta');
      expect(suggestShortName('${"a" * 31}e\u0301Z'), '${"a" * 31}e\u0301');
    },
  );
  for (final kind in ReferenceCatalogKind.values) {
    testWidgets('${kind.id} in-use delete preserves existing entries', (
      tester,
    ) async {
      final f = _Catalog(kind);
      f.rows.add({
        'id': 'used',
        'schoolId': 'one',
        'name': 'Assigned',
        'isActive': true,
      });
      await f.mount(tester, query: '?modal=delete&modalTarget=used');
      f.error = 409;
      f.errorCode = switch (kind) {
        ReferenceCatalogKind.academicDisciplines => 'DISCIPLINE_IN_USE',
        ReferenceCatalogKind.placementStatuses => 'PLACEMENT_STATUS_IN_USE',
        ReferenceCatalogKind.staffRoles => 'STAFF_ROLE_IN_USE',
        ReferenceCatalogKind.subjectCategories => 'SUBJECT_CATEGORY_IN_USE',
      };
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(f.editor(tester).failure, CatalogFailure.inUse);
      expect(
        find.textContaining(kind.categories ? 'Move subjects' : 'Deactivate'),
        findsOneWidget,
      );
      expect(f.page.data!.single.id, 'used');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Assigned'), findsOneWidget);
      expect(f.writes.single, {'id': 'used'});
      await f.close(tester);
    });
    testWidgets(
      '${kind.id} add, edit status, filter, delete and close scopes',
      (tester) async {
        final f = _Catalog(kind);
        await f.mount(tester, query: '?modal=create');
        final editor = f.editor(tester);
        expect(editor.ready, isFalse);
        final text = find.byType(TextField);
        await tester.enterText(text.at(1), '  New    name');
        await tester.pump();
        expect(editor.shortName.text, 'New name');
        await tester.enterText(text.last, 'N' * 33);
        expect(editor.ready, isFalse);
        expect(editor.tooLong, isTrue);
        await tester.enterText(text.last, 'Manual');
        await tester.enterText(text.at(1), 'Example');
        expect(editor.shortName.text, 'Manual');
        expect(editor.ready, isTrue);
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(f.writes.single, containsPair('shortName', 'Manual'));
        expect(f.writes.single.containsKey('isActive'), !kind.categories);
        expect(find.text('Example'), findsOneWidget);
        final entry = f.page.data!.single;
        f.page.open(CatalogAction.edit, entry);
        await tester.pumpAndSettle();
        final edit = f.editor(tester);
        expect(edit.name.text, 'Example');
        if (!kind.categories) edit.changeStatus(false);
        await tester.enterText(text.at(1), 'Changed');
        await edit.submit();
        await tester.pumpAndSettle();
        expect(f.writes.last['id'], entry.id);
        if (!kind.categories) expect(find.text('Inactive'), findsOneWidget);
        await tester.enterText(
          text.first,
          kind.categories ? 'CHANGED' : 'MANU',
        );
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();
        expect(find.text('Changed'), findsOneWidget);
        expect(
          f.router.address.queryParameters['q'],
          kind.categories ? 'CHANGED' : null,
        );
        f.page.open(CatalogAction.delete, f.page.data!.single);
        await tester.pumpAndSettle();
        expect(f.router.address.queryParameters['modalTarget'], entry.id);
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();
        expect(f.paths.where((p) => p.endsWith('/delete')), hasLength(1));
        expect(f.rows, isEmpty);
        expect(f.writes.last, {'id': entry.id});
        expect(find.text('No results'), findsOneWidget);
        await tester.tap(find.text('Clear search'));
        await tester.pumpAndSettle();
        expect(f.page.filtered, isFalse);
        await f.close(tester);
      },
    );
  }
  testWidgets(
    'switching catalogs lists only readable siblings and excludes current role page',
    (tester) async {
      final f = _Catalog(
        ReferenceCatalogKind.staffRoles,
        grants: ['DISCIPLINE_VALIDATE', 'STAFF_READ'],
      );
      await f.mount(tester);
      await tester.tap(find.byTooltip('Table actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Switch list'));
      await tester.pumpAndSettle();
      expect(find.text('Sanctions and rewards'), findsOneWidget);
      expect(find.text('Placement statuses'), findsNothing);
      expect(find.text('Staff roles'), findsNothing);
      expect(find.text('Add'), findsNothing);
      await tester.tap(find.text('Sanctions and rewards'));
      await tester.pumpAndSettle();
      expect(f.router.address.path, '/configuration/other/discipline');
      await f.close(tester);
    },
  );

  testWidgets(
    'read-only deep link cannot write, localized category URL searches all pages',
    (tester) async {
      final f = _Catalog(
        ReferenceCatalogKind.subjectCategories,
        grants: ['ACADEMIC_CATALOG_READ'],
      );
      for (var i = 0; i <= 100; i++) {
        f.rows.add({
          'id': 'r$i',
          'schoolId': 'one',
          'name': i == 100 ? 'Langues' : 'Other',
        });
      }
      await f.mount(tester, query: '?q=LANGUAGES&modal=edit&modalTarget=r100');
      expect(f.paths, hasLength(2));
      expect(find.text('Languages'), findsOneWidget);
      expect(find.text('Access denied'), findsOneWidget);
      expect(find.byType(CatalogEditor), findsNothing);
      f.page.create();
      expect(f.writes, isEmpty);
      await f.close(tester);
    },
  );
  testWidgets('blocked changes and explicit retry reuse the original ID', (
    tester,
  ) async {
    final f = _Catalog(
      ReferenceCatalogKind.staffRoles,
      grants: ['DISCIPLINE_VALIDATE', 'STAFF_MANAGE'],
    );
    await f.mount(tester, query: '?modal=create');
    await tester.enterText(find.byType(TextField).at(1), 'Head');
    final editor = f.editor(tester);
    f.error = 409;
    await editor.submit();
    await tester.pumpAndSettle();
    expect(editor.failure, CatalogFailure.conflict);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    f.error = null;
    f.slow = Completer();
    unawaited(editor.submit());
    unawaited(editor.submit());
    await tester.pump();
    expect(f.writes, hasLength(2));
    expect(f.writes.first, f.writes.last);
    f.session.active = null;
    f.slow!.complete();
    await tester.pumpAndSettle();
    expect(f.paths.where((p) => p.endsWith('/list')), hasLength(1));
    await f.close(tester);
  });
  testWidgets('320px at 200%, bounded editor, escape and unknown target', (
    tester,
  ) async {
    final f = _Catalog(ReferenceCatalogKind.placementStatuses);
    await f.mount(tester, query: '?modal=create', narrow: true);
    expect(tester.takeException(), isNull);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(CatalogEditor), findsNothing);
    f.router.open(Uri.parse('${f.path}?modal=delete&modalTarget=missing'));
    await tester.pumpAndSettle();
    expect(find.text('Entry not found'), findsOneWidget);
    expect(f.writes, isEmpty);
    await f.close(tester);
  });
  testWidgets('another school’s response cannot populate rows', (tester) async {
    final f = _Catalog(ReferenceCatalogKind.academicDisciplines);
    f.rows.add({'id': 'x', 'schoolId': 'other', 'name': 'Hidden'});
    await f.mount(tester, query: '?modal=create');
    expect(f.page.data, isNull);
    expect(find.byType(CatalogEditor), findsNothing);
    expect(find.text('Hidden'), findsNothing);
    await f.close(tester);
  });

  test(
    'staff-only grant still requires shell admission and column keys are isolated',
    () {
      final f = _Catalog(
        ReferenceCatalogKind.staffRoles,
        grants: ['STAFF_MANAGE'],
      );
      expect(f.kind.canRead(f.work()), isFalse);
      final prefs = TablePreferences(f.work(), 'staff', const [
        'shortName',
        'status',
      ]);
      expect(
        prefs.key,
        isNot(TablePreferences(f.work(school: 'other'), 'staff', const []).key),
      );
      expect(prefs.resolve('bad'), {'shortName', 'status'});
      expect(prefs.resolve('["status","unknown"]'), {'status'});
      expect(prefs.resolve('[]'), isEmpty);
    },
  );
}

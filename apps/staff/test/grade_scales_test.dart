import 'support/feature_fields.dart';
import 'dart:async';
import 'package:edaya_staff/features/grade_scales/grade_scale.dart';
import 'package:edaya_staff/features/grade_scales/grade_scales_page.dart';
import 'package:edaya_staff/features/grade_scales/grade_scales_controller.dart';
import 'package:edaya_staff/features/grade_scales/grade_scale_editor_controller.dart';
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

class _Fixture implements Transport {
  _Fixture({this.grants = const ["GRADE_SCALE_CONFIGURE"]});
  final List<String> grants;
  final lifecycle = LevitScopeLifecycleController();
  final writes = <Json>[];
  final paths = <String>[];
  final rows = <Json>[_scale()];
  int? error;
  String? errorCode;
  Completer<void>? slow;
  late final _Session session;
  late final StaffRouter router;
  late final GradeScalesController page;
  String path = '/configuration/grade-scales';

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
    expectSync(path, '/core/commands/configure-grade-scale');
    final payload = body['metadata'] as Json?;
    final interval = body['interval'] as Json?;
    final saved = <String, dynamic>{
      ..._scale(),
      ...?(payload),
      'id': body['id'],
      'revision': body['expectedRevision'] + 1,
      if (payload != null && body['id'] != 'source') 'ranges': [],
      if (interval != null)
        'ranges': [
          {...interval, 'maxScore': 20},
        ],
    };
    return saved as T;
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
              const Scaffold(body: GradeScalesPage()),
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
        .element(
          grants.isEmpty
              ? find.text('Access denied')
              : find.byType(Scrollable).first,
        )
        .levit
        .find<GradeScalesController>();
  }

  GradeScaleEditorController editor(WidgetTester tester) => tester
      .element(find.byType(FilledButton).last)
      .levit
      .find<GradeScaleEditorController>();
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
  'id': 'source',
  'schoolId': 'one',
  'name': 'Scale',
  'description': 'Progress',
  'revision': 7,
  'minScore': 0,
  'maxScore': 20,
  'decimalPlaces': 2,
  'intervalConvention': 'continuous',
  'roundingMode': 'nearest',
  'isDefault': false,
  'ranges': [
    {
      'id': 'low',
      'letter': 'D',
      'interpretation': 'Developing',
      'minScore': 0,
      'maxScore': 10,
    },
    {
      'id': 'high',
      'letter': 'A',
      'interpretation': 'Pass',
      'minScore': 10,
      'maxScore': 20,
    },
  ],
};

void main() {
  test('bounds, rounded thresholds, anchored edits and legacy inclusion', () {
    expect(validBounds(0, 20.5, 0), isFalse);
    expect(validBounds(0, 20.5, 1), isTrue);
    expect(validBounds(-1, 20, 2), isFalse);
    expect(validBounds(1, 1, 2), isFalse);
    expect(validBounds(0, 10, 4), isFalse);
    final scale = GradeScale(_scale());
    final low = scale.intervals.first;
    final high = scale.intervals.last;
    expect(scale.validInterval(low, 'D', 1), isFalse);
    expect(scale.validInterval(high, 'D', 11), isFalse);
    expect(scale.validInterval(high, 'B', 0), isFalse);
    expect(scale.validInterval(high, 'B', 20), isFalse);
    expect(scale.validInterval(high, 'B', 15), isTrue);
    expect(scale.removable(low), isFalse);
    expect(scale.removable(high), isTrue);
    expect(scale.lookup('9,995'), high);
    expect(scale.lookup('9.994'), low);
    expect(scale.lookup('20'), high);
    expect(scale.lookup('20.001'), isNull);
    expect(scale.lookup('NaN'), isNull);
    expect(
      GradeScale({
        ..._scale(),
        'roundingMode': 'truncate',
      }).lookup('9.999')?.letter,
      'D',
    );
    expect(
      GradeScale({
        ..._scale(),
        'intervalConvention': 'legacy',
      }).lookup('10')?.letter,
      'D',
    );
  });
  testWidgets('R039 q, expansion, CSV and sample retention with 200% text', (
    tester,
  ) async {
    final f = _Fixture();
    await f.mount(tester, query: '?q=progress', narrow: true);
    expect(tester.takeException(), isNull);
    expect(f.page.csv.last, ['Scale', '0', '20', 2, '']);
    final scale = f.page.matches.single;
    f.page.test(scale, '10');
    await tester.pumpAndSettle();
    expect(f.page.sample(scale).result, 'A · Pass');
    f.page.toggle(scale);
    await tester.pumpAndSettle();
    expect(f.router.address.queryParameters['scale'], 'none');
    f.page.toggle(scale);
    await tester.pumpAndSettle();
    expect(f.page.sample(scale).result, 'A · Pass');
    await tester.enterText(find.byType(TextField).first, 'none');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(f.page.csv, hasLength(1));
    expect(f.router.address.queryParameters['q'], 'none');
    expect(f.paths, hasLength(1));
    await f.close(tester);
  });
  testWidgets(
    'R039 metadata form validates bounds, retries with stable IDs and opens the new scale',
    (tester) async {
      final f = _Fixture();
      await f.mount(tester, query: '?modal=create');
      final editor = f.editor(tester);
      expect(editor.ready, isFalse);
      final inputs = featureFields;
      await tester.enterText(inputs.first, 'Example');
      expect(editor.fields['shortName']!.text, 'Example');
      await tester.enterText(inputs.at(4), '0');
      expect(editor.invalid, ScaleValidation.metadata);
      await tester.enterText(inputs.at(4), '30');
      editor.round(true);
      f.error = 503;
      await editor.submit();
      await tester.pumpAndSettle();
      expect(editor.issue, ScaleIssue.failed);
      f.error = null;
      await editor.submit();
      await tester.pumpAndSettle();
      expect(f.writes, hasLength(2));
      expect(f.writes.last, f.writes.first);
      expect(f.writes.last['metadata']['roundingMode'], 'truncate');
      expect(f.writes.last['expectedRevision'], 0);
      expect(f.page.expanded, f.writes.last['id']);
      expect(f.page.matches.first.name, 'Example');
      expect(f.paths.where((p) => p.endsWith('/list')), hasLength(1));
      expect(editor.isClosed, isTrue);
      await f.close(tester);
    },
  );
  testWidgets('metadata and first interval replace locked inputs with text', (
    tester,
  ) async {
    final f = _Fixture();
    await f.mount(tester, query: '?modal=edit&modalTarget=source');
    expect(find.text('Fixed minimum · 0'), findsOneWidget);
    expect(foreground(find.byType(TextField)), findsNWidgets(5));
    expect(foreground(find.byType(EditableText)), findsNWidgets(5));
    f.editor(tester).close();
    await tester.pumpAndSettle();
    f.router.open(
      Uri.parse('${f.path}?modal=edit-interval&modalTarget=source%2Flow'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Fixed minimum · 0'), findsOneWidget);
    expect(foreground(find.byType(SelectableText)), findsNothing);
    final editor = f.editor(tester);
    expect(editor.interval!.id, 'low');
    f.error = 409;
    f.errorCode = 'GRADE_SCALE_REVISION_CONFLICT';
    await editor.submit();
    await tester.pumpAndSettle();
    expect(editor.issue, ScaleIssue.stale);
    expect(editor.ready, isFalse);
    expect(f.writes.single['expectedRevision'], 7);
    expect(f.writes.single['interval']['id'], 'low');
    await f.close(tester);
  });
  testWidgets(
    'protected default and minimum cannot be removed using deep links',
    (tester) async {
      final f = _Fixture();
      f.rows.single['isDefault'] = true;
      await f.mount(tester, query: '?modal=delete&modalTarget=source');
      expect(f.page.target, isNull);
      expect(f.page.invalidTarget, isTrue);
      f.router.open(
        Uri.parse('${f.path}?modal=delete-interval&modalTarget=source%2Flow'),
      );
      await tester.pumpAndSettle();
      expect(f.page.target, isNull);
      expect(f.writes, isEmpty);
      await f.close(tester);
    },
  );
  testWidgets('assigned scale removal stays open after Rust refusal', (
    tester,
  ) async {
    final f = _Fixture();
    await f.mount(tester, query: '?modal=delete&modalTarget=source');
    f.error = 409;
    f.errorCode = 'GRADE_SCALE_IN_USE';
    final editor = f.editor(tester);
    await editor.submit();
    await tester.pumpAndSettle();
    expect(editor.issue, ScaleIssue.used);
    expect(f.page.matches.single.id, 'source');
    expect(f.writes.single['action'], 'delete');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(f.page.target, isNull);
    await f.close(tester);
  });
  testWidgets('read-only report grant can inspect but cannot write', (
    tester,
  ) async {
    final f = _Fixture(grants: ['REPORT_CARD_CONFIGURE']);
    await f.mount(tester, query: '?modal=create');
    expect(f.page.matches, hasLength(1));
    expect(f.page.target, isNull);
    expect(f.page.manage, isFalse);
    expect(f.writes, isEmpty);
    await f.close(tester);
  });
  testWidgets('stale scale confirmation cannot update the next workspace', (
    tester,
  ) async {
    final f = _Fixture();
    await f.mount(
      tester,
      query: '?modal=delete-interval&modalTarget=source%2Fhigh',
    );
    final editor = f.editor(tester);
    f.slow = Completer();
    unawaited(editor.submit());
    unawaited(editor.submit());
    await tester.pump();
    expect(f.writes.single['action'], 'remove-interval');
    expect(f.writes.single['intervalId'], 'high');
    f.session.active = null;
    f.slow!.complete();
    await tester.pumpAndSettle();
    expect(f.page.data!.single.revision, 7);
    await f.close(tester);
  });
  testWidgets(
    'R046 denied entry cannot redirect to a scale editor or read the catalog',
    (tester) async {
      final f = _Fixture(grants: [])
        ..path = '/configuration/other/grade-scales';
      await f.mount(tester, query: '?modal=create');
      expect(f.router.address.path, f.path);
      expect(f.paths, isEmpty);
      expect(find.text('Access denied'), findsOneWidget);
      await f.close(tester);
    },
  );
  testWidgets(
    'R039 dirty editor keeps draft and rejects invalid intervals before submission',
    (tester) async {
      final f = _Fixture();
      await f.mount(tester, query: '?modal=add-interval&modalTarget=source');
      final editor = f.editor(tester);
      for (final e in {
        'code': 'A',
        'label': 'Duplicate',
        'min': '12',
      }.entries) {
        editor.fields[e.key]!.text = e.value;
        editor.change(e.key, e.value);
      }
      expect(editor.invalid, ScaleValidation.interval);
      await editor.submit();
      expect(f.writes, isEmpty);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();
      expect(editor.fields['label']!.text, 'Duplicate');
      editor.close();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(f.page.target, isNull);
      await f.close(tester);
    },
  );
  testWidgets('R046 preserves query and opens only the canonical route', (
    tester,
  ) async {
    final f = _Fixture()..path = '/configuration/other/grade-scales';
    await f.mount(tester, query: '?q=test&scale=none&x=a&x=b');
    expect(f.router.address.path, '/configuration/grade-scales');
    expect(f.router.address.queryParametersAll, {
      'q': ['test'],
      'scale': ['none'],
      'x': ['a', 'b'],
    });
    expect(f.paths, hasLength(1));
    await f.close(tester);
  });
}

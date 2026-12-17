import 'support/feature_fields.dart';
import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/features/academic_calendar/academic_calendar_page.dart';
import 'package:edaya_staff/features/academic_calendar/academic_calendar_service.dart';
import 'package:edaya_staff/features/academic_calendar/academic_catalog.dart';
import 'package:edaya_staff/features/academic_calendar/calendar_editor_controller.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/settings_controller.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:levit_flutter/levit_testing.dart';

const _path = '/configuration/academic';
const _create = (action: CalendarAction.create, id: null);
const _fields = (
  name: 'New year',
  shortName: 'Next',
  start: '2027-09-01',
  end: '2028-07-02',
  type: null,
);
Json _year({String id = 'current', String status = 'draft'}) => {
  'id': id,
  'schoolId': 'school',
  'name': 'Test year',
  'shortName': 'Test',
  'startDate': '2026-09-01T01:00:00Z',
  'endDate': '2027-07-01T23:00:00Z',
  'status': status,
};
Json _period({String id = 'term', bool published = false}) => {
  'id': id,
  'schoolId': 'school',
  'academicYearId': 'current',
  'name': 'Fall term',
  'startDate': '2026-09-01T01:00:00Z',
  'endDate': '2026-12-19T23:00:00Z',
  'type': 'semester',
  'isPublished': published,
};

class _Session extends StaffSession {
  _Session(this.active) : super(AuthClient(baseUrl: 'http://127.0.0.1:14984'));
  Workspace? active;
  @override
  Workspace? get work => active;
  @override
  AuthUser? get account => active?.account;
  final _state = LxVar(Admission.ready);
  @override
  LxReadable<Admission> get admission => _state.asReadable;
}

class _Settings extends SettingsController {
  @override
  String get language => 'en';
  @override
  void selectLanguage(String code) {}
}

class _Shell extends ShellDataController {
  _Shell(super.session, super.work);
  @override
  Future<void> refresh() async {}
  bool fail = false;
  VoidCallback? onRefresh;
  int attempts = 0;
  @override
  Future<void> refreshAcademicContext() async {
    attempts++;
    if (fail) throw ApiError(503, null);
    onRefresh?.call();
  }
}

class _Fixture implements Transport {
  _Fixture({
    bool configure = true,
    bool manage = true,
    List<Json>? years,
    List<Json>? periods,
  }) {
    final member = Membership({
      'schoolId': 'school',
      'actorId': 'owner',
      'schoolName': 'School',
    });
    final entries = years ?? [_year()];
    work = Workspace(
      member,
      {
        'school': {'id': 'school'},
        'years': entries,
        'periods': periods ?? [_period()],
      },
      entries.firstOrNull,
      EffectiveGrantsResponse(
        kind: 'staff',
        actorId: 'owner',
        schoolId: 'school',
        assuranceLevel: 'basic',
        grants: [
          for (final grant in [
            'WORKSPACE_ACCESS',
            'ACADEMIC_CATALOG_READ',
            if (configure) 'SCHOOL_CONFIGURE',
            if (manage) 'SCHOOL_LIFECYCLE_MANAGE',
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
  final lifecycle = LevitScopeLifecycleController();
  late Workspace work;
  late _Session session;
  late _Shell shell;
  late StaffRouter router;
  final writes = <Json>[];
  Json fresh = _year();
  Completer<void>? delay;
  int? failAt;
  int _counter = 0;

  @override
  Future<T> request<T>(
    String method,
    String path, {
    TransportRequestOptions? options,
  }) async {
    if (method == 'GET') {
      await delay?.future;
      return fresh as T;
    }
    final data = options!.body as Json;
    writes.add(data);
    await delay?.future;
    if (failAt == writes.length) throw ApiError(503, null);
    return data as T;
  }

  AcademicCalendarService service([bool Function()? current]) =>
      AcademicCalendarService(
        work,
        current ?? () => true,
        () => 'generated-${++_counter}',
      );
  AcademicCatalog get catalog => AcademicCatalog(work);

  Future<void> open(
    WidgetTester tester, {
    String path = _path,
    bool narrow = false,
  }) async {
    await tester.pumpWidget(
      LScope(
        lifecycle: lifecycle,
        configure: (scope) {
          session = scope.put<StaffSession>(() => _Session(work)) as _Session;
          scope.put<SettingsController>(_Settings.new);
          shell =
              scope.put<ShellDataController>(() => _Shell(session, work))
                  as _Shell;
          router = scope.put(
            () => StaffRouter(
              session,
              Scaffold(body: AcademicCalendarPage(work)),
              path,
            ),
          );
        },
        child: Builder(
          builder: (context) => MaterialApp.router(
            theme: edayaWebTheme(dark: false),
            routerConfig: context.levit.find<StaffRouter>().router,
            builder: (context, child) => narrow
                ? MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: const TextScaler.linear(2)),
                    child: child!,
                  )
                : child!,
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

Future<void> _tap(WidgetTester tester, String name) async {
  final target = find.text(name).last;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => initializeDateFormatting('en'));
  test('published, archived, period and parent lifecycle restrictions', () {
    final f = _Fixture(
      years: [
        _year(),
        _year(id: 'archive', status: 'archived'),
        _year(id: 'live', status: 'published'),
      ],
      periods: [_period(published: true)],
    );
    CalendarIssue? reason(CalendarAction a, String id) =>
        f.catalog.locked((action: a, id: id));
    expect(reason(CalendarAction.editYear, 'archive'), CalendarIssue.archived);
    expect(
      reason(CalendarAction.publishYear, 'current'),
      CalendarIssue.alreadyPublished,
    );
    expect(
      reason(CalendarAction.deleteYear, 'current'),
      CalendarIssue.removePeriods,
    );
    expect(
      reason(CalendarAction.archiveYear, 'current'),
      CalendarIssue.needPublished,
    );
    expect(
      reason(CalendarAction.editPeriod, 'missing'),
      CalendarIssue.unavailable,
    );
    expect(
      reason(CalendarAction.publishPeriod, 'term'),
      CalendarIssue.needDraft,
    );
    expect(
      reason(CalendarAction.deletePeriod, 'term'),
      CalendarIssue.needDraft,
    );
    expect(reason(CalendarAction.archiveYear, 'live'), isNull);
  });

  test(
    'civil dates enforce leap years, inclusive bounds, containment and overlap',
    () {
      final data = _Fixture().catalog;
      CalendarIssue? reason(String start, String end, {bool year = false}) =>
          data.validate(
            (
              action: year
                  ? CalendarAction.editYear
                  : CalendarAction.createPeriod,
              id: 'current',
            ),
            (
              name: 'Item',
              shortName: 'Item',
              start: start,
              end: end,
              type: 'other',
            ),
          );
      expect(reason('2027-02-29', '2027-03-01'), CalendarIssue.dates);
      expect(reason('2026-08-01', '2026-08-05'), CalendarIssue.outside);
      expect(reason('2026-12-19', '2026-12-31'), CalendarIssue.overlap);
      expect(reason('2026-12-20', '2026-12-31'), isNull);
      expect(
        reason('2026-09-02', '2027-07-01', year: true),
        CalendarIssue.excludes,
      );
      expect(defaultTerms('2028-02-29', '2028-03-01').map((p) => p.start), [
        '2028-02-29',
        '2028-03-01',
      ]);
      expect(defaultTerms('2027-09-01', '2028-07-02').map((p) => p.end), [
        '2027-12-19',
        '2028-04-03',
        '2028-07-02',
      ]);
    },
  );

  test(
    'year creates distinct terms, stops after partial failure, never retries prior writes',
    () async {
      final f = _Fixture()..failAt = 3;
      final result = await f.service().commit(f.catalog, _create, _fields);
      expect(result.incomplete, isTrue);
      expect(f.writes.length, 3);
      expect(f.writes.map((r) => r['id']).toSet().length, 3);
      expect(f.writes.last['academicYearId'], result.year);
      expect(f.writes.last['isPublished'], isFalse);
    },
  );

  test(
    'read before edit preserves timestamps and rejects stale or cross-school responses',
    () async {
      final f = _Fixture();
      const edit = (action: CalendarAction.editYear, id: 'current');
      const fields = (
        name: 'New',
        shortName: 'New',
        start: '2026-09-01',
        end: '2027-07-01',
        type: null,
      );
      await f.service().commit(f.catalog, edit, fields);
      expect(f.writes.single['startDate'], f.fresh['startDate']);
      expect(f.writes.single['endDate'], f.fresh['endDate']);
      f.fresh['schoolId'] = 'elsewhere';
      await expectLater(
        f.service().commit(f.catalog, edit, fields),
        throwsA(CalendarIssue.unavailable),
      );
      f.fresh = _year()..['name'] = 'Updated';
      await expectLater(
        f.service().commit(f.catalog, edit, fields),
        throwsA(CalendarIssue.conflict),
      );
      f.delay = Completer<void>();
      var current = true;
      final pending = f.service(() => current).commit(f.catalog, edit, fields);
      current = false;
      f.delay!.complete();
      await expectLater(pending, throwsA(CalendarIssue.denied));
      expect(f.writes.length, 1);
    },
  );

  testWidgets('denied deep links close and preserve unrelated filters', (
    tester,
  ) async {
    final f = _Fixture(configure: false, manage: false);
    await f.open(
      tester,
      path: '$_path?modal=edit-year&modalTarget=current&tag=a&tag=b&year=wrong',
    );
    expect(f.router.address.queryParameters['year'], 'current');
    expect(f.router.address.queryParameters['modal'], isNull);
    expect(f.router.address.queryParametersAll['tag'], ['a', 'b']);
    expect(find.text('Add year'), findsNothing);
    expect(find.text('Fall term'), findsOneWidget);
    expect(f.writes, isEmpty);
    await f.close(tester);
  });
  testWidgets(
    'filters use history, include reset, and collapse remains explicit',
    (tester) async {
      final f = _Fixture();
      await f.open(tester);
      await tester.enterText(find.byType(TextField), 'absent');
      await tester.pump(const Duration(milliseconds: 280));
      await tester.pumpAndSettle();
      expect(f.router.address.queryParameters['q'], 'absent');
      await _tap(tester, 'Filter');
      await _tap(tester, 'All statuses');
      await _tap(tester, 'Published');
      await tester.tap(find.byTooltip('Reset filters'));
      await tester.pumpAndSettle();
      expect(f.router.address.queryParameters['q'], 'absent');
      expect(find.byTooltip('Reset filters'), findsNothing);
      await tester.enterText(find.byType(TextField), '');
      await tester.pump(const Duration(milliseconds: 280));
      await tester.pumpAndSettle();
      expect(f.router.address.queryParameters['q'], isNull);
      await _tap(tester, 'Test year');
      expect(f.router.address.queryParameters['year'], 'none');
      expect(find.text('Fall term'), findsNothing);
      await f.close(tester);
    },
  );
  testWidgets(
    'dirty escape and save with refresh retry never repeat the command',
    (tester) async {
      final f = _Fixture();
      await f.open(tester, path: '$_path?modal=create');
      final c = tester
          .element(featureFields.first)
          .levit
          .find<CalendarEditorController>();
      await tester.enterText(featureFields.at(2), 'New custom name');
      await tester.pumpAndSettle();
      expect(c.fields.shortName, 'New custom name');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await _tap(tester, 'Keep editing');
      f.shell.fail = true;
      f.delay = Completer<void>();
      final first = c.submit();
      await tester.pump();
      await c.submit();
      expect(f.writes.length, 1);
      f.delay!.complete();
      await first;
      await tester.pumpAndSettle();
      expect(f.writes.length, 4);
      expect(find.text('Retry'), findsOneWidget);
      f.shell.fail = false;
      await _tap(tester, 'Retry');
      expect(f.shell.attempts, 2);
      expect(f.writes.length, 4);
      expect(find.text('Retry'), findsNothing);
      await f.close(tester);
    },
  );
  testWidgets(
    'deleted period returns focus to its year without using a disposed row',
    (tester) async {
      final f = _Fixture();
      await f.open(tester);
      await tester.tap(find.byTooltip('Actions for Fall term'));
      await tester.pumpAndSettle();
      await _tap(tester, 'Delete period');
      f.shell.onRefresh = () => f.work.catalog['periods'] = <Json>[];
      await _tap(tester, 'Delete period');
      expect(find.text('No periods yet.'), findsOneWidget);
      expect(f.writes.single, {'id': 'term'});
      expect(tester.takeException(), isNull);
      await f.close(tester);
    },
  );
  testWidgets('Escape dismisses action and filter menus immediately', (
    tester,
  ) async {
    final f = _Fixture();
    await f.open(tester);
    await tester.tap(find.byTooltip('Actions for Test year'));
    await tester.pumpAndSettle();
    expect(find.text('Edit year'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Edit year'), findsNothing);
    await tester.tap(find.text('Filter'));
    await tester.pumpAndSettle();
    expect(find.text('All statuses'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('All statuses'), findsNothing);
    expect(find.text('Published'), findsNothing);
    expect(find.text('Filter'), findsOneWidget);
    await f.close(tester);
  });
  testWidgets(
    '320px at 200% text, period type, dirty skip and focus restoration',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 850));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final f = _Fixture();
      await f.open(
        tester,
        narrow: true,
        path: '$_path?modal=create-period&modalTarget=current',
      );
      final c = tester
          .element(featureFields.first)
          .levit
          .find<CalendarEditorController>();
      expect(c.fields.type, 'semester');
      await _tap(tester, 'Cancel');
      expect(find.text('Fall term'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await f.close(tester);
    },
  );
}

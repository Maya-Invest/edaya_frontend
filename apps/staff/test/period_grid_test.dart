import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/settings_controller.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';

import 'package:edaya_staff/features/period_grid/period_grid_page.dart';
import 'package:edaya_staff/features/period_grid/period_grid_controller.dart';
import 'package:edaya_staff/features/period_grid/period_timeline_controller.dart';
import 'package:edaya_staff/features/period_grid/period_editor_controller.dart';
import 'package:edaya_staff/features/period_grid/period_definition.dart';

const _path = '/configuration/period-grid';
const _wizard =
    '$_path?year=y&modal=period-def-wizard&modalTarget=y&modalStep=preview';
Json _slot(
  String id, {
  String school = 'school',
  String year = 'y',
  String day = 'monday',
  String start = '08:00',
  String end = '08:45',
}) => {
  'id': id,
  'schoolId': school,
  'academicYearId': year,
  'name': id,
  'order': 1,
  'dayOfWeek': day,
  'startTime': start,
  'endTime': end,
  'isBreak': false,
  'isTeachingSlot': true,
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

class _Fixture implements Transport {
  _Fixture({bool configure = true}) {
    final member = Membership({
      'schoolId': 'school',
      'actorId': 'owner',
      'schoolName': 'School',
    });
    final entries = <Json>[
      for (final id in ['y', 'other'])
        {
          'id': id,
          'schoolId': 'school',
          'name': id,
          'startDate': '2026-08-01',
          'status': 'draft',
        },
    ];
    work = Workspace(
      member,
      {
        'school': {'id': 'school'},
        'years': entries,
      },
      entries.first,
      EffectiveGrantsResponse(
        kind: 'staff',
        actorId: 'owner',
        schoolId: 'school',
        assuranceLevel: 'basic',
        grants: [
          for (final grant in [
            'WORKSPACE_ACCESS',
            'SCHOOL_STRUCTURE_READ',
            if (configure) 'SCHOOL_CONFIGURE',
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
  late StaffRouter router;
  final writes = <Json>[];
  List<Json> records = [
    _slot('First'),
    _slot('Second', start: '09:00', end: '09:45'),
    _slot('Weekend', year: 'other', day: 'saturday'),
  ];
  Completer<void>? delay;
  int? failAt;
  bool failRead = false;
  String writeSchool = 'school';
  @override
  Future<T> request<T>(
    String method,
    String path, {
    TransportRequestOptions? options,
  }) async {
    final data = options!.body as Json;
    if (path == '/core/entities/period-definitions/list') {
      expectSync(data['schoolId'], 'school');
      if (failRead) throw ApiError(503, null);
      return records as T;
    }
    writes.add(data);
    await delay?.future;
    if (failAt == writes.length) throw ApiError(503, null);
    return {...data, 'schoolId': writeSchool} as T;
  }

  PeriodGridController controller(WidgetTester tester) => tester
      .element(find.byType(SingleChildScrollView).first)
      .levit
      .find<PeriodGridController>();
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

          router = scope.put(
            () => StaffRouter(
              session,
              Scaffold(body: PeriodGridPage(work)),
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
  test('four presets, half-day rule, break mapping and canonical names', () {
    expect(templateFor(Preset.secondary).length, 11);
    expect(templateFor(Preset.morning).length, 6);
    expect(templateFor(Preset.blank).single.label, isEmpty);
    final rows = expandTemplate(
      'y',
      {Weekday.wednesday, Weekday.monday},
      {Weekday.wednesday},
      templateFor(Preset.wednesday),
    );
    expect(rows.length, 22);
    expect(rows.first.time.day, Weekday.monday);
    expect(rows.where((s) => s.teaching).length, 13);
    expect(rows.where((s) => s.rest && s.teaching), isEmpty);
    expect(slotName('Period 10'), 'Période 10');
    expect(slotName('Lunch break'), 'Pause déjeuner');
    expect(minutes('24:00'), isNull);
    expect(minutes('09:60'), isNull);
    expect(snap(482), 480);
    expect(snap(483), 485);
  });

  test('touching edges and additive lanes group concurrent periods only', () {
    final a = PeriodSlot.read(_slot('a'), 'school');
    final b = PeriodSlot.read(_slot('b'), 'school');
    final c = PeriodSlot.read(
      _slot('c', start: '08:45', end: '09:30'),
      'school',
    );
    expect(overlaps(a.time, c.time), isFalse);
    final lanes = placeSlots([a, b, c]);
    expect(lanes.map((s) => s.count), [2, 2, 1]);
    expect(lanes.map((s) => s.lane), [0, 1, 0]);
  });

  testWidgets(
    'read-only direct wizard closes, year is local, populated weekends stay visible',
    (tester) async {
      final f = _Fixture(configure: false);
      await f.open(tester, path: '$_wizard&extra=kept');
      final c = f.controller(tester);
      expect(c.editable, isFalse);
      expect(f.router.address.queryParameters['modal'], isNull);
      expect(f.router.address.queryParameters['extra'], 'kept');
      expect(find.text('Quick setup'), findsNothing);
      c.selectYear('other');
      await tester.pumpAndSettle();
      expect(c.visible.single.label, 'Weekend');
      expect(c.days.contains(Weekday.saturday), isTrue);
      expect(c.days.contains(Weekday.sunday), isFalse);
      expect(f.work.yearId, 'y');
      expect(f.writes, isEmpty);
      await f.close(tester);
    },
  );

  testWidgets(
    'failed read retry, move conflict, failed response rollback and stale school',
    (tester) async {
      final f = _Fixture()..failRead = true;
      await f.open(tester);
      f.failRead = false;
      await _tap(tester, 'Retry');
      final c = f.controller(tester);
      final item = c.visible.first;
      await c.move(item, (day: Weekday.monday, start: 480, end: 545));
      expect(c.issue, PeriodIssue.overlap);
      expect(f.writes, isEmpty);
      f.failAt = 1;
      const moved = (day: Weekday.monday, start: 485, end: 530);
      await c.move(item, moved);
      expect(c.issue, PeriodIssue.failed);
      expect(c.find('First'), same(item));
      f.writeSchool = 'foreign';
      await c.move(item, moved);
      expect(c.find('First'), same(item));
      f.writeSchool = 'school';
      f.delay = Completer<void>();
      final active = c.move(item, moved);
      await tester.pump();
      await c.move(item, moved);
      expect(f.writes.length, 3);
      f.session.active = null;
      f.delay!.complete();
      await active;
      expect(c.find('First'), same(item));
      await f.close(tester);
    },
  );

  testWidgets(
    'drag and keyboard previews snap to five minutes, cancel and reject overlap',
    (tester) async {
      final f = _Fixture();
      await f.open(tester);
      final c = f.controller(tester);
      final timeline = tester
          .element(find.text('First'))
          .levit
          .find<PeriodTimelineController>();
      final g = WeekGeometry(700, c.days, c.visible, 1);
      final slot = c.find('First')!;
      final box = g.rect(slot.time);
      timeline.start(g, box.center);
      timeline.update(box.center + const Offset(140, 8));
      expect(timeline.preview, (day: Weekday.tuesday, start: 485, end: 530));
      timeline.cancel();
      expect(f.writes, isEmpty);
      timeline.start(g, box.bottomCenter - const Offset(0, 4));
      timeline.update(box.bottomCenter + const Offset(0, 4));
      timeline.finish();
      await tester.pumpAndSettle();
      expect(f.writes.single['endTime'], '08:50');
      timeline.adjust(c.find('First')!, 5, shift: true);
      await tester.pumpAndSettle();
      expect(f.writes.last['startTime'], '08:05');
      timeline.adjust(c.find('First')!, 10);
      await tester.pumpAndSettle();
      expect(c.issue, PeriodIssue.overlap);
      expect(f.writes.length, 2);
      await f.close(tester);
    },
  );

  testWidgets(
    'wizard entry resets to preset, half-days and partial batch never duplicate writes',
    (tester) async {
      final f = _Fixture()..failAt = 3;
      await f.open(tester, path: _wizard);
      expect(f.router.address.queryParameters['modalStep'], 'preset');
      await _tap(tester, 'Wednesday afternoon off');
      await _tap(tester, 'Next');
      expect(f.router.address.queryParameters['modalStep'], 'tweak');
      final c = tester
          .element(find.byType(TextField).first)
          .levit
          .find<PeriodEditorController>();
      expect(c.half, {Weekday.wednesday});
      c.toggleDay(Weekday.wednesday);
      expect(c.half, isEmpty);
      c.addRow();
      expect(c.rows.length, 12);
      c.removeRow(11);
      await c.submit();
      await tester.pumpAndSettle();
      expect(c.step, SetupStep.preview);
      expect(c.canSave, isFalse);
      c.accept(true);
      await c.submit();
      await tester.pumpAndSettle();
      final grid = f.controller(tester);
      expect(grid.issue, PeriodIssue.partial);
      expect(grid.done, 2);
      expect(f.writes.length, 3);
      expect(grid.visible.length, 4);
      expect(f.router.address.queryParameters['modal'], isNull);
      await f.close(tester);
    },
  );

  testWidgets(
    'draw to create, break overrides teaching and dirty exit is guarded',
    (tester) async {
      final f = _Fixture();
      await f.open(tester);
      final grid = f.controller(tester);
      grid.draw((day: Weekday.tuesday, start: 610, end: 665));
      await tester.pumpAndSettle();
      final c = tester
          .element(find.byType(TextField).first)
          .levit
          .find<PeriodEditorController>();
      expect(c.single.time.start, 610);
      expect(c.single.time.day, Weekday.tuesday);
      c.inputs.single.label.text = 'Break';
      c.setBreak(0, true);
      await tester.pumpAndSettle();
      await _tap(tester, 'Cancel');
      await _tap(tester, 'Keep editing');
      await c.submit();
      await tester.pumpAndSettle();
      expect(f.writes.single['isTeachingSlot'], isFalse);
      expect(f.writes.single['isBreak'], isTrue);
      expect(f.writes.single['name'], 'Récréation');
      expect(f.writes.single['shortName'], 'Récréation');
      await f.close(tester);
    },
  );

  testWidgets('320px at 200% text wraps controls, wizard and single-day view', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 840));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final f = _Fixture();
    await f.open(tester, narrow: true);
    expect(tester.takeException(), isNull);
    await _tap(tester, 'Add slot');
    expect(tester.takeException(), isNull);
    await _tap(tester, 'Cancel');
    await tester.ensureVisible(find.byTooltip('Table actions'));
    await tester.tap(find.byTooltip('Table actions'));
    await tester.pumpAndSettle();
    await _tap(tester, 'Quick setup');
    await _tap(tester, 'Next');
    expect(tester.takeException(), isNull);
    await f.close(tester);
  });
}

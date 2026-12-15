import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/features/school_profile/timetable/school_timetable_controller.dart';
import 'package:edaya_staff/features/school_profile/timetable/school_timetable_settings.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';

const _path = '/configuration/school';
const _ids = 'timetablePreferredPeriodDefinitionIds';
const _mode = 'timetableGenerationMode';
const _gap = 'timetableMinDayGapSameSubject';
const _min = 'timetableMinPeriodSpan';
const _max = 'timetableMaxPeriodSpan';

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

class _Host extends LView<StaffRouter> {
  const _Host(this.fixture);
  final _Fixture fixture;
  @override
  Widget buildView(BuildContext context, StaffRouter controller) => Scaffold(
    body: SingleChildScrollView(
      child: SchoolTimetableSettings(
        work: fixture.work,
        school: fixture.school,
        editing:
            controller.address.queryParameters['modal'] == 'timetable-settings',
        save: fixture.save,
        cancel: () => controller.open(Uri.parse(_path)),
      ),
    ),
  );
}

class _Fixture implements Transport {
  final lifecycle = LevitScopeLifecycleController();
  late Workspace work;
  late _Session session;
  late StaffRouter router;
  Json school = {
    'id': 'school',
    _ids: ['missing', 'tue'],
    _mode: 'weekly',
    _max: 2,
    _gap: 1,
    _min: 1,
  };
  final writes = <Json>[];
  final reads = <Json>[];
  String periodSchool = 'school';
  Completer<void>? hold;
  Completer<bool>? result;
  bool paginate = false;

  @override
  Future<T> request<T>(
    String method,
    String path, {
    TransportRequestOptions? options,
  }) async {
    expectSync(path, '/core/entities/period-definitions/list');
    final query = options!.body as Json;
    reads.add(query);
    await hold?.future;
    Json row(String id, String day, String year) => {
      'schoolId': periodSchool,
      'id': id,
      'dayOfWeek': day,
      'academicYearId': year,
      'name': 'Break',
      'startTime': '11:00',
      'endTime': '11:30',
      'isBreak': true,
    };
    if (paginate && query[r'$offset'] == 0) {
      return List.generate(100, (i) => row('earlier-$i', 'monday', 'prior'))
          as T;
    }
    return [row('mon', 'monday', 'current'), row('tue', 'tuesday', 'current')]
        as T;
  }

  Future<bool> save(Json patch) async {
    writes.add(patch);
    if (result != null && !await result!.future) return false;
    school = {...school, ...patch};
    router.open(Uri.parse(_path));
    return true;
  }

  Future<void> open(
    WidgetTester tester, {
    bool edit = true,
    bool manage = true,
    bool narrow = false,
  }) async {
    final member = Membership({
      'actorId': 'staff',
      'schoolId': 'school',
      'schoolName': 'School',
    });
    work = Workspace(
      member,
      {
        'years': [
          for (final id in ['prior', 'current'])
            {'id': id, 'name': id, 'schoolId': 'school'},
        ],
      },
      {'id': 'current'},
      EffectiveGrantsResponse(
        kind: 'staff',
        actorId: 'staff',
        schoolId: 'school',
        assuranceLevel: 'basic',
        grants: [
          if (manage)
            const ActionGrant(
              permission: 'SCHOOL_LIFECYCLE_MANAGE',
              scopes: [SchoolGrantScope()],
              source: GrantSource.owner,
            ),
        ],
      ),
      SchoolClient(this),
      const AuthUser(id: 'u', email: 'a@example.test'),
      [member],
    );
    await tester.pumpWidget(
      LScope(
        lifecycle: lifecycle,
        configure: (scope) {
          session = scope.put<StaffSession>(() => _Session(work)) as _Session;
          router = scope.put(
            () => StaffRouter(
              session,
              _Host(this),
              edit ? '$_path?modal=timetable-settings' : _path,
            ),
          );
        },
        child: Builder(
          builder: (context) => MaterialApp.router(
            theme: edayaWebTheme(dark: false),
            routerConfig: context.levit.find<StaffRouter>().router,
            builder: (ctx, child) => narrow
                ? MediaQuery(
                    data: MediaQuery.of(
                      ctx,
                    ).copyWith(textScaler: const TextScaler.linear(2)),
                    child: child!,
                  )
                : child!,
          ),
        ),
      ),
    );
    if (hold == null) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await closeScopeLifecycleInTest(
      lifecycle,
      pump: tester.pump,
      runAsync: tester.runAsync,
    );
  }

  SchoolTimetableController controller(WidgetTester tester) => tester
      .element(find.byType(TextField).first)
      .levit
      .find<SchoolTimetableController>();
}

Future<void> _tap(WidgetTester tester, String label) async {
  final target = find.text(label);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('summary and denied editing have no controls or period request', (
    tester,
  ) async {
    for (final edit in [false, true]) {
      final f = _Fixture();
      await f.open(tester, edit: edit, manage: !edit);
      expect(f.reads, isEmpty);
      expect(find.text('Weekly'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(Checkbox), findsNothing);
      await f.close(tester);
    }
  });
  testWidgets(
    'preserves all years, breaks and missing IDs and closes after exactly one save',
    (tester) async {
      final f = _Fixture()..paginate = true;
      await f.open(tester);
      expect(f.reads, [
        for (final n in [0, 100])
          {'schoolId': 'school', r'$offset': n, r'$limit': 100},
      ]);
      expect(find.text('Monday · prior'), findsOneWidget);
      expect(
        find.textContaining('Unavailable periods kept (1)'),
        findsOneWidget,
      );
      await _tap(tester, 'Monday · current');
      await _tap(tester, 'Break · 11:00–11:30');
      await _tap(tester, 'Flexible');
      await _tap(tester, 'Reject schedule conflicts');
      await tester.enterText(find.byKey(const ValueKey(_gap)), '0');
      await tester.pumpAndSettle();
      final c = f.controller(tester);
      expect(c.canSave, isTrue);
      f.result = Completer<bool>();
      final pending = c.submit(f.save);
      await tester.pump();
      await c.submit(f.save);
      expect(f.writes.single, {
        'enforceScheduleConflicts': true,
        'timetableEnforceWorkloadFulfillment': true,
        'timetableExcludeBreakSlots': true,
        'timetableAllowUnassignedTeacherPlacements': false,
        'timetableUseHomeroomTeacherFallback': false,
        _gap: 0,
        _min: 1,
        _max: 2,
        _mode: 'free',
        _ids: ['missing', 'tue', 'mon'],
      });
      f.result!.complete(true);
      await pending;
      await tester.pumpAndSettle();
      expect(f.router.address.toString(), _path);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Flexible'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      await f.close(tester);
    },
  );
  testWidgets('invalid values and reversed span cannot be submitted', (
    tester,
  ) async {
    final f = _Fixture();
    await f.open(tester);
    final c = f.controller(tester);
    for (final text in ['', '-1', '0', '1.2', '4294967296', '3']) {
      await tester.enterText(find.byKey(const ValueKey(_min)), text);
      await tester.pumpAndSettle();
      expect(c.canSave, isFalse);
      await c.submit(f.save);
    }
    expect(find.textContaining('Maximum must'), findsOneWidget);
    expect(f.writes, isEmpty);
    await tester.enterText(find.byKey(const ValueKey(_max)), '3');
    await tester.pumpAndSettle();
    expect(c.canSave, isTrue);
    await f.close(tester);
  });
  testWidgets('retry after foreign periods and discard after failed write', (
    tester,
  ) async {
    final f = _Fixture()..periodSchool = 'other';
    await f.open(tester);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.textContaining('Monday'), findsNothing);
    f.periodSchool = 'school';
    await _tap(tester, 'Retry');
    await _tap(tester, 'Clear all');
    final c = f.controller(tester);
    f.result = Completer<bool>();
    final pending = c.submit(f.save);
    await tester.pump();
    final guard = f.router.canLeave(Uri.parse(_path));
    f.result!.complete(false);
    await pending;
    expect(await guard, isFalse);
    expect(c.dirty, isTrue);
    expect(f.writes.single[_ids], isEmpty);
    await tester.pumpAndSettle();
    await _tap(tester, 'Cancel');
    await _tap(tester, 'Keep editing');
    expect(c.dirty, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await _tap(tester, 'Discard');
    expect(f.router.address.toString(), _path);
    await f.close(tester);
  });
  testWidgets('ignores late period results after workspace replacement', (
    tester,
  ) async {
    final f = _Fixture()..hold = Completer<void>();
    await f.open(tester);
    final c = f.controller(tester);
    c.setMode('free');
    f.session.active = null;
    f.hold!.complete();
    await tester.pump();
    expect(c.periods, isA<LxWaiting<Choices>>());
    await c.submit(f.save);
    expect(f.writes, isEmpty);
    await f.close(tester);
  });
  testWidgets('320px and 200% text wrap visible controls', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 850));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final f = _Fixture();
    await f.open(tester, narrow: true);
    await _tap(tester, 'Monday · current');
    await _tap(tester, 'Break · 11:00–11:30');
    expect(tester.takeException(), isNull);
    await f.close(tester);
  });
}

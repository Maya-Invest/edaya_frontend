import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:edaya_admin/main.dart';
import 'package:edaya_admin/design/edaya.dart';
import 'package:edaya_admin/session.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_auth/edaya_auth.dart' show AuthClient;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syncfusion_flutter_calendar/calendar.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:syncfusion_localizations/syncfusion_localizations.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'admin_test.dart' show Fixture, account;

class _AdminSamples extends Fixture {
  @override
  Future<T> request<T>(
    String method,
    String path, {
    TransportRequestOptions? options,
  }) async {
    const date = '2026-12-14T14:20:00Z';
    const expires = '2027-01-14T14:20:00Z';
    if (path.endsWith('/authorization/permission-catalog')) {
      return <String, dynamic>{
            'items': <Json>[
              {'permission': 'school.summary', 's2sAccess': 'read'},
              {'permission': 'school.structure', 's2sAccess': 'read'},
            ],
          }
          as T;
    }
    if (path.endsWith('/settings/get')) {
      return <String, dynamic>{
            'revision': 1,
            'notifySms': true,
            for (final section in settingsSections)
              for (final field in section['fields'])
                field['key'] as String: field['kind'] == 'number'
                    ? (field['key'] == 'profilePhotoMaxBytes' ? 1048576 : 7)
                    : true,
          }
          as T;
    }
    final sample = switch (path.replaceFirst('/core/platform/', '')) {
      'creation-invitations/list' => <Json>[
        {
          'email': 'direction@lilas.test',
          'status': 'pending',
          'delivery': 'sent',
          'expiresAt': expires,
        },
        {
          'email': 'administration@college-palmiers.test',
          'status': 'revoked',
          'delivery': 'failed',
          'expiresAt': date,
        },
      ],
      'support/list' => <Json>[
        {
          'subject': 'Invitation de la direction',
          'status': 'open',
          'priority': 'high',
        },
        {
          'subject': 'School account access',
          'status': 'in-progress',
          'priority': 'normal',
        },
      ],
      'support/grants' => <Json>[
        {
          'caseId': 'CASE-1042',
          'operatorId': 'a',
          'status': 'approved',
          'expiresAt': expires,
          'actions': <String>[],
        },
        {
          'caseId': 'CASE-1043',
          'operatorId': 'ops-team',
          'status': 'revoked',
          'expiresAt': date,
        },
      ],
      'activity/list' => <Json>[
        {
          'action': 'school.invitation.create',
          'actorId': 'ops-team',
          'outcome': 'succeeded',
          'createdAt': date,
        },
        {
          'action': 'integration.update',
          'actorId': 'ops-support',
          'outcome': 'denied',
          'createdAt': date,
        },
      ],
      'operations/list' => <Json>[
        {
          'kind': 'notification.dispatch',
          'status': 'failed',
          'attempts': 3,
          'retryable': true,
          'updatedAt': date,
        },
        {'kind': 'sync.enrollment', 'status': 'pending', 'attempts': 1},
      ],
      'notification-deliveries/list' => <Json>[
        for (final failed in [true, false])
          {
            'title': failed ? 'Invitation' : 'Réunion des familles',
            'status': failed ? 'failed' : 'pending',
            'createdAt': date,
            'channels': [
              {'channel': 'email'},
              {'channel': 'sms'},
            ],
          },
      ],
      'integrations/list' => <Json>[
        for (final active in [true, false])
          {
            'clientId': active ? 'campus-sync' : 'reporting',
            'keyPrefix': 'ed_test',
            'isActive': active,
            'requestCount': active ? 1842 : 12,
            'failureCount': active ? 3 : 0,
          },
      ],
      _ => null,
    };
    if (sample != null) {
      return <String, dynamic>{
            'items': <Json>[
              for (final (i, item) in sample.indexed)
                {'id': 'record-$i', 'schoolId': 'school-${i + 1}', ...item},
            ],
            'total': sample.length,
          }
          as T;
    }
    if (path.endsWith('/schools/with-organizations')) {
      return <String, dynamic>{
            'items': <Json>[
              for (final (index, name) in [
                'École des Lilas',
                'Collège des Palmiers',
                'École internationale des sciences et des arts',
                'Groupe scolaire du Lac',
              ].indexed)
                {
                  'name': name,
                  'id': 'school-$index',
                  'city': ['Abidjan', 'Bouaké', 'Daloa', 'Man'][index],
                  'country': 'CI',
                  'policy': {'active': index != 2},
                  'onboardingCompleted': index != 1,
                },
            ],
            'total': 4,
          }
          as T;
    }
    if (path.endsWith('/organizations/list')) {
      return <String, dynamic>{
            'items': <Json>[
              {'name': 'Groupe Horizon', 'id': 'org-1', 'revision': 1},
            ],
          }
          as T;
    }
    if (path.endsWith('/metrics/overview')) {
      return <String, dynamic>{
            'attention': {'jobs': 4, 'schools': 0, 'support': 12},
            'metrics': {
              'schools': 148,
              'humanActive7': 95,
              'humanActive30': 131,
              'machineRequests30': 127030,
              'asOf': '2026-12-14T12:00:00Z',
              'coverageStart': '2026-10-02',
              'invitationCohort': {
                'issued': 72,
                'converted': 51,
                'onboardingCompleted': 39,
              },
            },
          }
          as T;
    }
    if (path.endsWith('/metrics/deliveries')) {
      return <String, dynamic>{
            'from': '2026-12-08T00:00:00Z',
            'to': '2026-12-14T23:59:00Z',
            'daily': [
              for (final (i, total) in [
                120,
                180,
                145,
                240,
                206,
                280,
                216,
              ].indexed)
                <String, dynamic>{
                  'date': '2026-12-${(8 + i).toString().padLeft(2, "0")}',
                  'total': total,
                  'failed': i % 3,
                  'uncertain': i % 2,
                  'summaryOnly': 0,
                },
            ],
          }
          as T;
    }
    return super.request<T>(method, path, options: options);
  }
}

Future<void> capture(
  WidgetTester tester,
  GlobalKey boundary,
  String name,
) async {
  const output = String.fromEnvironment('ADMIN_CAPTURES');
  if (output.isNotEmpty) {
    final render =
        boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final img = await render.toImage();
      final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
      final file = File('$output/$name.png');
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(bytes!.buffer.asUint8List());
      img.dispose();
    });
  }
}

Rect inputFace(WidgetTester tester, Finder inner) {
  final box = InputDecorator.containerOf(tester.element(inner))!;
  return box.localToGlobal(Offset.zero) & box.size;
}

void checkList(WidgetTester tester, String page, String locale, int width) {
  final en = locale == 'en';
  final grid = find.byType(DeskDataGrid);
  // At 768 the rail leaves 656, four pixels short of five columns.
  final wide =
      (page == 'integrations' ? width >= 1179 : width >= 951) ||
      width == 768 &&
          const {'tenants', 'users', 'support', 'access'}.contains(page);
  expect(grid, wide ? findsOneWidget : findsNothing);
  final title = tester.getRect(find.byType(DeskPage));
  final edge = title.left + Desk.gutter(width.toDouble());
  if (wide) {
    final table = tester.getRect(grid);
    expect(table.left, closeTo(edge, 1));
    final sf = tester.widget<SfDataGrid>(find.byType(SfDataGrid));
    expect(sf.headerRowHeight, Desk.tableHead);
    expect(
      sf.rowHeight,
      const {'users', 'jobs'}.contains(page) ? Desk.row : Desk.detailedRow,
    );
    expect(sf.gridLinesVisibility, GridLinesVisibility.horizontal);
    expect(sf.headerGridLinesVisibility, GridLinesVisibility.horizontal);
    expect(sf.columns.last.width, closeTo(Desk.actions, .01));
    final firstHeader = find
        .descendant(
          of: find.byWidget(sf.columns.first.label),
          matching: find.byType(Text),
        )
        .first;
    final firstCell = find.byType(DeskGridCell).first;
    final text = find
        .descendant(of: firstCell, matching: find.byType(Text))
        .last;
    final style = DefaultTextStyle.of(tester.element(text)).style;
    expect(style.fontWeight, FontWeight.w600);
    expect(style.fontSize, 13);
    expect(tester.widget<Text>(firstHeader).style?.fontSize, 12);
    expect(tester.widget<Text>(firstHeader).style?.fontWeight, FontWeight.w500);
    expect(tester.getTopLeft(firstHeader).dx, closeTo(edge + Desk.inset, 1));
    expect(
      tester.getTopLeft(text).dx,
      closeTo(edge + Desk.inset + (page == 'users' ? 28 + Desk.related : 0), 1),
    );
    if (page == 'users') {
      final avatar = find
          .descendant(of: grid, matching: find.byType(CircleAvatar))
          .first;
      expect(tester.getTopLeft(avatar).dx, closeTo(edge + Desk.inset, 1));
    }
    final summary = tester.getRect(find.byType(DeskGridSummary));
    expect(summary.top, closeTo(table.bottom, 1));
    const output = String.fromEnvironment('ADMIN_CAPTURES');
    if (output.isNotEmpty && width == 1179) {
      // Pair the full screen with measured grid bounds for the comparison view.
      final file = File('$output/$page-$locale-$width-grid.json');
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(
        jsonEncode([
          table.left.round(),
          table.top.round(),
          table.width.round(),
          (summary.bottom - table.top).round(),
          sf.rowHeight.toInt(),
        ]),
      );
    }
    final head = tester.getRect(
      find.descendant(of: grid, matching: find.text('Actions')),
    );
    expect(head.center.dy, closeTo(table.top + Desk.tableHead / 2, 1));
    final count = find.textContaining(
      en ? RegExp(r'^\d+ records?$') : RegExp(r'^\d+ résultats?$'),
    );
    expect(tester.getRect(count).left, closeTo(edge + Desk.inset, 1));
    if (page != 'access') {
      final label = page == 'operations'
          ? (en ? 'Inspect' : 'Consulter')
          : (en ? 'View' : 'Voir');
      expect(
        tester.getRect(find.text(label).first).left,
        closeTo(head.left, 1),
      );
    }
    if (page == 'support') {
      final badges = find.descendant(
        of: grid,
        matching: find.byType(DeskStatus),
      );
      for (final i in [0, 2]) {
        final upper = tester.getRect(badges.at(i));
        final lower = tester.getRect(badges.at(i + 1));
        expect(lower.left, closeTo(upper.left, .1));
        expect(lower.top - upper.bottom, closeTo(Desk.micro, .1));
      }
    }
    if (page == 'integrations') {
      for (final (title, value) in [
        (en ? 'Requests' : 'Requêtes', '1842'),
        (en ? 'Failures' : 'Échecs', '3'),
      ]) {
        expect(
          tester.getRect(find.text(title)).right,
          closeTo(tester.getRect(find.text(value)).right, 1),
        );
      }
    }
    if (page == 'jobs') {
      final heading = tester.getRect(find.text(en ? 'Attempts' : 'Tentatives'));
      expect(tester.getRect(find.text('3')).right, closeTo(heading.right, 1));
    }
  } else if (page != 'access') {
    final label = page == 'operations'
        ? (en ? 'Inspect' : 'Consulter')
        : (en ? 'View' : 'Voir');
    expect(tester.getRect(find.text(label).first).left, closeTo(edge, 1));
  }
  if (page == 'integrations') {
    final fields = find.byType(EditableText);
    final query = inputFace(tester, fields.first);
    final lookup = inputFace(tester, fields.last);
    expect(query.height, closeTo(Desk.target, .5));
    expect(lookup.height, closeTo(query.height, .5));
    if (width >= 768) {
      expect(lookup.top, closeTo(query.top, .5));
      expect(lookup.left - query.right, closeTo(Desk.related, .5));
    } else {
      expect(lookup.left, query.left);
      expect(lookup.right, query.right);
      expect(lookup.top - query.bottom, closeTo(Desk.group, .5));
    }
  }
}

void checkFilterFields(WidgetTester tester) {
  final panel = find.byType(DeskPanel);
  final bounds = tester.getRect(panel);
  final fields = [
    for (final finder in [
      find.byType(EditableText),
      find.byIcon(Icons.arrow_drop_down),
    ])
      for (var i = 0; i < finder.evaluate().length; i++)
        inputFace(tester, finder.at(i)),
  ];
  expect(fields.length, greaterThanOrEqualTo(4));
  final grid = find.byType(DeskDataGrid);
  if (grid.evaluate().isNotEmpty) {
    final table = tester.getRect(grid);
    expect(bounds.left, closeTo(table.left, .5));
    expect(bounds.right, closeTo(table.right, .5));
  }
  expect(fields.first.left, closeTo(bounds.left + Desk.group, .5));
  for (final (index, rect) in fields.indexed) {
    expect(rect.height, closeTo(Desk.target, .5));
    expect(rect.width, closeTo(fields.first.width, .5));
    if (index == 0) continue;
    final prev = fields[index - 1];
    if ((rect.top - prev.top).abs() < .5) {
      expect(rect.left - prev.right, closeTo(Desk.related, .5));
    } else {
      expect(rect.top - prev.bottom, closeTo(Desk.group, .5));
      expect(rect.left, closeTo(fields.first.left, .5));
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final fonts =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final family in fonts) {
      final loader = FontLoader(family['family']);
      for (final face in family['fonts']) {
        loader.addFont(rootBundle.load(face['asset']));
      }
      await loader.load();
    }
  });
  test(
    'Calendar steps over leap days and year boundaries without spilling',
    () {
      expect(
        DeskCalendar.shift(DateTime(2024, 1, 31), DeskCalendarView.month, 1),
        DateTime(2024, 2, 29),
      );
      expect(
        DeskCalendar.shift(DateTime(2026, 12, 30), DeskCalendarView.week, 1),
        DateTime(2027, 1, 6),
      );
      expect(
        DeskCalendar.shift(DateTime(2026, 3, 31), DeskCalendarView.month, -1),
        DateTime(2026, 2, 28),
      );
    },
  );

  for (final fr in [false, true]) {
    testWidgets(
      'Calendar navigation, overlapping events and responsive agenda fr=$fr',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1440, 960);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final boundary = GlobalKey();
        final today = DateTime(2026, 12, 14);
        var day = today;
        var mode = DeskCalendarView.month;
        String? opened;
        final labels = (
          month: fr ? 'Mois' : 'Month',
          week: fr ? 'Semaine' : 'Week',
          today: fr ? 'Aujourd’hui' : 'Today',
          allDay: fr ? 'Journée' : 'All day',
          empty: fr ? 'Aucun événement ce jour.' : 'No events on this date.',
          previousWeek: fr ? 'Semaine précédente' : 'Previous week',
          nextWeek: fr ? 'Semaine suivante' : 'Next week',
          count: (int n) => fr
              ? '$n événement${n == 1 ? "" : "s"}'
              : '$n event${n == 1 ? "" : "s"}',
        );
        final list = [
          DeskEvent(
            id: 'assembly',
            day: today,
            title: fr ? 'Accueil des familles' : 'Family welcome',
            detail: fr ? 'Hall principal' : 'Main hall',
            tone: DeskTone.success,
          ),
          DeskEvent(
            id: 'review',
            day: today,
            title: fr ? 'Conseil de classe' : 'Class council',
            detail: fr ? 'Salle 12' : 'Room 12',
            startMinute: 540,
            endMinute: 600,
          ),
          DeskEvent(
            id: 'training',
            day: today,
            title: fr ? 'Formation pédagogique' : 'Teacher training',
            detail: fr ? 'Bibliothèque' : 'Library',
            startMinute: 570,
            endMinute: 645,
            tone: DeskTone.warning,
          ),
          for (final i in [1, 2, 3, 4, 6, 9, 14, 16])
            DeskEvent(
              id: 'math-$i',
              day: DateTime(2026, 12, 14 + i),
              title: i.isEven
                  ? (fr ? 'Mathématiques' : 'Mathematics')
                  : (fr ? 'Sciences' : 'Science'),
              detail: fr ? 'Salle 4' : 'Room 4',
              startMinute: 480 + 60 * (i % 5),
              endMinute: 540 + 60 * (i % 5),
              tone: i.isEven ? DeskTone.info : DeskTone.success,
            ),
        ];
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              localizationsDelegates: const [
                ...GlobalMaterialLocalizations.delegates,
                SfGlobalLocalizations.delegate,
              ],
              supportedLocales: const [Locale('fr'), Locale('en')],
              locale: Locale(fr ? 'fr' : 'en'),
              theme: edayaWebTheme(dark: fr),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: StatefulBuilder(
                    builder: (ctx, update) => DeskPage(
                      title: fr ? 'Calendrier' : 'Calendar',
                      body: DeskCalendar(
                        selected: day,
                        today: today,
                        view: mode,
                        events: list,
                        labels: labels,
                        zone: 'Africa/Abidjan · UTC',
                        onSelect: (next) => update(() => day = next),
                        onView: (next) => update(() => mode = next),
                        onOpen: (entry) => opened = entry.id,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final lang = fr ? 'fr' : 'en';
        for (final view in DeskCalendarView.values) {
          if (mode != view) {
            await tester.tap(find.widgetWithText(ChoiceChip, labels.week));
            await tester.pumpAndSettle();
          }
          expect(mode, view);
          for (final width in [1440, 1179, 1024, 951, 768, 390, 320]) {
            tester.view.physicalSize = Size(width.toDouble(), 960);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            if (view == DeskCalendarView.month) {
              // December 2026 begins on Tuesday. Row headings still start on Monday.
              final monday = find.byKey(
                const ValueKey(('day-heading', DateTime.monday)),
              );
              expect(tester.widget<Text>(monday).data, fr ? 'L' : 'M');
              final date = find.byKey(ValueKey(today)).hitTestable();
              expect(
                tester.getCenter(monday).dx,
                closeTo(tester.getCenter(date).dx, 1),
              );
            }
            await capture(tester, boundary, '${view.name}-$lang-$width');
          }
          tester.view.physicalSize = const Size(1440, 960);
          await tester.pumpAndSettle();
        }
        final calendar = tester.widget<SfCalendar>(find.byType(SfCalendar));
        expect(calendar.view, CalendarView.week);
        expect(calendar.dataSource!.appointments!.length, list.length - 1);
        final allDay = find.byKey(ValueKey(('all-day', 'assembly', today)));
        await tester.tap(allDay);
        expect(opened, 'assembly');
        expect(
          tester.getCenter(allDay).dx,
          closeTo(
            tester.getCenter(find.byKey(ValueKey(('weekday', today)))).dx,
            1,
          ),
        );
        await tester.ensureVisible(find.byKey(const ValueKey('training')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('training')));
        expect(opened, 'training');
        await tester.ensureVisible(find.byTooltip(labels.nextWeek));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip(labels.nextWeek));
        await tester.pumpAndSettle();
        expect(day, DateTime(2026, 12, 21));
        expect(find.text(labels.empty), findsOneWidget);
        await tester.tap(find.text(labels.today));
        await tester.pumpAndSettle();
        expect(day, today);
        tester.view.physicalSize = const Size(320, 960);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(ValueKey(DateTime(2026, 12, 15))).hitTestable(),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('math-1')));
        expect(opened, 'math-1');
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(find.widgetWithText(ChoiceChip, labels.month));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
  const pages = {
    '/': 'overview',
    '/tenants': 'tenants',
    '/tenants?tab=invitations': 'invitations',
    '/users': 'users',
    '/integrations': 'integrations',
    '/settings': 'settings',
    '/settings?tab=schools': 'defaults',
    '/support': 'support',
    '/support?tab=access': 'access',
    '/operations': 'operations',
    '/operations?tab=jobs': 'jobs',
    '/operations?tab=accounts': 'accounts',
    '/activity': 'activity',
    '/account': 'account',
    '/login': 'login',
  };
  test('Layout inventory includes all Admin destinations and sign-in', () {
    expect(pages.keys.map((route) => Uri.parse(route).path).toSet(), {
      '/login',
      for (final item in menu) item.$1,
    });
  });
  for (final route in pages.keys) {
    final page = pages[route]!;
    final hasFilters = const {'activity', 'jobs', 'operations'}.contains(page);
    for (final locale in ['en', 'fr']) {
      final mode =
          (locale == 'fr' &&
                  const [
                    '/',
                    '/tenants',
                    '/activity',
                    '/support?tab=access',
                    '/integrations',
                    '/operations?tab=jobs',
                  ].contains(route)) ||
              (locale == 'en' && route == '/account')
          ? 'dark'
          : 'light';
      testWidgets('Admin layout $route $locale $mode', (tester) async {
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final boundary = GlobalKey();
        final auth = route != '/login'
            ? account()
            : AuthClient(
                baseUrl: 'http://localhost:9999',
                client: MockClient(
                  (req) async => http.Response(
                    jsonEncode(switch (req.url.path.split('/').last) {
                      'methods' => {
                        'methods': [
                          {'kind': 'email', 'available': true},
                        ],
                      },
                      'terms' => {'enforced': false, 'document': null},
                      'start' => {
                        'challenge': 'layout-sample',
                        'channel': 'email',
                        'delivery': 'sent',
                        'nextResendAt': 0,
                      },
                      _ => {'session': null},
                    }),
                    200,
                  ),
                ),
              );
        tester.view.physicalSize = const Size(1440, 960);
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: LScope(
              configure: (scope) {
                final s = scope.put(
                  () => AdminSession(auth, transport: _AdminSamples()),
                );
                s.select('locale', locale);
                s.select('theme', mode);
                unawaited(s.restore());
              },
              child: AdminApp(initialLocation: route),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          for (final image in tester.widgetList<Image>(find.byType(Image))) {
            await precacheImage(image.image, boundary.currentContext!);
          }
        });
        for (final width in [1440, 1179, 1024, 951, 768, 390, 320]) {
          tester.view.physicalSize = Size(
            width.toDouble(),
            width == 390 ? 844 : 960,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          if (page == 'defaults') {
            expect(find.text('SMS'), findsNothing);
            expect(find.text('WhatsApp'), findsOneWidget);
          }
          if (const {
            'tenants',
            'invitations',
            'users',
            'integrations',
            'support',
            'access',
            'operations',
            'jobs',
            'activity',
          }.contains(page)) {
            checkList(tester, page, locale, width);
          }
          if (page == 'account') {
            final pickers = find.descendant(
              of: find.byType(DeskPanel),
              matching: find.byType(PopupMenuButton<String>),
            );
            expect(pickers, findsNWidgets(3));
            for (final i in [1, 2]) {
              expect(
                tester.getCenter(pickers.at(i)).dx,
                tester.getCenter(pickers.first).dx,
              );
            }
          }
          if (route == '/') {
            expect(
              find.text(
                locale == 'en' ? 'Failed deliveries' : 'Envois en échec',
              ),
              findsOneWidget,
            );
          }
          if (route == '/tenants') {
            expect(find.text('École des Lilas'), findsOneWidget);
            // Check the border container, not just the enclosing form field.
            final query = inputFace(
              tester,
              find.descendant(
                of: find.byType(DeskSearch),
                matching: find.byType(EditableText),
              ),
            );
            final facet = inputFace(tester, find.byIcon(Icons.arrow_drop_down));
            expect(query.height, closeTo(Desk.target, .5));
            expect(facet.height, closeTo(query.height, .5));
            if (width <= 390) {
              expect(facet.left, query.left);
              expect(facet.right, query.right);
              expect(facet.top - query.bottom, closeTo(Desk.group, .5));
            } else {
              expect(facet.top, closeTo(query.top, .5));
              expect(facet.bottom, closeTo(query.bottom, .5));
              expect(facet.left - query.right, closeTo(Desk.related, .5));
              expect(
                tester
                    .getTopLeft(
                      find.text(locale == 'en' ? '4 records' : '4 résultats'),
                    )
                    .dx,
                closeTo(tester.getTopLeft(find.text('École des Lilas')).dx, 1),
              );
            }
            expect(
              find.text(
                locale == 'en'
                    ? 'Find organization'
                    : 'Rechercher une organisation',
              ),
              findsNothing,
            );
            expect(
              find.byType(DeskDataGrid),
              width <= 390 ? findsNothing : findsOneWidget,
            );
            if (width == 951) {
              final disclosure = find.text(
                locale == 'en' ? 'Organizations' : 'Organisations',
              );
              await tester.tap(disclosure);
              await tester.pumpAndSettle();
              expect(find.text('Groupe Horizon'), findsOneWidget);
              await tester.tap(disclosure);
              await tester.pumpAndSettle();
            }
          }
          await capture(tester, boundary, "${pages[route]}-$locale-$width");
        }
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        tester.view.physicalSize = const Size(390, 844);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await capture(tester, boundary, '${pages[route]}-$locale-large');
        if (hasFilters ||
            const String.fromEnvironment('ADMIN_CAPTURES').isNotEmpty) {
          tester.platformDispatcher.clearTextScaleFactorTestValue();
          Future<void> resize(int width) async {
            tester.view.physicalSize = Size(
              width.toDouble(),
              width == 390 ? 844 : 960,
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }

          Future<void> show(String state) async {
            for (final width in [1440, 951, 390]) {
              await resize(width);
              if (page == 'overview') {
                await tester.ensureVisible(find.text('2026-12-14').last);
                await tester.pumpAndSettle();
              }
              if (hasFilters && state == 'open') checkFilterFields(tester);
              await capture(tester, boundary, '$page-$state-$locale-$width');
            }
          }

          await resize(1440);
          final en = locale == 'en';
          if (page == 'defaults' || page == 'overview') {
            for (final width in [1440, 951, 390]) {
              await resize(width);
              final scrollable = find
                  .ancestor(
                    of: find.byType(DeskPage),
                    matching: find.byType(Scrollable),
                  )
                  .first;
              final position = tester
                  .state<ScrollableState>(scrollable)
                  .position;
              position.jumpTo(position.maxScrollExtent);
              await tester.pumpAndSettle();
              await capture(tester, boundary, '$page-end-$locale-$width');
              position.jumpTo(0);
              await tester.pumpAndSettle();
            }
            await resize(1440);
          }
          final target = switch (page) {
            'tenants' => en ? 'Organizations' : 'Organisations',
            'users' => en ? 'Add operator' : 'Ajouter un opérateur',
            'invitations' => en ? 'Invite by email' : 'Inviter par courriel',
            'support' => en ? 'Open case' : 'Ouvrir un dossier',
            'integrations' =>
              en ? 'Create integration' : 'Créer une intégration',
            'settings' || 'defaults' => en ? 'Edit' : 'Modifier',
            'activity' || 'jobs' || 'operations' => en ? 'Filters' : 'Filtres',
            'accounts' => en ? 'Inspect account' : 'Consulter le compte',
            'overview' => en ? 'Daily figures' : 'Chiffres quotidiens',
            _ => null,
          };
          if (target != null) {
            await tester.ensureVisible(find.text(target).first);
            await tester.pumpAndSettle();
            await tester.tap(find.text(target).first);
            await tester.pumpAndSettle();
            await show('open');
            if (page == 'activity') {
              await tester.ensureVisible(
                find.byIcon(Icons.date_range_outlined),
              );
              await tester.pumpAndSettle();
              await tester.tap(find.byIcon(Icons.date_range_outlined));
              await tester.pumpAndSettle();
              await show('dates');
              await tester.tap(find.text(en ? 'Cancel' : 'Annuler'));
              await tester.pumpAndSettle();
              await resize(1440);
              await tester.tap(find.text(target));
              await tester.pumpAndSettle();
              await tester.tap(find.text(en ? 'View' : 'Voir').first);
              await tester.pumpAndSettle();
              expect(find.text(en ? 'Close' : 'Fermer'), findsOneWidget);
              await show('details');
            }
          } else if (page == 'login') {
            await tester.enterText(
              find.byType(TextField),
              'operator@edaya.test',
            );
            await tester.tap(find.text(en ? 'Continue' : 'Continuer'));
            await tester.pumpAndSettle();
            expect(
              find.text(en ? 'Verification code' : 'Code de vérification'),
              findsOneWidget,
            );
            await show('code');
          } else if (page == 'access') {
            await tester.tap(
              find.byTooltip(en ? 'More actions' : 'Autres actions').first,
            );
            await tester.pumpAndSettle();
            await capture(tester, boundary, 'access-menu-$locale-1440');
          } else if (page == 'account') {
            await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
            await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
            await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
            await tester.pumpAndSettle();
            await show('finder');
          }
        }

        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }

  testWidgets(
    'Short windows keep utilities visible and row menus open the selected operator',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 600);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        LScope(
          configure: (scope) {
            final session = scope.put(
              () => AdminSession(account(), transport: Fixture()),
            );
            session.select('locale', 'en');
            unawaited(session.restore());
          },
          child: const AdminApp(initialLocation: '/users'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Color mode').hitTestable(), findsOneWidget);
      expect(find.byType(DrawerButton), findsOneWidget);
      tester.view.physicalSize = const Size(951, 854);
      await tester.pumpAndSettle();
      expect(find.text('Workspace'), findsOneWidget);
      await tester.tap(find.byTooltip('More actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit access'));
      await tester.pumpAndSettle();
      expect(find.text('Save access'), findsOneWidget);
      expect(find.text('operator@edaya.test'), findsWidgets);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Search and reset restore the operator list after an empty result',
    (tester) async {
      await tester.pumpWidget(
        LScope(
          configure: (scope) {
            final session = scope.put(
              () => AdminSession(account(), transport: Fixture()),
            );
            session.select('locale', 'en');
            unawaited(session.restore());
          },
          child: const AdminApp(initialLocation: '/users'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'no-such-operator');
      await tester.tap(find.byTooltip('Search operators'));
      await tester.pumpAndSettle();
      expect(find.text('No operators found.'), findsOneWidget);
      await tester.tap(find.text('Reset filters'));
      await tester.pumpAndSettle();
      expect(find.text('operator@edaya.test'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Page finder respects grants, supports keyboard and mobile selection',
    (tester) async {
      final fixture = Fixture(permissions: ['PLATFORM_USER_READ']);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 960);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        LScope(
          configure: (scope) {
            final session = scope.put(
              () => AdminSession(account(), transport: fixture),
            );
            session.select('locale', 'en');
            unawaited(session.restore());
          },
          child: const AdminApp(initialLocation: '/users'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      final search = find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(TextField),
      );
      expect(search, findsOneWidget);
      await tester.enterText(search, 'integration');
      await tester.pumpAndSettle();
      expect(find.text('No matching pages'), findsOneWidget);
      // Submit without pumping a frame between the edit and the action.
      tester.testTextInput.enterText('my acc');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text('Preferences'), findsOneWidget);
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Find a page'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Operators'));
      await tester.pumpAndSettle();
      expect(find.text('operator@edaya.test'), findsOneWidget);
      expect(find.text('Add operator'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}

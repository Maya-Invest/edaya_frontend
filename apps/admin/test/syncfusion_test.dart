import 'dart:async';

import 'package:edaya_admin/features/overview/delivery_chart.dart';
import 'package:edaya_admin/main.dart';
import 'package:edaya_admin/session.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'package:syncfusion_flutter_charts/charts.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:syncfusion_flutter_datepicker/datepicker.dart';

import 'admin_test.dart' show Fixture, account;

const trend = <String, dynamic>{
  'from': '2026-12-13T00:00:00Z',
  'to': '2026-12-14T10:15:00Z',
  'daily': [
    {
      'date': '2026-12-13',
      'total': 8,
      'summaryOnly': 8,
      'failed': 0,
      'uncertain': 0,
    },
    {
      'date': '2026-12-14',
      'total': 100,
      'summaryOnly': 0,
      'failed': 3,
      'uncertain': 0,
    },
  ],
};

class _Records extends Fixture {
  final queries = <Json>[];
  @override
  Future<T> request<T>(
    String method,
    String path, {
    TransportRequestOptions? options,
  }) async {
    if (path.endsWith('/metrics/deliveries')) return trend as T;
    if (path.endsWith('/notification-deliveries/list')) {
      queries.add(options!.body as Json);
      return <String, dynamic>{'items': <Json>[]} as T;
    }
    if (path.endsWith('/support/grants')) {
      return <String, dynamic>{
            'items': <Json>[
              {
                'id': 'grant',
                'caseId': 'CASE-1',
                'operatorId': 'other',
                'schoolId': 'school',
                'status': 'revoked',
                'expiresAt': '2026-12-14T10:15:00Z',
              },
            ],
            'total': 1,
          }
          as T;
    }
    if (path.endsWith('/integrations/list')) {
      return <String, dynamic>{
            'items': <Json>[
              for (final first in [true, false])
                {
                  'id': first ? 'a' : 'b',
                  'clientId': first ? 'Alpha' : 'Beta',
                  'schoolId': 'school',
                  'keyPrefix': 'ed',
                  'isActive': true,
                  'requestCount': first ? 120 : 20,
                  'failureCount': first ? 2 : 10,
                },
            ],
            'total': 2,
          }
          as T;
    }
    if (path.endsWith('/activity/list')) {
      queries.add(options!.body as Json);
      return <String, dynamic>{
            'items': [
              for (final id in ['z', 'a'])
                {
                  'id': id,
                  'action': 'action.$id',
                  'actorId': 'operator-$id',
                  'outcome': 'succeeded',
                  'createdAt': '2026-12-14T10:15:00Z',
                },
            ],
            'total': 50,
          }
          as T;
    }
    return super.request<T>(method, path, options: options);
  }
}

Future<_Records> _start(
  WidgetTester tester,
  String route, {
  String locale = 'en',
  double width = 1440,
}) async {
  final fixture = _Records();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 960);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    LScope(
      configure: (scope) {
        final session = scope.put(
          () => AdminSession(account(), transport: fixture),
        );
        session.select('locale', locale);
        unawaited(session.restore());
      },
      child: AdminApp(initialLocation: route),
    ),
  );
  await tester.pumpAndSettle();
  return fixture;
}

Future<void> press(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  test(
    'Day drill-down respects missing outcomes and UTC snapshot boundaries',
    () {
      final days = trend['daily'] as List;
      expect(deliveryCount(days.first, 'failed'), isNull);
      expect(deliveryCount(days.first, 'total'), 8);
      expect(deliveryCount(days.last, 'uncertain'), 0);
      final earlier = Uri.parse(deliveryLink(trend, 'total', '2026-12-13'));
      expect(earlier.queryParameters, {
        'tab': 'notifications',
        'from': '2026-12-13',
        'to': '2026-12-13',
      });
      expect(
        filters(earlier.queryParameters, 'notifications')['to'],
        '2026-12-13T23:59:59.999Z',
      );
    },
  );

  testWidgets('Chart toggles series and opens matching notification history', (
    tester,
  ) async {
    final fixture = await _start(tester, '/');
    final chart = find.byType(SfCartesianChart);
    expect(tester.widget<SfCartesianChart>(chart).series, hasLength(3));
    await press(tester, find.text('Total · 108'));
    expect(tester.widget<SfCartesianChart>(chart).series, hasLength(2));
    await press(tester, find.text('Daily figures'));
    expect(find.text('Failed · —'), findsOneWidget);
    await press(tester, find.text('Failed · 3').last);
    expect(fixture.queries.single, {
      'limit': 25,
      'offset': 0,
      'outcome': 'failed',
      'from': '2026-12-14T00:00:00.000Z',
      'to': '2026-12-14T10:15:00.000Z',
    });
    await press(tester, find.text('Filters'));
    await press(tester, find.text('Filter'));
    expect(fixture.queries.last['to'], '2026-12-14T10:15:00.000Z');
  });

  testWidgets(
    'Calendar cancel keeps the draft and a preset resets paging only when applied',
    (tester) async {
      final fixture = await _start(
        tester,
        '/activity?outcome=denied&offset=25&previous=0',
      );
      await press(tester, find.text('Filters'));
      final picker = find.byIcon(Icons.date_range_outlined);
      await press(tester, picker);
      expect(find.byType(SfDateRangePicker), findsOneWidget);
      await press(tester, find.text('Cancel'));
      expect(fixture.queries, hasLength(1));
      await press(tester, picker);
      await press(tester, find.text('Last 7 days'));
      expect(fixture.queries, hasLength(1));
      expect(find.byTooltip('Clear dates'), findsOneWidget);
      await press(tester, find.text('Filter'));
      final q = fixture.queries.last;
      expect(q['offset'], 0);
      expect(q['outcome'], 'denied');
      expect(q['from'], endsWith('T00:00:00.000Z'));
      expect(q['to'], endsWith('T23:59:59.999Z'));
      expect(
        DateTime.parse(q['to']).difference(DateTime.parse(q['from'])).inDays,
        6,
      );
    },
  );

  testWidgets(
    'Keyboard dates reject invalid ranges and support one-sided queries',
    (tester) async {
      final fixture = await _start(tester, '/activity');
      await press(tester, find.text('Filters'));
      await press(tester, find.byIcon(Icons.date_range_outlined));
      await press(tester, find.byTooltip('Type dates'));
      final fields = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(fields.first, '2026-02-30');
      await press(tester, find.text('Use dates'));
      expect(find.textContaining('Enter a valid date'), findsOneWidget);
      await tester.enterText(fields.first, '2026-03-10');
      await tester.enterText(fields.last, '2026-03-01');
      await press(tester, find.text('Use dates'));
      expect(find.textContaining('The end date'), findsOneWidget);
      await tester.enterText(fields.last, '');
      await press(tester, find.text('Use dates'));
      await press(tester, find.text('Filter'));
      expect(fixture.queries.last['from'], '2026-03-10T00:00:00.000Z');
      expect(fixture.queries.last.containsKey('to'), isFalse);
    },
  );

  testWidgets(
    'Read-only access releases the action column and retains status',
    (tester) async {
      await _start(tester, '/support?tab=access');
      final grid = find.byType(SfDataGrid);
      expect(tester.widget<SfDataGrid>(grid).columns, hasLength(3));
      expect(find.text('Actions'), findsNothing);
      expect(find.text('Revoked'), findsOneWidget);
      expect(find.text('CASE-1'), findsOneWidget);
      await press(tester, find.byTooltip('Columns'));
      expect(find.byType(CheckedPopupMenuItem<int>), findsNWidgets(2));
    },
  );

  testWidgets(
    'Numeric headings align through typed pointer and keyboard sorts',
    (tester) async {
      await _start(tester, '/integrations');
      final grid = find.byType(SfDataGrid);
      final failures = find.text('Failures');
      final start = tester.getRect(failures);
      double y(String text) => tester.getTopLeft(find.text(text)).dy;
      await press(tester, find.text('Requests'));
      expect(y('Beta'), lessThan(y('Alpha')));
      await press(tester, failures);
      expect(y('Alpha'), lessThan(y('Beta')));
      expect(tester.getRect(failures), start);
      final arrow = find.descendant(
        of: grid,
        matching: find.byIcon(Icons.arrow_upward),
      );
      expect(tester.getRect(arrow).right, closeTo(start.left - 4, 1));
      Focus.of(tester.element(failures)).requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(y('Beta'), lessThan(y('Alpha')));
      expect(tester.getRect(failures), start);
      expect(
        find.descendant(of: grid, matching: find.byIcon(Icons.arrow_downward)),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Sorting keeps actions on their own record and paging uses the server',
    (tester) async {
      final fixture = await _start(tester, '/activity');
      final grid = find.byType(SfDataGrid);
      expect(tester.widget<SfDataGrid>(grid).frozenColumnsCount, 1);
      await press(tester, find.text('Action'));
      expect(
        tester.getTopLeft(find.text('action.a')).dy,
        lessThan(tester.getTopLeft(find.text('action.z')).dy),
      );
      await press(tester, find.text('View').first);
      final router = GoRouter.of(tester.element(grid));
      expect(
        router.routeInformationProvider.value.uri.queryParameters['detail'],
        'a',
      );
      await press(tester, find.text('Close'));
      expect(fixture.queries, hasLength(1));
      await press(tester, find.byTooltip('Columns'));
      await press(tester, find.byType(CheckedPopupMenuItem<int>).first);
      expect(tester.widget<SfDataGrid>(grid).columns[1].visible, isFalse);
      await press(tester, find.text('Next'));
      expect(fixture.queries.last['offset'], 25);
    },
  );

  testWidgets(
    'French compact activity keeps labelled records and a localized picker',
    (tester) async {
      await _start(tester, '/activity', locale: 'fr', width: 390);
      expect(find.byType(SfDataGrid), findsNothing);
      expect(find.text('Acteur'), findsNWidgets(2));
      await press(tester, find.text('Filtres'));
      await press(tester, find.text('Période (UTC)'));
      expect(find.byType(SfDateRangePicker), findsOneWidget);
      final labels = MaterialLocalizations.of(
        tester.element(find.byType(SfDateRangePicker)),
      );
      expect(find.byTooltip(labels.previousPageTooltip), findsOneWidget);
      await press(tester, find.byTooltip(labels.nextPageTooltip));
      await press(tester, find.text('Hier'));
      expect(find.byTooltip('Effacer les dates'), findsOneWidget);
    },
  );
}

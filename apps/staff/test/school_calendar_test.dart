import 'dart:convert';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/school_calendar/calendar_editor_controller.dart';
import 'package:edaya_staff/features/school_calendar/school_calendar_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'incidents_test.dart' show IncidentFixture;

const path = '/school/calendar';

class CalendarFixture extends IncidentFixture {
  CalendarFixture() {
    extraGrants.addAll(['TIMETABLE_READ', 'SCHOOL_CONFIGURE']);
    responses['/core/queries/get-staff-shell-supplement'] = (_) async => {
      'counts': {'schoolId': 'one'},
      'classes': [
        for (final id in ['a', 'b'])
          {'id': id, 'schoolId': 'one', 'name': id, 'academicYearId': 'y'},
      ],
    };
    responses['/core/entities/calendar-events/list'] = (_) async => events;
    for (final op in [
      'commands/create-calendar-event',
      'entities/calendar-events/save',
      'entities/calendar-events/delete',
      'entities/calendar-events/batch-delete',
    ]) {
      responses['/core/$op'] = (request) async {
        final Json value = jsonDecode(request.body);
        calls.add((op, value));
        if (op.endsWith('delete')) {
          events.removeWhere(
            (event) =>
                event['id'] == value['id'] ||
                value['ids']?.contains(event['id']) == true,
          );
        } else {
          if (fail && value['scopeId'] == 'b') throw StateError('offline');
          events.removeWhere((r) => r['id'] == value['id']);
          events.add(value);
        }
        return value;
      };
    }
  }
  bool fail = false;
  final calls = <(String, Json)>[];
  final events = <Json>[
    for (final id in ['a', 'b'])
      {
        'id': id,
        'schoolId': 'one',
        'academicYearId': 'y',
        'title': 'Assembly',
        'description': 'Welcome',
        'kind': 'event',
        'scopeKind': 'class_group',
        'scopeId': id,
        'isNonSchoolDay': false,
        'startDate': '2026-10-10',
        'endDate': '2026-10-10',
        'createdAt': '2026-10-01T00:00:00Z',
      },
  ];
}

CalendarEditorController editor(WidgetTester t) => t
    .element(find.widgetWithText(FilledButton, 'Enregistrer'))
    .levit
    .find<CalendarEditorController>();
void main() {
  testWidgets(
    'multi-day card keeps both dates and scoped actions with the event',
    (t) async {
      final f = CalendarFixture();
      f.events.add({
        ...f.events.first,
        'id': 'visit',
        'title': 'Museum visit',
        'startDate': '2026-10-31',
        'endDate': '2026-11-02',
        'startTime': '09:30',
        'endTime': '16:00',
        'location': 'West entrance',
      });
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1440, 960);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);
      await f.open(t, path);
      final title = find.text('Museum visit');
      expect(find.text('octobre 2026'), findsOneWidget);
      expect(find.text('novembre 2026'), findsNothing);
      expect(find.text('Assembly'), findsOneWidget);
      expect(find.text('09:30 – 16:00'), findsOneWidget);
      expect(find.text('West entrance'), findsOneWidget);
      expect(
        t.getCenter(find.text('DÉBUT')).dx,
        lessThan(t.getCenter(title).dx),
      );
      expect(
        t.getCenter(find.text('FIN')).dx,
        greaterThan(t.getCenter(title).dx),
      );
      t.view.physicalSize = const Size(390, 900);
      await t.pumpAndSettle();
      expect(t.getCenter(find.text('FIN')).dy, lessThan(t.getCenter(title).dy));
      await t.tap(find.byTooltip('Actions pour Museum visit'));
      await t.pumpAndSettle();
      await t.tap(find.text('Modifier'));
      await t.pumpAndSettle();
      expect(editor(t).initial!.id, 'visit');
      expect(f.calls, isEmpty);
      await f.close(t);
    },
  );
  testWidgets('group linked classes, filter notes, guard edit and removal', (
    t,
  ) async {
    final f = CalendarFixture()..extraGrants.remove('SCHOOL_CONFIGURE');
    await f.open(t, '$path?q=Welcome&modal=edit&modalTarget=a', phone: true);
    final c = t
        .element(find.text('Assembly'))
        .levit
        .find<SchoolCalendarController>();
    expect(c.action, null);
    expect(c.filtered.single.ids, ['a', 'b']);
    c.filter('holiday');
    await t.pumpAndSettle();
    expect(c.filtered, isEmpty);
    await c.remove();
    expect(f.calls, isEmpty);
    await f.close(t);
  });
  testWidgets(
    'class calendar validates school dates and time range, retries failed creation only',
    (t) async {
      final f = CalendarFixture()..fail = true;
      await f.open(t, '$path?modal=create', phone: true);
      final c = editor(t);
      c.title.text = 'Trip';
      c.start.text = '2025-09-01';
      await c.save('en');
      expect(c.error, 'date');
      c.start.text = '2026-12-01';
      c.end.text = '2026-12-01';
      c.endTime.text = '13:00';
      await c.save('en');
      expect(c.error, 'time');
      c.startTime.text = '10:00';
      c.choose('ceremony');
      c.limit(true);
      await c.save('en');
      expect(c.error, 'scope');
      c.toggle('a');
      c.toggle('b');
      await c.save('en');
      expect(c.error, 'save');
      f.fail = false;
      await c.save('en');
      await t.pumpAndSettle();
      expect(f.calls.map((e) => e.$2['scopeId']), ['a', 'b', 'b']);
      expect(f.calls[1].$2['id'], f.calls.last.$2['id']);
      expect(f.calls.last.$2['isNonSchoolDay'], false);
      expect(find.text('Trip'), findsOneWidget);
      expect(t.takeException(), isNull);
      await f.close(t);
    },
  );
  testWidgets(
    'edit linked event to one school record and remove after confirmation',
    (t) async {
      final f = CalendarFixture();
      await f.open(t, '$path?modal=edit&modalTarget=b');
      final c = editor(t);
      c.title.text = 'Edited';
      c.limit(false);
      await c.save('en');
      await t.pumpAndSettle();
      expect(f.events.single['scopeKind'], 'school');
      expect(f.events.single['createdAt'], '2026-10-01T00:00:00Z');
      final page = t
          .element(find.text('Edited'))
          .levit
          .find<SchoolCalendarController>();
      page.open('delete', page.data!.single);
      await t.pumpAndSettle();
      expect(f.events.length, 1);
      await page.remove();
      await t.pumpAndSettle();
      expect(f.events, isEmpty);
      await f.close(t);
    },
  );
}

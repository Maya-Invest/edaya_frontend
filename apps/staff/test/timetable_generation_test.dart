import 'dart:convert';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/tools/generation/generation_controller.dart';
import 'package:edaya_staff/features/school_profile/timetable/school_timetable_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'class_teaching_test.dart' show TeachingFixture;

const _route =
    '/configuration/tools?task=generate-timetable&taskStep=setup&taskPanel=subjects';
const _command = '/core/commands/generate-school-timetable';

class _Fixture extends TeachingFixture {
  _Fixture({bool manage = true, bool defaults = false}) {
    extraGrants.addAll([
      'SCHOOL_STRUCTURE_READ',
      'TIMETABLE_READ',
      if (manage) 'TIMETABLE_MANAGE',
      if (defaults) 'SCHOOL_LIFECYCLE_MANAGE',
    ]);
    responses['/core/entities/grade-levels/list'] = (_) async => [
      {'id': 'level', 'name': 'Sixième', 'schoolId': 'one'},
    ];
    responses['/core/entities/class-groups/list'] = (_) async => [
      for (final id in ['g', 'h', 'other'])
        {
          'id': id,
          'gradeLevelId': 'level',
          'name': id == 'g' ? 'Alpha' : id,
          'schoolId': id == 'other' ? 'two' : 'one',
          'academicYearId': 'y',
        },
    ];
    responses['/core/entities/period-definitions/list'] = (_) async => [
      for (final id in ['slot', 'other', 'break'])
        {
          'id': id,
          'schoolId': 'one',
          'academicYearId': id == 'other' ? 'old' : 'y',
          'isBreak': id == 'break',
          'isTeachingSlot': true,
          'name': 'Période 1',
          'dayOfWeek': 'monday',
          'startTime': '08:00',
          'endTime': '09:00',
          'order': 1,
        },
    ];
    responses[_command] = (r) async {
      final body = jsonDecode(r.body) as Json;
      commands.add(('generate', body));
      return {
        'academicYearId': 'y',
        'classGroups': [
          {
            'classGroupId': 'g',
            'sessions': [{}],
            'placements': [{}],
            'unmetWorkloads': [
              {
                'classSubjectId': 'b',
                'placed': 1,
                'required': 2,
                'weekKey': '2026-09-07',
              },
            ],
          },
        ],
        'skippedClassGroupIds': [(ifSkipped ? 'h' : 'other')],
      };
    };
    responses['/core/commands/update-school-configuration'] = (r) async {
      final body = jsonDecode(r.body) as Json;
      commands.add(('defaults', body));
      return {'id': 'one', 'name': 'Ecole A', ...body};
    };
  }
  bool ifSkipped = true;
}

GenerationController _c(WidgetTester t) => t
    .element(find.text('Générer les emplois du temps').first)
    .levit
    .find<GenerationController>();
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();
  testWidgets(
    'selected class overrides, rules and eligible slots survive switching panels',
    (t) async {
      final f = _Fixture();
      await f.open(t, _route, width: 360);
      final c = _c(t);
      expect(c.selected.length, 2);
      expect(c.data!.periods.single.id, 'slot');
      expect(
        c.subjects.firstWhere((s) => s['id'] == 'a')['teacher'],
        'Awa active',
      );
      c.search('alp');
      expect(c.visible.single['id'], 'g');
      c.expand('a');
      await t.pumpAndSettle();
      c.change('a.minPeriodSpan', '2');
      expect(c.ready, false);
      c.change('a.maxPeriodSpan', '3');
      c.change('a.periodsPerWeek', '2');
      expect(c.ready, true);
      c.include('g', false);
      expect(c.overrides('periodsPerWeek'), isEmpty);
      expect(c.active, 'h');
      c.include(null, false);
      expect(c.ready, false);
      c.include('other', true);
      expect(c.selected, isEmpty);
      c.include(null, true);
      c.selectPanel('periods');
      await t.pumpAndSettle();
      expect(c.panel, 'periods');
      expect(find.textContaining('08:00'), findsOneWidget);
      c.prefer('slot');
      c.prefer('break');
      c.selectPanel('advanced');
      await t.pumpAndSettle();
      c.change(Span.gap.key, '-1');
      expect(c.ready, false);
      c.change(Span.gap.key, '1');
      c.change(ScheduleRule.workload.key, false);
      c.change('mode', 'free');
      c.date('start', DateTime(2028));
      expect(c.ready, false);
      c.range(null);
      await c.generate();
      expect(f.commands, isEmpty);
      c.preview(true);
      await t.pumpAndSettle();
      expect(find.text('Confirmer la génération'), findsOneWidget);
      final generating = c.generate();
      await c.generate();
      await generating;
      await t.pumpAndSettle();
      final body = f.commands.single.$2;
      expect(body['classGroupIds'], ['g', 'h']);
      expect(body['options'], {
        'generationMode': 'free',
        'minDayGapSameSubject': 1,
        'preferredPeriodDefinitionIds': ['slot'],
        'enforceWorkloadFulfillment': false,
        'excludeBreakSlots': true,
        'allowUnassignedTeacherPlacements': false,
        'useHomeroomTeacherFallback': false,
      });
      expect(body['placementParameters']['minPeriodSpanByClassSubjectId'], {
        'a': 2,
      });
      expect(c.skipped, ['h']);
      expect(find.textContaining('1/2 périodes'), findsOneWidget);
      expect(c.uri.queryParameters['taskStep'], 'success');
      expect(c.dirty, false);
      await c.generate();
      expect(f.commands.length, 1);
      await f.close(t);
    },
  );
  testWidgets('unknown result groups rejected and draft retained for review', (
    t,
  ) async {
    final f = _Fixture()..ifSkipped = false;
    await f.open(t, _route);
    final c = _c(t);
    c.change('a.periodsPerWeek', '3');
    c.preview(true);
    await c.generate();
    await t.pumpAndSettle();
    expect(c.report, isNull);
    expect(c.issue, GenerationIssue.conflict);
    expect(c.uri.queryParameters['taskStep'], 'error');
    c.reset();
    await t.pumpAndSettle();
    expect(c.ready, true);
    expect(c.overrides('periodsPerWeek'), {'a': 3});
    expect(c.canSaveDefaults, false);
    c.toggleDefaults(true);
    await c.saveDefaults();
    expect(f.commands.length, 1);
    await f.close(t);
  });
  testWidgets(
    'school defaults require separate confirmation and apply only school fields',
    (t) async {
      final f = _Fixture(defaults: true);
      await f.open(
        t,
        '/configuration/tools?modal=generate-timetable&modalTab=advanced',
        width: 360,
      );
      final c = _c(t);
      expect(c.panel, 'advanced');
      await c.saveDefaults();
      expect(f.commands, isEmpty);
      c.toggleDefaults(true);
      await t.pumpAndSettle();
      c.change(Span.minimum.key, '2');
      await c.saveDefaults();
      expect(f.commands, isEmpty);
      c.toggleDefaults(false);
      expect(c.value(Span.minimum.key), '1');
      expect(c.field(Span.minimum.key).text, '1');
      c.toggleDefaults(true);
      c.change(Span.maximum.key, '3');
      await c.saveDefaults();
      await t.pumpAndSettle();
      final payload = f.commands.single.$2;
      expect(payload[Span.maximum.key], 3);
      expect(payload.containsKey('classGroupIds'), isFalse);
      expect(c.saved, true);
      expect(c.dirty, false);
      await f.close(t);
    },
  );
  testWidgets('no fabricated report after refresh and no writes', (t) async {
    final f = _Fixture();
    await f.open(t, _route.replaceFirst('setup', 'success'));
    final c = _c(t);
    expect(c.stale, true);
    c.preview(true);
    await c.generate();
    expect(f.commands, isEmpty);
    c.reset();
    await t.pumpAndSettle();
    expect(c.ready, true);
    await f.close(t);
  });
  testWidgets('dirty exit guarded and preset reset restores inherited fields', (
    t,
  ) async {
    final f = _Fixture();
    await f.open(t, _route);
    final c = _c(t);
    c.presetSlots(true);
    expect(c.preferred('slot'), true);
    c.presetSlots(false);
    expect(c.preferred('slot'), false);
    c.change('a.periodsPerWeek', '4');
    expect(c.field('a.periodsPerWeek').text, '4');
    c.resetSubject('a');
    expect(c.field('a.periodsPerWeek').text, isEmpty);
    expect(c.dirty, false);
    c.include('h', false);
    c.close();
    await t.pumpAndSettle();
    await t.tap(find.text('Continuer la saisie'));
    await t.pumpAndSettle();
    expect(c.selected.single['id'], 'g');
    c.close();
    await t.pumpAndSettle();
    await t.tap(find.text('Abandonner'));
    await t.pumpAndSettle();
    expect(c.canLoad, false);
    expect(f.commands, isEmpty);
    await f.close(t);
  });
  testWidgets('no planner without timetable management', (t) async {
    final f = _Fixture(manage: false);
    await f.open(t, _route);
    expect(find.text('Générer les emplois du temps'), findsNothing);
    expect(f.commands, isEmpty);
    await f.close(t);
  });
}

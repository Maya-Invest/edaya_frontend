import 'dart:async';
import 'package:edaya_staff/features/grade_levels/grade_level_links.dart';
import 'package:edaya_staff/features/grade_levels/grade_level_editor_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/structure_fixture.dart';

void main() {
  testWidgets(
    'updating grade policies poll until the latest revision completes',
    (tester) async {
      final f = StructureFixture();
      f.rows.first['gradingPolicies'] = [fakePolicy('updating', 1)];
      await f.mount(tester);
      expect(f.page.policy?.status, 'updating');
      f.rows.first['gradingPolicies'] = [fakePolicy('completed', 2)];
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(f.page.policy?.revision, 2);
      final requests = f.paths.length;
      await tester.pump(const Duration(seconds: 6));
      expect(f.paths.length, requests);
      await f.close(tester);
    },
  );
  test('legacy links map only known entry points, preserve repeated keys', () {
    Uri? parse(String path) =>
        gradeLevelRedirect(Uri.parse('/configuration$path'));
    expect(parse('?q=drop').toString(), detailsPath);
    expect(parse('/structure?q=keep').toString(), '$detailsPath?q=keep');
    expect(parse('/structure/details'), isNull);
    expect(parse('/other'), isNull);
    for (final modal in {
      'create': 'create-level',
      'delete': 'delete-level',
      'edit': 'edit-level',
      'grading': 'level-grading',
    }.entries) {
      final result = parse(
        '/grade-levels/a%20b/more?gradeLevel=old&modal=${modal.key}&tag=a&tag=b',
      )!;
      expect(result.path, detailsPath);
      expect(result.queryParameters['modal'], modal.value);
      expect(result.queryParameters['gradeLevel'], 'a b');
      expect(result.queryParametersAll['tag'], ['a', 'b']);
    }
    final uri = structureAddress(
      Uri.parse(
        '$detailsPath?levelQ=cycle&q=drop&modal=create&modalTarget=x&modalTab=y&modalStep=confirm&cycle=x&tab=z',
      ),
      'b',
      StructureTab.classes,
    );
    expect(uri.queryParameters, {'levelQ': 'cycle', 'gradeLevel': 'b'});
  });
  testWidgets('canonical grade, latest policy, level filter and scoped retry', (
    tester,
  ) async {
    final f = StructureFixture();
    f.rows.first['gradingPolicies'] = [
      fakePolicy('completed', 1),
      fakePolicy('failed', 3),
      {...fakePolicy('completed', 8), 'academicYearId': 'other'},
    ];
    f.rows.add({
      ...fakeLevel(),
      'id': 'a',
      'name': 'First',
      'cycle': 'Early',
      'order': 0,
    });
    await f.mount(tester, query: '?gradeLevel=level&levelQ=middle');
    expect(f.page.matches.single.id, 'level');
    expect(f.page.policy?.revision, 3);
    await f.page.refreshPolicy(retryFailed: true);
    expect(f.writes.single['expectedRevision'], 3);
    expect(f.writes.single['academicYearId'], 'year');
    f.page.select(f.page.levels.first);
    await tester.pumpAndSettle();
    expect(f.router.address.queryParameters['gradeLevel'], 'a');
    expect(f.router.address.queryParameters['levelQ'], 'middle');
    await f.close(tester);
  });
  testWidgets('stale destructive target never becomes a different deletion', (
    tester,
  ) async {
    final f = StructureFixture();
    await f.mount(tester, query: '?gradeLevel=gone&modal=delete-level');
    expect(f.page.target, isNull);
    expect(f.router.address.queryParameters['gradeLevel'], 'level');
    expect(f.router.address.queryParameters['modal'], isNull);
    await f.close(tester);
  });
  testWidgets('class dependency blocks delete links even for owners', (
    tester,
  ) async {
    final f = StructureFixture();
    f.groups.add({
      'id': 'class',
      'gradeLevelId': 'level',
      'academicYearId': 'year',
      'schoolId': 'one',
    });
    await f.mount(tester, query: '?gradeLevel=level&modal=delete-level');
    expect(f.page.canDelete, isFalse);
    expect(f.page.target, isNull);
    expect(find.text('This grade level has classes.'), findsOneWidget);
    await f.close(tester);
  });
  testWidgets(
    'create, short name, dirty guard and duplicate save suppression',
    (tester) async {
      final f = StructureFixture();
      await f.mount(tester, query: '?modal=create-level');
      final e = f.editor(tester);
      void set(String key, String text) {
        e.fields[key]!.text = text;
        e.change(key, text);
      }

      expect(e.fields['order']!.text, '2');
      set('name', 'Second');
      expect(e.fields['shortName']!.text, 'Second');
      set('shortName', '2nd');
      set('name', 'Second year');
      expect(e.fields['shortName']!.text, '2nd');
      set('order', '0');
      expect(e.ready, isFalse);
      set('order', '2');
      e.close();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();
      f.slow = Completer<void>();
      final saving = e.save();
      await e.save();
      expect(f.writes.length, 1);
      f.slow!.complete();
      await saving;
      await tester.pumpAndSettle();
      expect(f.writes.single['schoolId'], 'one');
      expect(f.page.selected!.name, 'Second year');
      expect(e.isClosed, isTrue);
      await f.close(tester);
    },
  );
  testWidgets(
    'confirm grade changes and retry a partial save without another details write',
    (tester) async {
      final f = StructureFixture()..failGrading = true;
      await f.mount(tester, query: '?modal=level-grading');
      final e = f.editor(tester);
      expect(f.router.address.queryParameters['modal'], 'edit-level');
      e.cycle('Updated');
      e.select(e.data!.scales.single);
      await e.save();
      await tester.pumpAndSettle();
      expect(f.router.address.queryParameters['modalStep'], 'confirm');
      expect(f.writes, isEmpty);
      expect(e.confirming, isTrue);
      await e.save();
      await tester.pumpAndSettle();
      expect(e.partial, isTrue);
      expect(f.writes.length, 2);
      expect(f.writes.last['expectedRevision'], 0);
      expect(f.writes.last['expectedScaleRevision'], 7);
      expect(f.writes.last['confirmed'], true);
      f.failGrading = false;
      await e.save();
      await tester.pumpAndSettle();
      expect(f.writes.length, 3);
      expect(f.writes.last['requestId'], f.writes[1]['requestId']);
      await f.close(tester);
    },
  );
  testWidgets(
    'report-only fixed details are text, historical scale is read-only',
    (tester) async {
      final f = StructureFixture(grants: ['REPORT_CARD_CONFIGURE']);
      f.year['endDate'] = '2020-12-15';
      await f.mount(
        tester,
        query: '?modal=edit-level&modalStep=confirm',
        narrow: true,
      );
      final e = f.editor(tester);
      expect(e.confirming, isFalse);
      expect(e.chooseScale, isFalse);
      expect(e.ready, isFalse);
      expect(find.byType(TextField), findsNothing);
      expect(f.paths.any((p) => p.contains('/grade-scales/')), isFalse);
      await f.close(tester);
    },
  );
  testWidgets('structure readers cannot open edit by URL', (tester) async {
    final f = StructureFixture(grants: ['SCHOOL_STRUCTURE_READ']);
    await f.mount(tester, query: '?modal=edit-level');
    expect(f.page.target, isNull);
    expect(f.page.configure, isFalse);
    expect(f.writes, isEmpty);
    await f.close(tester);
  });
  testWidgets('foreign-school data is never displayed', (tester) async {
    final f = StructureFixture();
    f.rows.first['schoolId'] = 'other';
    await f.mount(tester);
    expect(f.page.data, isNull);
    expect(find.text('Sixth'), findsNothing);
    await f.close(tester);
  });
  testWidgets('dependent subjects protect delete and release on retry', (
    tester,
  ) async {
    final f = StructureFixture()
      ..error = 409
      ..errorCode = 'GRADE_LEVEL_HAS_SUBJECTS';
    await f.mount(tester, query: '?gradeLevel=level&modal=delete-level');
    final e = f.editor(tester);
    await e.save();
    expect(e.issue, LevelIssue.used);
    f.error = null;
    await e.save();
    await tester.pumpAndSettle();
    expect(f.page.levels, isEmpty);
    await f.close(tester);
  });
  testWidgets('narrow large text owner create and in-flight workspace change', (
    tester,
  ) async {
    final f = StructureFixture();
    await f.mount(tester, query: '?modal=create-level', narrow: true);
    final e = f.editor(tester);
    e.fields['name']!.text = 'Seventh';
    e.change('name', 'Seventh');
    e.select(e.data!.scales.single);
    await e.save();
    await tester.pumpAndSettle();
    f.slow = Completer<void>();
    final saving = e.save();
    f.session.active = f.work(school: 'other');
    f.slow!.complete();
    await saving;
    expect(f.writes.length, 1);
    await f.close(tester);
  });
}

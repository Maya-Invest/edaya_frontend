import 'support/feature_fields.dart';
import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart' show Json;
import 'package:edaya_staff/features/subject_catalog/subject_catalog.dart';
import 'package:edaya_staff/features/subject_catalog/subject_catalog_controller.dart';
import 'package:edaya_staff/features/subject_catalog/subject_catalog_page.dart';
import 'package:edaya_staff/features/subject_catalog/subject_compatibility.dart';
import 'package:edaya_staff/features/subject_catalog/subject_link_controller.dart';
import 'package:edaya_staff/features/subject_catalog/subject_editor_controller.dart';
import 'package:edaya_staff/features/subject_catalog/subject_service.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'support/structure_fixture.dart';

const _scope = {
  'schoolId': 'one',
  'gradeLevelId': 'level',
  'academicYearId': 'year',
};

class _Fixture extends StructureFixture {
  _Fixture({
    super.grants = const [
      'SCHOOL_STRUCTURE_READ',
      'ACADEMIC_PROGRAM_MANAGE',
      'REPORT_CARD_CONFIGURE',
      'ACADEMIC_CATALOG_READ',
    ],
  }) {
    path = subjectPath;
    groups.add({..._scope, 'id': 'class'});
  }
  String responseSchool = 'one';
  final subjects = <Json>[
    for (final (i, name) in ['French', 'Physics', 'Music'].indexed)
      {
        'id': 's$i',
        'name': name,
        ..._scope,
        'categoryId': 'science',
        'reportModuleId': i < 2 ? 'm1' : null,
        'coefficient': i + 1,
        'reportOrder': i + 1,
      },
  ];
  int revision = 3;
  Json get catalog => {
    ..._scope,
    'settings': {'academicYearId': 'year', 'revision': revision},
    'subjects': [
      for (final s in subjects) {...s, 'schoolId': responseSchool},
    ],
    'modules': [
      for (final i in [1, 2])
        {..._scope, 'id': 'm$i', 'order': i, 'name': 'Module $i'},
    ],
  };
  @override
  Future<T> request<T>(
    String method,
    String path, {
    TransportRequestOptions? options,
  }) async {
    paths.add(path);
    if (method == 'GET') {
      return subjects.singleWhere((r) => r['id'] == path.split('/').last) as T;
    }
    final body = options!.body as Json;
    if (path.endsWith('/get-report-configuration')) return catalog as T;
    if (path.endsWith('/list')) {
      if (path.contains('/subject-matters/')) {
        return <Json>[
              {
                'id': 'chapter',
                'subjectId': 's0',
                'name': 'Literature',
                'sequenceOrder': 1,
              },
            ]
            as T;
      }
      if (path.contains('/class-subjects/')) {
        return <Json>[
              {'subjectId': 's0', 'id': 'link', 'participationRevision': 6},
            ]
            as T;
      }
      expectSync(body['schoolId'], 'one');
      if (path.contains('/class-groups/')) return groups as T;
      if (path.contains('/academic-disciplines/')) return <Json>[] as T;
      if (path.contains('/subject-categories/')) {
        return <Json>[
              {'schoolId': 'one', 'id': 'science', 'name': 'Science'},
            ]
            as T;
      }
      return rows as T;
    }
    writes.add(body);
    await slow?.future;
    if (error != null) throw ApiError(error!, {'code': errorCode});
    if (path.endsWith('/configure-subject-matter')) return body as T;
    if (path.endsWith('/update-subject')) {
      return {...body, ..._scope, 'id': body['subjectId']} as T;
    }
    if (path.endsWith('/configure-subject')) {
      return {...body, 'schoolId': responseSchool} as T;
    }
    revision++;
    return catalog as T;
  }

  Future<void> open(
    WidgetTester tester, {
    String query = '',
    bool narrow = false,
  }) => mount(
    tester,
    query: query,
    narrow: narrow,
    body: Builder(builder: (_) => SubjectCatalogPage(session.work!)),
  );
  SubjectCatalogController list(WidgetTester tester) => tester
      .element(find.byType(DeskSearchField).last)
      .levit
      .find<SubjectCatalogController>();
  SubjectEditorController form(WidgetTester tester) => tester
      .element(foreground(find.byType(FilledButton)).last)
      .levit
      .find<SubjectEditorController>();
}

void main() {
  test('report aliases keep only the first grade parameter', () {
    const path = '/configuration/report-cards/old-model';
    expect(
      reportSubjectLink(
        Uri.parse('$path?gradeLevel=one&gradeLevel=two&q=x'),
      ).queryParameters,
      {'gradeLevel': 'one'},
    );
    expect(
      reportSubjectLink(
        Uri.parse('$path?gradeLevel=&gradeLevel=two'),
      ).toString(),
      subjectPath,
    );
    expect(reportSubjectLink(Uri.parse(path)).toString(), subjectPath);
  });
  testWidgets('report aliases ignore model ids and stale editor actions', (
    tester,
  ) async {
    for (final source in [
      '/configuration/report-cards',
      '/configuration/report-cards/model',
      '/configuration/structure/details/report-cards',
      '/configuration/structure/details/report-cards/model/extra',
    ]) {
      final f = _Fixture()..path = source;
      await f.open(tester, query: '?gradeLevel=level&modal=delete-level&q=bad');
      expect(f.router.address.path, subjectPath, reason: source);
      expect(f.router.address.queryParameters, {'gradeLevel': 'level'});
      expect(f.writes, isEmpty);
      await f.close(tester);
    }
  });
  test(
    'legacy level matches encoded name or id and retains only trimmed search',
    () {
      const grades = [
        {'id': 'g1', 'name': 'Sixième'},
      ];
      for (final value in ['g1', 'Sixi%C3%A8me']) {
        final input = Uri.parse(
          '$subjectPath/level/$value?q=%20arts%20&modal=delete&x=1',
        );
        expect(subjectLevelDestination(input, grades).queryParameters, {
          'q': 'arts',
          'gradeLevel': 'g1',
        });
      }
      for (final value in ['/unknown', '']) {
        final input = Uri.parse(
          '$subjectPath/level$value?gradeLevel=bad&q=%20',
        );
        expect(subjectLevelDestination(input, grades).toString(), subjectPath);
      }
      final clean = progressionLink(
        Uri.parse(
          '$subjectPath/s0/logbook?x=1&x=2&modal=edit-subject&task=a&tab=logbook&taskPanel=b',
        ),
        'g1',
      );
      expect(clean.path, '$subjectPath/s0/progression');
      expect(clean.queryParametersAll, {
        'x': ['1', '2'],
        'gradeLevel': ['g1'],
      });
    },
  );
  testWidgets(
    'legacy subject route tails do not write or retain stale actions',
    (tester) async {
      for (final entry in [
        '',
        '/level',
        '/level/Sixth',
        '/s0/logbook',
        '/s0',
        '/s0/progression',
      ]) {
        final f = _Fixture()..path = '/configuration/subjects$entry';
        await f.open(tester, query: '?q=Music');
        final expected = entry.startsWith('/s0')
            ? '$subjectPath/s0/progression'
            : subjectPath;
        expect(f.router.address.path, expected, reason: entry);
        expect(f.router.address.queryParameters['q'], 'Music');
        expect(f.writes, isEmpty);
        await f.close(tester);
      }
    },
  );
  testWidgets(
    'subject alias resolves grade, keeps repeated parameters and validates chapter input',
    (tester) async {
      final f = _Fixture()..path = '$subjectPath/s0';
      await f.open(
        tester,
        query: '?modal=add-chapter&gradeLevel=old&tag=one&tag=two',
        narrow: true,
      );
      expect(f.router.address.path, '$subjectPath/s0/progression');
      expect(f.router.address.queryParametersAll['tag'], ['one', 'two']);
      expect(f.router.address.queryParameters['gradeLevel'], 'level');
      final e = f.form(tester);
      e.change('name', 'Introduction');
      e.change('weight', '0');
      expect(e.ready, false);
      e.change('weight', '2');
      e.change('hours', '1,5');
      expect(e.ready, true);
      await e.save();
      await tester.pumpAndSettle();
      expect(f.writes.single['subjectId'], 's0');
      expect(f.writes.single['estimatedHours'], 1.5);
      expect(f.writes.single['sequenceOrder'], 2);
      expect(find.textContaining('Chapters · '), findsOneWidget);
      await f.close(tester);
    },
  );
  testWidgets(
    'class chapter form returns to the originating subject after cancel or save',
    (tester) async {
      for (final save in [false, true]) {
        final f = _Fixture()..path = '$subjectPath/s0/progression';
        const source = '/classes/class/teaching/link/progression?q=focus';
        await f.open(
          tester,
          query:
              '?modal=edit-subject&fromTeaching=${Uri.encodeComponent(source)}',
        );
        final editor = f.form(tester);
        if (save) {
          editor.change('name', 'Updated');
          await editor.save();
        } else {
          editor.close();
        }
        await tester.pumpAndSettle();
        expect(f.router.address.toString(), source);
        expect(f.writes.length, save ? 1 : 0);
        await f.close(tester);
      }
    },
  );
  testWidgets('edit includes revisions and validates workload', (tester) async {
    final f = _Fixture()..path = '$subjectPath/s0/progression';
    await f.open(tester, query: '?modal=edit-subject');
    final e = f.form(tester);
    e.change('minimum', '2');
    e.change('maximum', '1');
    expect(e.ready, false);
    e.change('maximum', '3');
    e.change('optional', 'yes');
    expect(e.ready, true);
    await e.save();
    await tester.pumpAndSettle();
    expect(f.writes.single['expectedParticipationRevisions'], {'link': 6});
    expect(f.writes.single['minPeriodSpan'], 2);
    expect(f.writes.single['isOptional'], true);
    expect(f.writes.single['subjectId'], 's0');
    await f.close(tester);
  });
  testWidgets('read-only subject and stale chapter URLs cannot open an editor', (
    tester,
  ) async {
    for (final readOnly in [true, false]) {
      final f = _Fixture(
        grants: [
          'SCHOOL_STRUCTURE_READ',
          'ACADEMIC_CATALOG_READ',
          'ACADEMIC_PROGRAM_READ',
          if (!readOnly) 'ACADEMIC_PROGRAM_MANAGE',
        ],
      )..path = '$subjectPath/s0/progression';
      await f.open(
        tester,
        query:
            '?modal=delete-chapter&modalTarget=${readOnly ? 'chapter' : 'bad'}',
      );
      expect(find.text('Action unavailable.'), findsOneWidget);
      expect(f.writes, isEmpty);
      await f.close(tester);
    }
  });
  test(
    'module totals use all subjects while filtering. Moves reindex both groups',
    () async {
      final f = _Fixture();
      final catalog = await SubjectService(f.work(), 'level').read();
      final filtered = catalog.groups('Literature', 'science');
      expect(filtered.single.total, 3);
      expect(filtered.single.visible.single.id, 's0');
      expect(catalog.move('s0', 'm1', before: 's0'), isEmpty);
      expect(catalog.move('s0', 'm2'), [
        {'subjectId': 's0', 'moduleId': 'm2', 'order': 1},
        {'subjectId': 's1', 'moduleId': 'm1', 'order': 1},
      ]);
      expect(
        catalog.move('s2', 'm1', before: 's0').map((r) => r['subjectId']),
        ['s2', 's0', 's1'],
      );
      expect(canonicalSubject('Mathematics'), 'Mathématiques');
      expect(
        importedCategory('school:subject-category:LITERARY'),
        'Littéraire',
      );
    },
  );
  test(
    'foreign replies and class-only grants cannot reveal grade data',
    () async {
      final f = _Fixture()..responseSchool = 'other';
      await expectLater(
        SubjectService(f.work(), 'level').read(),
        throwsFormatException,
      );
      final scoped = SubjectService(f.work(narrow: true), 'level');
      expect(scoped.configure || scoped.manage || scoped.inspect, false);
      await expectLater(scoped.read(), throwsA(isA<ApiError>()));
    },
  );
  testWidgets(
    'query filtering disables reordering. Server failure keeps previous order',
    (tester) async {
      final f = _Fixture()..error = 409;
      await f.open(tester, query: '?q=Music');
      final c = f.list(tester);
      expect(c.count, 1);
      await c.move('s2', 'm1');
      expect(f.writes, isEmpty);
      c.clear();
      await tester.pumpAndSettle();
      await c.move('s2', 'm1');
      expect(c.issue, SubjectIssue.stale);
      expect(c.data!.subject('s2')!.moduleId, isNull);
      expect(f.writes.single['expectedRevision'], 3);
      await f.close(tester);
    },
  );
  testWidgets('deep links require report permission and a valid module', (
    tester,
  ) async {
    final f = _Fixture(
      grants: ['SCHOOL_STRUCTURE_READ', 'ACADEMIC_CATALOG_READ'],
    );
    await f.open(tester, query: '?modal=module-delete&modalTarget=m1');
    expect(find.text('Action unavailable.'), findsOneWidget);
    expect(f.paths.any((p) => p.contains('subject-matters')), false);
    expect(f.writes, isEmpty);
    await f.close(tester);
  });
  testWidgets('320px at 200 percent, subject creation and class ids', (
    tester,
  ) async {
    final f = _Fixture();
    await f.open(tester, narrow: true);
    final c = f.list(tester);
    c.open(SubjectAction.create, 'm1');
    await tester.pumpAndSettle();
    final editor = f.form(tester);
    editor.change('name', 'Mathematics');
    editor.change('coefficient', '0');
    expect(editor.ready, false);
    editor.change('coefficient', '2,5');
    expect(editor.ready, true);
    await editor.save();
    await tester.pumpAndSettle();
    final item = f.writes.single;
    expect(item['classSubjectIdsByClassGroupId'], contains('class'));
    expect(item['reportModuleId'], 'm1');
    expect(item['name'], 'Mathématiques');
    expect(item['coefficient'], 2.5);
    expect(tester.takeException(), isNull);
    await f.close(tester);
  });
  testWidgets('joins repeated submissions, ignores stale school replies', (
    tester,
  ) async {
    final f = _Fixture()..slow = Completer();
    await f.open(tester, query: '?modal=module-create');
    final e = f.form(tester);
    e.change('name', 'Arts');
    e.change('mode', 'explicit');
    expect(e.ready, false);
    e.change('weight', '2');
    expect(e.ready, true);
    final first = e.save();
    final second = e.save();
    await tester.pump();
    expect(f.writes, hasLength(1));
    f.session.active = null;
    f.slow!.complete();
    await Future.wait([first, second]);
    expect(f.router.address.queryParameters['modal'], 'module-create');
    await f.close(tester);
  });
}

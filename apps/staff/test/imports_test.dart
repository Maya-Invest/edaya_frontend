import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/features/tools/tools_page.dart';
import 'package:edaya_staff/features/tools/tools_controller.dart';
import 'package:edaya_staff/features/tools/imports/import_controller.dart';
import 'package:edaya_staff/features/tools/imports/import_file.dart';
import 'package:edaya_staff/features/tools/imports/import_kind.dart';
import 'package:edaya_staff/features/tools/imports/import_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'support/finance_fixture.dart';

const path = '/configuration/tools';
const session =
    '$path?task=import&taskPanel=students&taskTarget=batch&taskStep=';
const _grants = [
  'STUDENT_CREATE',
  'STUDENT_READ',
  'ACADEMIC_PROGRAM_MANAGE',
  'PARENT_MANAGE',
  'STAFF_MANAGE',
  'ACCESS_CONTROL_MANAGE',
  'SCHOOL_CONFIGURE',
  'TIMETABLE_MANAGE',
  'ACADEMIC_CATALOG_MANAGE',
  'PAYMENT_RECORD',
  'FINANCIAL_REPORT_READ',
];

class _Files extends FileTransfer {
  final received = <String>[];
  @override
  void save(String filename, String mime, Uint8List bytes) {
    expectSync(bytes, [65]);
    received.add(filename);
  }
}

class _Tools extends FinanceFixture<ToolsController> {
  _Tools({super.grants = _grants});
  final batch = <String, dynamic>{
    'id': 'batch',
    'schoolId': 'one',
    'academicYearId': 'year',
    'createdByStaffId': 'a',
    'createdBySubjectId': 'u',
    'defaultOnExisting': 'M',
    'revision': 2,
    'state': 'validated',
    'previewDigest': 'a' * 64,
    'createdAt': '2026-11-03T10:30:00Z',
  };
  final file = <String, dynamic>{
    'id': 'revision',
    'fileId': 'file',
    'type': 'students',
    'fileName': 'Class.csv',
    'batchId': 'batch',
    'revision': 1,
    'schoolId': 'one',
  };
  final items = <Json>[
    for (var i = 0; i < 55; i++)
      {
        'id': 'row-$i',
        'batchId': 'batch',
        'schoolId': 'one',
        'source': {'fileId': 'file', 'row': i + 2},
        'type': 'students',
        'effectiveMode': 'M',
        'outcome': i == 0 ? 'blocked' : 'pending',
        'issues': <Json>[
          if (i == 0)
            {
              'column': 'target',
              'code': 'IMPORT_TARGET_DECISION_REQUIRED',
              'severity': 'error',
            },
          if (i == 1)
            {'code': 'IMPORT_BIRTH_DATE_REVIEW', 'severity': 'warning'},
        ],
        'raw': {'first_name': 'Trial'},
        'proposed': {'firstName': 'Trial'},
        'current': null,
      },
  ];
  Json get detail => {
    'batch': {...batch},
    'files': [file],
    'rows': items,
    'counts': {'pending': 54, 'blocked': 1},
  };
  late final transfer = _Files();
  int revision = 2;
  String? fail;
  bool finish = false;
  @override
  Workspace work({String school = 'one', bool narrow = false}) {
    final result = super.work(school: school, narrow: narrow);
    result.catalog['years'] = [
      {...year, 'schoolId': school},
    ];
    result.catalog['school'] = {'id': school};
    return result;
  }

  @override
  Widget buildPage(Workspace work) => ToolsPage(work);
  @override
  Future<T> request<T>(
    String method,
    String path, {
    TransportRequestOptions? options,
  }) async {
    expectSync(method, 'POST');
    expectSync(path, startsWith('/core/imports/'));
    final op = path.split('/').last;
    paths.add(op);
    final req = options!.body as Json;
    if (fail == op) throw ApiError(error ?? 409, null);
    switch (op) {
      case 'history':
        return {
              'batches': [
                {...batch},
              ],
            }
            as T;
      case 'settings':
      case 'create':
        writes.add(req);
        batch.addAll({...req, 'state': 'draft', 'previewDigest': null});
        return {...batch} as T;
      case 'template':
      case 'report':
      case 'export':
        final type = req['type'] ?? 'report';
        final x = req['format'] == 'xlsx';
        return {
              'fileName': '$type.${req["format"]}',
              'contentType': x
                  ? 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
                  : 'text/csv',
              'base64': base64Encode([65]),
              if (op == 'export' && req['after'] == null)
                'nextCursor': 'second',
            }
            as T;
      case 'submit':
        writes.add(req);
        return {...file, 'type': req['type']} as T;
      case 'candidates':
        return {
              'revision': revision,
              'candidates': [
                {'id': 'id', 'name': 'Sample'},
              ],
            }
            as T;
      case 'resolve':
      case 'validate':
      case 'retry':
        writes.add(req);
        batch['state'] = 'validated';
        batch['previewDigest'] = 'a' * 64;
        batch['revision']++;
        return detail as T;
      case 'confirm':
        writes.add(req);
        await slow?.future;
        batch['state'] = 'running';
        return {...batch} as T;
      case 'cancel':
        writes.add(req);
        batch['state'] = 'cancelled';
        return {...batch} as T;
      case 'status':
        if (finish) batch['state'] = 'completed';
        return {
              'batch': {...batch},
              'counts': {'created': 54, 'blocked': 1},
            }
            as T;
      case 'detail':
        return detail as T;
      default:
        throw StateError(op);
    }
  }
}

ImportController controller(WidgetTester t) =>
    t.element(find.text('Preview')).levit.find<ImportController>();

void main() {
  testWidgets(
    'tools hub opens canonical task and creates a resumable session',
    (tester) async {
      final f = _Tools();
      await f.open(tester, path);
      expect(f.list.active, isTrue);
      await tester.tap(find.text('Import data'));
      await tester.pumpAndSettle();
      final c = controller(tester);
      expect(c.step, 'settings');
      expect(f.list.current?.panel, 'students');
      c.edit(mode: 'S', date: '2026-02-30');
      await c.saveSettings();
      expect(f.writes, isEmpty);
      c.edit(date: '2026-09-14');
      await c.saveSettings();
      await tester.pumpAndSettle();
      expect(f.router.address.queryParameters['taskTarget'], 'batch');
      expect(f.writes.single, {
        'academicYearId': 'year',
        'defaultOnExisting': 'S',
        'enrollmentEffectiveDate': '2026-09-14',
      });
      final saved = controller(tester);
      expect(saved.step, 'files');
      expect(saved.data?.id, 'batch');
      saved.show('settings');
      await tester.pumpAndSettle();
      expect(controller(tester), same(saved));
      expect(find.text('School year'), findsNothing);
      await f.close(tester);
    },
  );
  testWidgets(
    'legacy URLs normalize and never expose a type without its school grant',
    (tester) async {
      final f = _Tools(grants: ['STUDENT_CREATE', 'STUDENT_READ']);
      await f.open(
        tester,
        '$path?modal=import&modalStep=upload&modalTab=payments',
        narrow: true,
      );
      expect(f.router.address.queryParameters, {
        'task': 'import',
        'taskStep': 'files',
        'taskPanel': 'students',
      });
      expect(f.list.kinds, [ImportKind.students]);
      expect(f.list.parse(Uri.parse('$path?task=generate-timetable')), isNull);
      expect(ImportKind.allowedFor(f.work(narrow: true)), isEmpty);
      expect(f.writes, isEmpty);
      await f.close(tester);
    },
  );
  testWidgets(
    'new records omit empty comparisons and disclose source values on request',
    (tester) async {
      final f = _Tools();
      f.items.first['issues'] = <Json>[
        {
          'code': 'IMPORT_REFERENCE_UNRESOLVED',
          'column':
              '["classGroups",[{"field":"name","value":"Missing group"}],{}]',
          'severity': 'error',
        },
      ];
      await f.open(tester, '${session}preview', narrow: true);
      final c = controller(tester);
      c.changeFilter('blocked');
      c.expand('row-0');
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          'No matching record. Check the reference. · Missing group',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('classGroups'), findsNothing);
      expect(find.textContaining('IMPORT_'), findsNothing);
      expect(find.text('Omitted'), findsNothing);
      expect(find.text('Trial'), findsOneWidget);
      c.toggleSource();
      await tester.pumpAndSettle();
      expect(find.text('first_name · Trial'), findsOneWidget);
      expect(find.text('IMPORT_REFERENCE_UNRESOLVED'), findsOneWidget);
      c.changeFilter('pending');
      expect(c.showSource, isFalse);
      await f.close(tester);
    },
  );
  testWidgets(
    'preview pages and warnings, stale choices and failed validation block approval',
    (tester) async {
      final f = _Tools();
      await f.open(tester, '${session}preview', narrow: true);
      final c = controller(tester);
      expect(c.visible, hasLength(50));
      c.move(1);
      expect(c.visible, hasLength(5));
      final trigger = find.text('Filter');
      await tester.ensureVisible(trigger);
      await tester.tap(trigger);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Result'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Warnings · 1'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Reset filters'), findsOneWidget);
      expect(c.visible.single['id'], 'row-1');
      c.changeFilter('blocked');
      c.expand('row-0');
      await tester.pumpAndSettle();
      f.revision = 5;
      await c.loadChoices('row-0', 'target');
      expect(c.stale, isTrue);
      expect(c.canRun, isFalse);
      await c.refresh();
      f.revision = 2;
      await c.loadChoices('row-0', 'target');
      c.choose('id');
      await c.resolve();
      expect(f.writes.single, {
        'batchId': 'batch',
        'rowId': 'row-0',
        'field': 'target',
        'revision': 2,
        'targetId': 'id',
        'decision': 'update',
      });
      f.fail = 'validate';
      await c.validate();
      expect(c.problem, ImportProblem.conflict);
      expect(c.canRun, isFalse);
      await f.close(tester);
    },
  );
  testWidgets(
    'one digest approval, poll, read completion and retry require a new preview',
    (tester) async {
      final f = _Tools()..slow = Completer<void>();
      await f.open(tester, '${session}execution');
      final c = controller(tester);
      final first = c.execute();
      await tester.pump();
      await c.execute();
      expect(f.writes, hasLength(1));
      f.slow!.complete();
      await first;
      expect(f.writes.single, {
        'batchId': 'batch',
        'revision': 2,
        'previewDigest': 'a' * 64,
      });
      expect(c.canRun, isFalse);
      f.finish = true;
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(c.data!.state, 'completed');
      expect(
        f.paths,
        containsAllInOrder(['confirm', 'detail', 'status', 'detail']),
      );
      await c.retry();
      await tester.pumpAndSettle();
      expect(c.step, 'preview');
      expect(c.data?.revision, 3);
      await c.execute();
      expect(f.paths.where((op) => op == 'confirm'), hasLength(1));
      await f.close(tester);
    },
  );
  testWidgets(
    'running batch requires explicit stop and no polling after scope disposal',
    (tester) async {
      final f = _Tools()..batch['state'] = 'running';
      await f.open(tester, '${session}execution');
      final c = controller(tester);
      await c.stop();
      expect(f.writes, isEmpty);
      c.askStop(true);
      await c.stop();
      expect(c.data!.state, 'cancelled');
      f.batch['state'] = 'running';
      await c.refresh();
      await f.close(tester);
      await tester.pump(const Duration(seconds: 5));
      expect(f.paths, isNot(contains('status')));
    },
  );
  testWidgets(
    'failed detail refresh cannot approve stale data, denial drops private rows',
    (tester) async {
      final f = _Tools();
      await f.open(tester, '${session}execution');
      final c = controller(tester);
      f.fail = 'detail';
      f.error = 503;
      await c.execute();
      expect(c.problem, ImportProblem.refresh);
      expect(c.canRun, isFalse);
      f.error = 403;
      await c.refresh();
      expect(c.data, isNull);
      expect(c.problem, ImportProblem.denied);
      await f.close(tester);
    },
  );
  test(
    'transfer all fourteen kinds with exact bytes, paging and replacement constraints',
    () async {
      final f = _Tools();
      final service = ImportService(f.work(), f.transfer);
      final d = await service.detail('batch');
      expect(ImportKind.values, hasLength(14));
      final input = ImportFile('a.csv', Uint8List.fromList([65]));
      for (final k in ImportKind.values) {
        await service.upload(d, k, input, null);
        expect(f.writes.last['base64'], 'QQ==');
        await service.download('template', 'csv', {'type': k.key}, () => true);
      }
      expect(f.transfer.received, hasLength(14));
      await service.download('export', 'xlsx', {
        'type': 'students',
        'academicYearId': 'year',
      }, () => true);
      expect(
        f.transfer.received,
        containsAllInOrder(['students-1.xlsx', 'students-2.xlsx']),
      );
      await expectLater(
        service.upload(d, ImportKind.teachers, input, 'file'),
        throwsFormatException,
      );
      await service.upload(d, ImportKind.students, input, 'file');
      expect(f.writes.last['fileId'], 'file');
      expect(() => ImportFile.validate('test.png', 1), throwsFormatException);
      expect(
        () => ImportFile.validate('too-big.csv', 5242881),
        throwsFormatException,
      );
    },
  );
  test('foreign school, batch or owner cannot receive writes', () async {
    final f = _Tools();
    final service = ImportService(f.work(), f.transfer);
    f.file['schoolId'] = 'two';
    await expectLater(service.detail('batch'), throwsFormatException);
    f.file['schoolId'] = 'one';
    f.items.first['batchId'] = 'bad';
    await expectLater(service.detail('batch'), throwsFormatException);
    f.items.first['batchId'] = 'batch';
    f.batch['createdByStaffId'] = 'other';
    final d = await service.detail('batch');
    await expectLater(service.change(d, 'confirm'), throwsA(isA<ApiError>()));
    expect(f.writes, isEmpty);
  });
}

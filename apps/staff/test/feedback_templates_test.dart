import 'dart:convert';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/staff_app.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/feedback_templates/feedback_templates_page.dart';
import 'package:edaya_staff/features/feedback_templates/feedback_templates_controller.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'staff_test.dart' show Fixture;

const _list = '/core/queries/list-family-feedback-templates';
const _path = '/configuration/family-feedback-templates';
const _template = {
  'id': 'original',
  'title': 'Original',
  'description': 'School planning',
  'isDefault': true,
  'allowComment': false,
  'questions': [
    {'id': 'b', 'order': 2, 'label': 'Second'},
    {'id': 'a', 'order': 1, 'label': 'First'},
  ],
};

class _Page {
  _Page(this.tester);
  final WidgetTester tester;
  final f = Fixture();
  final lifecycle = LevitScopeLifecycleController();
  final writes = <Json>[];
  late StaffRouter router;
  bool fail = false;
  Future<void> open(
    String query, {
    String? access = 'MANAGE',
    bool narrow = false,
  }) async {
    if (access != null) f.extraGrants.add('FAMILY_FEEDBACK_CAMPAIGN_$access');
    if (narrow) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 800);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(() {
        tester.view.resetDevicePixelRatio();
        tester.view.resetPhysicalSize();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });
    }
    f.responses[_list] = (req) async => [
      _template,
      if (jsonDecode(req.body)['includeArchived'] == true)
        {
          ..._template,
          'id': 'old',
          'title': 'Archived title',
          'archivedAt': '2025-01-03',
        },
    ];
    for (final action in ['create', 'update', 'archive']) {
      f.responses['/core/commands/$action-family-feedback-template'] =
          (req) async {
            final Json payload = jsonDecode(req.body);
            writes.add(payload);
            if (fail) {
              throw ApiError(409, {'code': 'FAMILY_FEEDBACK_TEMPLATE_IN_USE'});
            }
            return {
              ..._template,
              ...payload,
              if (action == 'archive') 'archivedAt': '2026-12-15',
            };
          };
    }
    await tester.pumpWidget(
      LScope(
        lifecycle: lifecycle,
        configure: (scope) {
          configureStaff(
            scope,
            createAuth: f.auth,
            initialLocation: '$_path$query',
          );
          router = scope.find<StaffRouter>();
        },
        child: const StaffApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  FeedbackEditorController get editor => tester
      .element(
        find
            .descendant(
              of: find.byType(FeedbackEditor),
              matching: find.byType(FilledButton),
            )
            .first,
      )
      .levit
      .find<FeedbackEditorController>();
  FeedbackTemplatesController get page => tester
      .element(
        find
            .descendant(
              of: find.byType(FeedbackTemplatesPage),
              matching: find.byType(SingleChildScrollView),
            )
            .first,
      )
      .levit
      .find<FeedbackTemplatesController>();
  Future<void> close() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await closeScopeLifecycleInTest(
      lifecycle,
      pump: tester.pump,
      runAsync: tester.runAsync,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();
  testWidgets('no permission prevents loading even on create URL', (
    tester,
  ) async {
    final s = _Page(tester);
    await s.open('?modal=create', access: null);
    expect(s.f.paths, isNot(contains(_list)));
    expect(find.byType(FeedbackEditor), findsNothing);
    await s.close();
  });
  testWidgets(
    'readers can search descriptions and view archives but not edit',
    (tester) async {
      final s = _Page(tester);
      await s.open(
        '?modal=edit&modalTarget=original&q=PLANNING',
        access: 'READ',
      );
      expect(find.byType(FeedbackEditor), findsNothing);
      expect(find.text('Original'), findsOneWidget);
      s.page.closeEditor();
      await tester.pumpAndSettle();
      s.page.include(true);
      await tester.pumpAndSettle();
      expect(s.page.visible, hasLength(2));
      expect(s.page.manage, isFalse);
      await s.close();
    },
  );
  testWidgets(
    'one to twenty questions, stable IDs and trimmed payload, single active default',
    (tester) async {
      final s = _Page(tester);
      await s.open('?modal=create&ref=a&ref=b');
      final c = s.editor;
      expect(c.valid, isFalse);
      c.remove(0);
      expect(c.questions, hasLength(1));
      for (var i = 0; i < 23; i++) {
        c.add();
      }
      expect(c.questions, hasLength(20));
      while (c.questions.length > 2) {
        c.remove(2);
      }
      c.title.text = '  New  ';
      c.questions.first.label.text = '  Item A ';
      final id = c.questions.first.id;
      c.questions.last.label.text = ' Item B ';
      c.move(0, 1);
      c.toggleDefault(true);
      c.changed();
      await c.save();
      await tester.pumpAndSettle();
      expect(s.writes.single['title'], 'New');
      final qs = rows(s.writes.single['questions']);
      expect(qs.last, {'id': id, 'order': 2, 'label': 'Item A'});
      expect(
        s.page.visible.where((v) => v['isDefault'] == true).single['title'],
        'New',
      );
      expect(s.router.address.queryParametersAll['ref'], ['a', 'b']);
      await s.close();
    },
  );
  testWidgets(
    'edit clears description and retries the same payload with the same request ID',
    (tester) async {
      final s = _Page(tester)..fail = true;
      await s.open('?modal=edit&modalTarget=original', narrow: true);
      final c = s.editor;
      expect(c.questions.first.id, 'a');
      expect(c.valid, isFalse);
      c.description.clear();
      c.changed();
      await c.save();
      await tester.pumpAndSettle();
      expect(c.issue, TemplateIssue.inUse);
      s.fail = false;
      await c.save();
      await tester.pumpAndSettle();
      expect(s.writes, hasLength(2));
      expect(s.writes.first, s.writes.last);
      expect(s.writes.first.containsKey('description'), isTrue);
      expect(s.writes.first['description'], isNull);
      expect(tester.takeException(), isNull);
      await s.close();
    },
  );
  testWidgets(
    'archive requires confirmation, hides archived item and denies stale edit',
    (tester) async {
      final s = _Page(tester);
      await s.open('?modal=archive&modalTarget=original');
      expect(s.writes, isEmpty);
      await s.editor.save();
      await tester.pumpAndSettle();
      expect(s.page.visible, isEmpty);
      s.page.include(true);
      await tester.pumpAndSettle();
      s.router.open(Uri.parse('$_path?modal=edit&modalTarget=old'));
      await tester.pumpAndSettle();
      expect(find.byType(FeedbackEditor), findsNothing);
      expect(s.writes, hasLength(1));
      await s.close();
    },
  );
}

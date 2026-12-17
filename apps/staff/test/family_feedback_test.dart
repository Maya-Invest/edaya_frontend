import 'support/feature_fields.dart';
import 'dart:convert';
import 'package:edaya_staff/app_shell/staff_app.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/features/family_feedback/campaign_detail_controller.dart';
import 'package:edaya_staff/features/family_feedback/campaign_editor_controller.dart';
import 'package:edaya_staff/features/family_feedback/campaign_review_controller.dart';
import 'package:edaya_staff/features/family_feedback/campaigns_page.dart';
import 'package:edaya_staff/features/family_feedback/teacher_feedback_controller.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_testing.dart';
import 'staff_test.dart' show Fixture;

class _Page {
  _Page(this.tester);
  final WidgetTester tester;
  final scope = LevitScopeLifecycleController();
  final f = Fixture();
  late StaffRouter router;
  String status = 'draft';
  String year = 'y';
  final requests = <Json>[], commands = <Json>[];
  Json item() => {
    'id': 'a',
    'academicYearId': year,
    'title': 'Feedback test',
    'templateId': 't',
    'templateTitle': 'Learning',
    'allowComment': true,
    'classGroupIds': ['g'],
    'classCount': 1,
    'opensAt': '2099-02-03T08:00:00Z',
    'closesAt': '2099-02-04T18:00:00Z',
    'status': status,
    'eligibleSlotCount': 9,
    'completedSlotCount': 1,
    'targets': [
      for (final id in ['ok', 'no', 'other'])
        {
          'id': id,
          'canModerate': id != 'no',
          'teacherNameSnapshot': id,
          'classNameSnapshot': '6A',
          'subjectNameSnapshot': 'Physics',
          'themeDraft': 'draft $id',
          'commentCount': 1,
        },
    ],
  };
  Future<void> open(
    String suffix, {
    bool read = true,
    bool write = true,
  }) async {
    f.extraGrants.addAll([
      if (read) 'FAMILY_FEEDBACK_CAMPAIGN_READ',
      if (write) ...[
        'FAMILY_FEEDBACK_CAMPAIGN_MANAGE',
        'FAMILY_FEEDBACK_MODERATE',
        'FAMILY_FEEDBACK_PUBLISH',
      ],
    ]);
    f.responses['/core/staff/feedback/history'] = (r) async => {
      'items': [item()],
      'total': 1,
    };
    f.responses['/core/queries/get-family-feedback-campaign'] = (r) async =>
        item();
    f.responses['/core/queries/get-family-feedback-aggregate-review'] =
        (r) async => {
          'campaignId': 'a',
          'status': status,
          'allowComment': true,
          'targets': [
            for (final id in ['hidden', 'shown'])
              {
                'targetId': id,
                'className': '6A',
                'subjectName': 'Math',
                'teacherName': id,
                'overallSuppressed': id == 'hidden',
                'themes': 'summary $id',
                'responseRate': 0.5,
                'eligibleSlotCount': 4,
                'completedSlotCount': 2,
                'questions': [
                  for (final q in ['small', 'large'])
                    {
                      'questionLabel': 'question $q',
                      'suppressed': q == 'small',
                      'nScored': 4,
                      'distribution': {'1': q == 'small' ? 937 : 928},
                      'nCannotAssess': 2,
                    },
                ],
              },
          ],
        };
    f.responses['/core/queries/list-family-feedback-comments'] = (r) async {
      final Json data = jsonDecode(r.body);
      requests.add(data);
      return {
        'comments': [
          {'comment': "Only ${data['targetId']}"},
        ],
      };
    };
    f.responses['/core/staff/feedback/options'] = (_) async => {
      'templates': [
        {'id': 't', 'title': 'Learning', 'questionCount': 3},
      ],
      'classGroups': [
        {
          'id': 'g',
          'name': '6A',
          'activeStudentCount': 1,
          'subjectTeacherCount': 1,
        },
      ],
    };
    f.responses['/core/queries/preview-family-feedback-audience'] = (_) async =>
        {
          'classCount': 1,
          'targetCount': 1,
          'eligibleSlotCount': 9,
          'completedSlotCount': 1,
          'eligibleStudentCount': 9,
          'warnings': [],
          'blockers': [],
        };
    for (final name in [
      'save-family-feedback-theme-draft',
      for (final k in [
        'create',
        'update',
        'schedule',
        'open',
        'cancel',
        'archive',
        'close',
        'publish',
      ])
        '$k-family-feedback-campaign',
    ]) {
      f.responses['/core/commands/$name'] = (r) async {
        commands.add(jsonDecode(r.body));
        return item();
      };
    }
    await tester.pumpWidget(
      LScope(
        lifecycle: scope,
        configure: (s) {
          configureStaff(
            s,
            createAuth: f.auth,
            initialLocation: '/school/family-feedback$suffix',
          );
          router = s.find<StaffRouter>();
        },
        child: const StaffApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  T findController<T extends Object>() => tester
      .element(
        find
            .descendant(
              of: find.byType(CampaignsPage),
              matching: foreground(find.byType(Text)),
            )
            .last,
      )
      .levit
      .find<T>();
  Future<void> go(String address) async {
    router.open(Uri.parse('/school/family-feedback$address'));
    await tester.pumpAndSettle();
  }

  Future<void> close() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await closeScopeLifecycleInTest(
      scope,
      pump: tester.pump,
      runAsync: tester.runAsync,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  LevitFlutter.ensureInitialized();
  test('teacher summaries require a published, unsuppressed snapshot', () {
    final row = {
      'campaignStatus': 'published',
      'publishedAt': 'then',
      'overallSuppressed': false,
      'themes': 'Clear examples',
    };
    expect(publishedTheme(row), 'Clear examples');
    for (final changes in [
      {'overallSuppressed': true},
      {'overallSuppressed': null},
      {'publishedAt': null},
      {'campaignStatus': 'closed'},
    ]) {
      expect(publishedTheme({...row, ...changes}), isNull);
    }
  });
  test('local calendar rejects rollovers and invalid schedules', () {
    expect(parseTime('2026-02-29 09:00'), isNull);
    expect(parseTime('2028-02-29 09:00'), isNotNull);
    final now = DateTime.utc(2031);
    final draft = {'status': 'draft', 'classCount': 1};
    expect(campaignBlocker(draft, 'open', now), isNull);
    expect(campaignBlocker(draft, 'schedule', now), 'dates');
    expect(
      campaignBlocker({...draft, 'closesAt': '2020-01-01'}, 'open', now),
      'elapsed',
    );
    expect(
      campaignBlocker(
        {'status': 'closed', 'answersPurgedAt': 'then'},
        'publish',
        now,
      ),
      'purged',
    );
    expect(campaignBlocker({'status': 'published'}, 'archive', now), isNull);
  });
  test('teacher assignment compatibility query allowlist', () {
    expect(
      teacherHubAddress(
        Uri.parse(
          '/school/teacher-assignments?q=+art+&q=two&teacher=t&class=+&modal=delete&extra=1',
        ),
      ).toString(),
      '/configuration/tools/teacher-assignments?q=art&teacher=t',
    );
  });
  testWidgets('denied routes do not read history or details', (tester) async {
    final p = _Page(tester);
    await p.open('/a/setup', read: false, write: false);
    expect(p.f.paths.where((s) => s.contains('feedback')), isEmpty);
    await p.close();
  });
  testWidgets(
    'bare id keeps repeated query and refuses late or ungranted actions',
    (tester) async {
      final p = _Page(tester);
      await p.open('/a?x=one&x=two&modal=open', write: false);
      expect(p.router.address.path, '/school/family-feedback/a/setup');
      expect(p.router.address.queryParametersAll['x'], ['one', 'two']);
      expect(p.router.address.queryParameters['modal'], 'open');
      await p.findController<CampaignDetailController>().confirm('open');
      await p.go('/a/moderation');
      expect(p.requests, isEmpty);
      await p.go('/a/results');
      expect(p.f.paths.where((s) => s.endsWith('aggregate-review')), isEmpty);
      expect(p.commands, isEmpty);
      await p.close();
    },
  );
  testWidgets('only current-year detail can render', (tester) async {
    final p = _Page(tester)..year = 'old';
    await p.open('/a/setup');
    expect(find.text('Feedback test'), findsNothing);
    expect(p.commands, isEmpty);
    await p.close();
  });
  testWidgets(
    'setup edits preserve dates and selected classes, and allow clearing dates',
    (tester) async {
      final p = _Page(tester);
      await p.open('/a/setup?modal=edit');
      final c = p.findController<CampaignEditorController>();
      expect(c.ready, isTrue);
      c.date('closesAt', '2021-01-01 00:00');
      expect(c.ready, isFalse);
      c.date('closesAt', '');
      await c.save();
      await tester.pumpAndSettle();
      expect(p.commands.single['closesAt'], isNull);
      expect(p.commands.single['opensAt'], '2099-02-03T08:00:00Z');
      expect(p.commands.single['classGroupIds'], ['g']);
      expect(p.router.address.queryParameters, isEmpty);
      await p.close();
    },
  );
  testWidgets(
    'moderator cannot select restricted comments or write to another target',
    (tester) async {
      final p = _Page(tester)..status = 'closed';
      await p.open('/a/moderation');
      final review =
          p.findController<ReviewController>() as ModerationController;
      expect(p.requests.single['targetId'], 'ok');
      review.select('no');
      expect(p.requests, hasLength(1));
      review.select('other');
      await tester.pumpAndSettle();
      expect(find.text('Only other'), findsOneWidget);
      expect(find.text('Only ok'), findsNothing);
      await p.go('/a/moderation?modal=theme');
      final editor = p.findController<ThemeController>();
      editor.select('no');
      expect(editor.id, 'other');
      editor.select('other');
      editor.change('  Safe themes  ');
      await editor.save();
      await tester.pumpAndSettle();
      expect(p.commands.single['targetId'], 'other');
      expect(p.commands.single['themeDraft'], 'Safe themes');
      await p.close();
    },
  );
  testWidgets('target and question suppression both protect distributions', (
    tester,
  ) async {
    final p = _Page(tester)..status = 'closed';
    await p.open('/a/results');
    expect(find.text('summary hidden'), findsNothing);
    expect(find.text('summary shown'), findsOneWidget);
    expect(find.textContaining('937'), findsNothing);
    expect(find.textContaining('928'), findsOneWidget);
    p.findController<ReviewController>().select('hidden');
    await tester.pumpAndSettle();
    expect(find.textContaining('928'), findsNothing);
    await p.close();
  });
  for (final (state, key) in [
    ('draft', 'schedule'),
    ('scheduled', 'open'),
    ('open', 'close'),
    ('closed', 'publish'),
    ('published', 'archive'),
    ('draft', 'cancel'),
  ]) {
    testWidgets('$state to $key requires explicit confirmation', (
      tester,
    ) async {
      final p = _Page(tester)..status = state;
      await p.open('/a/setup?modal=$key');
      expect(p.commands, isEmpty);
      final detail = p.findController<CampaignDetailController>();
      await detail.confirm('invalid');
      expect(p.commands, isEmpty);
      await detail.confirm(key);
      await tester.pumpAndSettle();
      expect(p.commands.single['id'], 'a');
      expect(p.commands.single['requestId'], isNotEmpty);
      await p.close();
    });
  }
}

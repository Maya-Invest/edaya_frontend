import 'package:edaya_repo/src/execution.dart';
import 'package:test/test.dart';

void main() {
  final hashes = {
    for (final row in destinations.entries)
      row.key: {
        'source': 'tests',
        for (final p in row.value) p: '$p-${row.key}',
      },
  };
  final previous = {
    for (final row in destinations.entries)
      for (final p in row.value) '${p}_${row.key}': {'input': '$p-${row.key}'},
  };
  Json plan(
    String app,
    List<String> tasks, {
    String mode = 'pr',
    List<String> missing = const [],
  }) => planFor(
    {
      'mode': mode,
      'app': app,
      'selected': [app],
      'tasks': {app: tasks},
    },
    {app: hashes[app]},
    {
      if (mode == 'release')
        for (final platform in destinations[app]!)
          if (!missing.contains(platform))
            '${platform}_$app': previous['${platform}_$app'],
    },
  );
  test(
    'Admin publishes with web evidence only, even without any native receipts',
    () {
      final admin = plan('admin', ['web'], mode: 'release', missing: ['web']);
      expect(admin['reserve'], false);
      expect(admin['apps'].keys, ['admin']);
      expect(
        requiredStages(admin, 'admin'),
        containsAll([
          'integration_api',
          'integration_admin',
          'test_web',
          'web_admin',
        ]),
      );
      expect(() => requiredStages(admin, 'teacher'), throwsStateError);
      expect(() => requiredStages(admin, 'all'), throwsStateError);
      final testOnly = plan('admin', ['verify'], mode: 'release');
      expect(testOnly['rust'], false);
      expect(requiredStages(testOnly, 'admin'), [
        'quality_admin',
        'unit_admin',
      ]);
    },
  );
  test(
    'each native release reconciles just its own stores and requires shared evidence',
    () {
      for (final app in ['guardian', 'teacher']) {
        final retry = plan(app, ['ios'], mode: 'release', missing: ['ios']);
        expect(retry['apps'].keys, [app]);
        expect(retry['reserve'], true);
        expect(requiredStages(retry, app), [
          'quality_common',
          'unit_common',
          'integration_api',
          'quality_$app',
          'unit_$app',
          'integration_${app}_v2',
          'ios_$app',
        ]);
        retry['apps'][app]['build']['ios'] = false;
        expect(() => requiredStages(retry, app), throwsStateError);
        final unchanged = plan(app, ['ios'], mode: 'release');
        expect(unchanged['reserve'], false);
        expect(unchanged['apps'][app]['check'], false);
        expect(unchanged['rust'], false);
      }
    },
  );
  test('foreign receipts, tasks or hashes cannot expand the scope', () {
    final ctx = plan('guardian', ['android'])['context'];
    final local = {'guardian': hashes['guardian']};
    expect(() => planFor(ctx, local, previous), throwsStateError);
    expect(() => planFor(ctx, hashes, {}), throwsStateError);
    ctx['tasks']['teacher'] = ['ios'];
    expect(() => planFor(ctx, local, {}), throwsStateError);
  });
  test('PR evidence matches only the affected app and platforms', () {
    final pr = plan('teacher', ['verify', 'integration', 'android']);
    expect(pr['reserve'], false);
    expect(pr['rust'], true);
    expect(requiredStages(pr, 'teacher'), [
      'quality_teacher',
      'unit_teacher',
      'integration_teacher_v2',
      'android_teacher',
    ]);
    pr['apps']['teacher']['check'] = false;
    expect(() => requiredStages(pr, 'teacher'), throwsStateError);
    final ios = plan('teacher', ['ios']);
    expect(ios['rust'], false);
    expect(requiredStages(ios, 'teacher'), ['ios_teacher']);
    ios['apps']['teacher']['build']['ios'] = false;
    expect(() => requiredStages(ios, 'teacher'), throwsStateError);
    expect(requiredStages(plan('teacher', ['integration']), 'teacher'), [
      'integration_teacher_v2',
    ]);
  });
  test('branch and unit-only PRs omit fixtures and platform builds', () {
    for (final check in [
      plan('teacher', ['verify']),
      plan('teacher', ['verify', 'integration', 'ios'], mode: 'branch'),
    ]) {
      expect(check['rust'], false);
      expect(requiredStages(check, 'teacher'), [
        'quality_teacher',
        'unit_teacher',
      ]);
    }
  });
  test('shared tests have no application inputs or store history', () {
    final common = planFor(
      {
        'mode': 'pr',
        'app': 'common',
        'api': false,
        'selected': [],
        'tasks': <String, dynamic>{},
      },
      {},
      {},
    );
    expect(common['rust'], false);
    expect(requiredStages(common, 'common'), ['quality_common', 'unit_common']);
    expect(() => requiredStages(common, 'guardian'), throwsStateError);
  });
  test(
    'test changes and unrelated platform files do not affect native outputs',
    () {
      expect(runtimeFile('apps/admin/tool/build_web.dart', 'web'), true);
      expect(runtimeFile('apps/admin/tool/release-check.ts', 'web'), false);
      expect(runtimeFile('apps/teacher/ios/App.swift', 'android'), false);
      expect(runtimeFile('apps/teacher/ios/App.swift', 'ios'), true);
      expect(
        runtimeFile('packages/edaya_shared/test/foo.dart', 'android'),
        false,
      );
      expect(runtimeFile('packages/edaya_auth/lib/api.dart', 'android'), true);
      expect(
        reachable('app', {
          'app': ['a'],
          'a': ['b'],
          'b': [],
          'other': [],
        }),
        {'app', 'a', 'b'},
      );
      expect(() => reachable('app', {}), throwsStateError);
    },
  );
}

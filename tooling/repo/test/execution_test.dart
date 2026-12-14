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
  Json release({
    List<String> selected = const [],
    List<String> changed = const [],
  }) => planFor(
    {
      'mode': 'release',
      'selected': selected,
      'tasks': {
        for (final app in selected)
          app: ['verify', 'integration', ...destinations[app]!],
      },
      'common': selected.isNotEmpty,
      'api': selected.isNotEmpty,
    },
    hashes,
    {...previous}..removeWhere((k, v) => changed.contains(k)),
  );
  test('Admin-only and unchanged releases never allocate a native build', () {
    final plan = release(changed: ['web_admin']);
    expect(plan['reserve'], false);
    expect(
      requiredStages(plan, 'admin'),
      containsAll([
        'integration_api',
        'integration_admin',
        'test_web',
        'web_admin',
      ]),
    );
    expect(plan['apps']['guardian']['check'], false);
    expect(plan['apps']['teacher']['check'], false);
    expect(() => requiredStages(plan, 'all'), throwsStateError);
    expect(release()['reserve'], false);
  });
  test('native retry runs only the failed store and keeps common checks', () {
    final plan = release(changed: ['ios_guardian']);
    expect(plan['reserve'], true);
    final stages = requiredStages(plan, 'guardian');
    expect(
      stages,
      containsAll([
        'quality_common',
        'unit_common',
        'integration_api',
        'ios_guardian',
        'integration_guardian_v2',
      ]),
    );
    expect(stages, isNot(contains('android_guardian')));
    expect(stages, isNot(contains('ios_teacher')));
    expect(() => requiredStages(plan, 'teacher'), throwsStateError);
    plan['apps']['guardian']['build']['ios'] = false;
    expect(() => requiredStages(plan, 'guardian'), throwsStateError);
  });
  test(
    'shared change reevaluates all destinations without republishing unchanged builds',
    () {
      final plan = release(
        selected: destinations.keys.toList(),
        changed: ['android_teacher'],
      );
      expect(requiredStages(plan, 'guardian'), contains('unit_guardian'));
      expect(requiredStages(plan, 'guardian'), isNot(contains('ios_guardian')));
      expect(requiredStages(plan, 'teacher'), contains('android_teacher'));
      expect(requiredStages(plan, 'admin'), contains('web_admin'));
      expect(release()['apps']['admin']['check'], false);
    },
  );
  Json check(List<String> tasks, {String mode = 'pr'}) => planFor(
    {
      'mode': mode,
      'selected': ['teacher'],
      'tasks': {'teacher': tasks},
      'common': false,
      'api': false,
    },
    hashes,
    {},
  );
  test('PR evidence matches only the affected app and platforms', () {
    final pr = check(['verify', 'integration', 'android']);
    expect(pr['reserve'], false);
    expect(pr['rust'], true);
    expect(requiredStages(pr, 'all'), [
      'quality_teacher',
      'unit_teacher',
      'integration_teacher_v2',
      'android_teacher',
    ]);
    pr['apps']['teacher']['check'] = false;
    expect(() => requiredStages(pr, 'all'), throwsStateError);
    final ios = check(['ios']);
    expect(ios['rust'], false);
    expect(requiredStages(ios, 'all'), ['ios_teacher']);
    ios['apps']['teacher']['build']['ios'] = false;
    expect(() => requiredStages(ios, 'all'), throwsStateError);
    expect(requiredStages(check(['integration']), 'all'), [
      'integration_teacher_v2',
    ]);
  });
  test('branch and unit-only PRs omit fixtures and platform builds', () {
    for (final plan in [
      check(['verify']),
      check(['verify', 'integration', 'ios'], mode: 'branch'),
    ]) {
      expect(plan['rust'], false);
      expect(requiredStages(plan, 'all'), ['quality_teacher', 'unit_teacher']);
    }
  });
  test('shared tests can run without any app or Rust fixture', () {
    final plan = planFor(
      {
        'mode': 'pr',
        'common': true,
        'api': false,
        'selected': [],
        'tasks': <String, dynamic>{},
      },
      hashes,
      {},
    );
    expect(plan['rust'], false);
    expect(requiredStages(plan, 'all'), ['quality_common', 'unit_common']);
  });
  test('test-only release push does not redeploy the live Worker', () {
    final plan = planFor(
      {
        'mode': 'release',
        'common': false,
        'api': false,
        'selected': ['admin'],
        'tasks': {
          'admin': ['verify'],
        },
      },
      hashes,
      previous,
    );
    expect(plan['rust'], false);
    expect(requiredStages(plan, 'admin'), ['quality_admin', 'unit_admin']);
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

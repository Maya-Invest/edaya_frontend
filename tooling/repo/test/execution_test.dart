import 'package:edaya_repo/src/execution.dart';
import 'package:edaya_repo/src/pipeline.dart';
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
    {'mode': 'release', 'selected': selected},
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
  test('PR verifies every task, branch verifies just affected apps', () {
    final context = {
      'mode': 'pr',
      'selected': ['teacher'],
    };
    final pr = planFor(context, hashes, {});
    expect(pr['reserve'], false);
    expect(
      requiredStages(pr, 'all'),
      containsAll([
        'ios_guardian',
        'android_teacher',
        'test_web',
        'integration_admin',
        'quality_admin',
      ]),
    );
    pr['apps']['teacher']['check'] = false;
    expect(() => requiredStages(pr, 'all'), throwsStateError);
    final branch = planFor({...context, 'mode': 'branch'}, hashes, {});
    expect(requiredStages(branch, 'all'), [
      'quality_common',
      'unit_common',
      'quality_teacher',
      'unit_teacher',
    ]);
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
  test('rejects stale or partially completed Admin browser evidence', () {
    final input = {'backendCommit': 'abc', 'schemaFingerprint': 'xyz'};
    final results = {
      'ok': true,
      'backend': 'abc',
      'schema': 'xyz',
      'scenarios': List.generate(
        24,
        (id) => {'id': 'id$id', 'status': 'passed'},
      ),
    };
    checkAdmin(results, input);
    expect(
      () => checkAdmin({...results, 'backend': 'stale'}, input),
      throwsStateError,
    );
    (results['scenarios'] as List).last['status'] = 'incomplete';
    expect(() => checkAdmin(results, input), throwsStateError);
  });
}

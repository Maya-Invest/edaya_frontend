import 'dart:io';
import 'package:edaya_repo/src/pipeline.dart';
import 'package:edaya_repo/src/execution.dart';
import 'package:edaya_repo/src/runtime.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';
import '../bin/backend_ref.dart' as backend;

YamlMap workflow(String name) =>
    loadYaml(
          File(p.join(root, '.github/workflows/$name.yml')).readAsStringSync(),
        )
        as YamlMap;

void main() {
  test('staging and public Flutter builds select the correct API and lock', () {
    expect(releaseDartDefines('staging'), [
      '--dart-define=API_URL=https://staging.api.edayaplus.com',
      '--dart-define=PRODUCTION=false',
      '--dart-define=TEST_OTP_ACCESS=false',
    ]);
    expect(releaseDartDefines('production'), [
      '--dart-define=API_URL=https://api.edayaplus.com',
      '--dart-define=PRODUCTION=true',
      '--dart-define=TEST_OTP_ACCESS=false',
    ]);
  });
  test(
    'match exact backend branches and fall back only to an existing dev',
    () {
      const refs = 'abc\trefs/heads/feature/a\ndef\trefs/heads/dev';
      expect(backend.matchingBranch('feature/a', refs), 'feature/a');
      expect(backend.matchingBranch('feature', refs), 'dev');
      expect(() => backend.matchingBranch('feature', ''), throwsStateError);
    },
  );
  test(
    'each fixture report must match its assigned suite and pinned inputs',
    () {
      final input = {
        'sourceCommit': 'a',
        'backendCommit': 'b',
        'clientChecksum': 'c',
        'dependencyLockChecksum': 'd',
      };
      final results = {
        'commit': 'a',
        'backendCommit': 'b',
        'clientChecksum': 'c',
        'lockSha256': 'd',
        'suites': {
          'api': {
            'passed': true,
            'counts': {'passed': 1, 'total': 1},
          },
        },
      };
      checkIntegration(results, input, 'api');
      expect(
        () => checkIntegration(results, input, 'guardian_v2'),
        throwsStateError,
      );
      for (final counts in [
        {'passed': 0, 'total': 0},
        {'passed': 1, 'total': 2},
      ]) {
        expect(
          () => checkIntegration(
            {
              ...results,
              'suites': {
                'api': {'passed': true, 'counts': counts},
              },
            },
            input,
            'api',
          ),
          throwsStateError,
        );
      }
      for (final key in results.keys) {
        expect(
          () => checkIntegration({...results}..remove(key), input, 'api'),
          throwsStateError,
        );
      }
    },
  );
  test('stage records bind attempt, target and binary contents', () {
    final files = {
      'bundle.aab': digest([1]),
    };
    final inputs = {'attempt': '1', 'environment': 'staging'};
    final record = {'stage': 'android', 'files': files, 'inputs': inputs};
    validateStage(record, 'android', inputs, files);
    expect(
      () => validateStage(record, 'android', inputs, {
        'bundle.aab': digest([2]),
      }),
      throwsStateError,
    );
    expect(() => validateStage(record, 'ios', inputs, files), throwsStateError);
    expect(
      () =>
          validateStage(record, 'android', {...inputs, 'attempt': '2'}, files),
      throwsStateError,
    );
    expect(
      () => validateStage(record, 'android', {
        ...inputs,
        'environment': 'production',
      }, files),
      throwsStateError,
    );
  });
  test('exactly four entry points delegate to the same pipeline', () {
    final entries = <String>[];
    for (final file in files(p.join(root, '.github/workflows'))) {
      final name = p.basenameWithoutExtension(file.path);
      final triggers = (workflow(name)['on'] as YamlMap).keys;
      if (name.startsWith('_')) {
        expect(triggers, ['workflow_call'], reason: name);
      } else {
        entries.add(name);
        final job = workflow(name)['jobs']['pipeline'];
        expect(job['uses'], './.github/workflows/_pipeline.yml');
        if (!name.startsWith('deploy_')) {
          expect(job['secrets'].keys, ['BACKEND_CHECKOUT_TOKEN']);
          expect(workflow(name)['concurrency']['cancel-in-progress'], true);
        }
      }
    }
    expect(
      entries,
      unorderedEquals([
        'branch_check',
        'pr_validation',
        'deploy_testing',
        'deploy_live',
      ]),
    );
    for (final (name, branch, target) in [
      ('deploy_testing', 'staging', 'staging'),
      ('deploy_live', 'main', 'production'),
    ]) {
      final caller = workflow(name);
      expect(caller['on'].keys, unorderedEquals(['push', 'workflow_dispatch']));
      expect(caller['on']['push']['branches'], [branch]);
      expect(caller['jobs']['pipeline']['with']['target'], target);
      expect(caller.containsKey('concurrency'), false);
    }
  });
  test(
    'only release callers forward Cloudflare credentials to Admin publication',
    () {
      const token = 'CLOUDFLARE_API_TOKEN';
      const reference = r'${{ secrets.CLOUDFLARE_API_TOKEN }}';
      for (final entry in ['deploy_testing', 'deploy_live']) {
        expect(
          workflow(entry)['jobs']['pipeline']['secrets'][token],
          reference,
        );
      }
      final pipeline = workflow('_pipeline');
      expect(
        pipeline['on']['workflow_call']['secrets'][token]['required'],
        false,
      );
      final jobs = pipeline['jobs'] as YamlMap;
      for (final name in jobs.keys) {
        final secrets = jobs[name]['secrets'];
        if (name == 'publish_web_admin') {
          expect(secrets, {token: reference});
        } else {
          expect(secrets?[token], isNull, reason: name.toString());
        }
      }
      final deploy = workflow('_deploy_cloudflare');
      expect(deploy['on']['workflow_call']['secrets'][token]['required'], true);
      final publish = deploy['jobs']['publish'];
      expect(publish['if'], contains("context.mode == 'release'"));
      expect(
        publish['environment'],
        r'${{ fromJSON(inputs.plan).context.target }}',
      );
      final step = (publish['steps'] as YamlList).singleWhere(
        (step) => step['env']?[token] != null,
      );
      expect(step['if'], "steps.guard.outputs.publish == 'true'");
      expect(step['env'][token], reference);
      expect(
        step['env']['CLOUDFLARE_ACCOUNT_ID'],
        r'${{ vars.CLOUDFLARE_ACCOUNT_ID }}',
      );
    },
  );
  test(
    'common tests and application builds are parallel with isolated qualification',
    () {
      final jobs = workflow('_pipeline')['jobs'] as YamlMap;
      expect(
        jobs['report']['needs'],
        unorderedEquals(jobs.keys.where((k) => k != 'report')),
      );
      expect(jobs['rust']['needs'], ['gate']);
      expect(jobs['prepare']['needs'], ['gate']);
      expect(jobs['reserve']['if'], contains('.reserve'));
      expect(workflow('_reserve_store_build')['concurrency']['queue'], 'max');
      for (final app in destinations.keys) {
        expect(jobs[app]['needs'], isNot(contains('quality')));
        expect(jobs[app]['needs'], isNot(contains('rust')));
        expect(
          jobs['integration_$app']['needs'],
          unorderedEquals(['fingerprint', 'rust']),
        );
        final needs = jobs['qualify_$app']['needs'];
        expect(
          needs,
          containsAll(['api', 'quality', 'unit', app, 'integration_$app']),
        );
        expect(
          jobs['qualification']['needs'],
          containsAll([app, 'integration_$app']),
        );
        for (final other in destinations.keys.where((x) => x != app)) {
          expect(needs, isNot(contains(other)));
          expect(needs, isNot(contains('integration_$other')));
        }
        final tasks = workflow('_app_$app')['jobs'];
        for (final task in ['quality', 'unit']) {
          expect(tasks[task]['with']['app'], app);
          expect(tasks[task]['secrets'], isNull);
        }
        for (final platform in destinations[app]!) {
          expect(
            tasks[platform]['uses'],
            './.github/workflows/_build_$platform.yml',
          );
          final publish = jobs['publish_${platform}_$app'];
          expect(publish['needs'], contains('qualify_$app'));
          expect(publish['if'], contains('.build.$platform'));
          if (platform != 'web') {
            expect(tasks[platform]['secrets'].keys, [
              '${platform.toUpperCase()}_SIGNING_BUNDLE',
            ]);
          }
        }
      }
    },
  );
  test(
    'one critical section per conflicting destination, never a cross-app matrix',
    () {
      for (final name in [
        '_publish_play',
        '_upload_testflight',
        '_deploy_cloudflare',
      ]) {
        final caller = workflow(name);
        expect(caller['concurrency']['queue'], 'max');
        expect(
          caller['concurrency']['group'],
          contains(name == '_deploy_cloudflare' ? 'target' : 'inputs.app'),
        );
        final job = caller['jobs']['publish'];
        expect(job['strategy'], isNull);
        expect(job['steps'].map((s) => s['id']), contains('guard'));
      }
      final review = workflow('_upload_testflight')['jobs']['review'];
      expect(review['needs'], ['publish']);
      expect(review['if'], contains('production'));
      expect(
        workflow('_submit_app_review')['jobs']['submit']['environment'],
        'production',
      );
    },
  );
  test(
    'release stage files and validation evidence are unique to their app and platform',
    () {
      for (final release in [false, true]) {
        final seen = <String>{};
        for (final entry in nativeStages.entries) {
          final files = buildFiles(entry.key, 'staging', release);
          expect(files, isNotEmpty);
          for (final file in files) {
            expect(seen.add(file), isTrue, reason: file);
            expect(file, contains(entry.value.app));
          }
        }
      }
      expect(() => releaseApps('../another-app'), throwsArgumentError);
    },
  );
}

import 'dart:io';
import 'package:edaya_repo/src/client.dart';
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
  test(
    'Admin uses the shared Flutter job with only the pinned Rust fixture',
    () {
      final job = workflow('_app')['jobs']['integration'];
      expect(job['uses'], './.github/workflows/_integration_app.yml');
      expect(workflow('admin')['jobs']['tasks']['with']['app'], 'admin');
      final runner = workflow('_integration_app');
      final steps = runner['jobs']['integration']['steps'] as YamlList;
      final source = steps.singleWhere(
        (s) => s['with']?['repository'] != null,
      )['with'];
      expect(source['repository'], 'Maya-Invest/edaya_backend_rust');
      expect(source['ref'], r'${{ env.CI_BACKEND_SHA }}');
      expect(runner['env']['SUITE'], contains("inputs.app == 'admin'"));
    },
  );

  test('Guardian installs the Rust PDF renderer before running the suite', () {
    final steps =
        workflow('_integration_app')['jobs']['integration']['steps']
            as YamlList;
    final install = steps.singleWhere(
      (step) =>
          step['run'] ==
          'node_modules/.bin/playwright install --with-deps chromium',
    );
    expect(install['if'], "inputs.app == 'guardian'");
    expect(install['working-directory'], '.ci/rust/tooling/cloudflare');
    final index = steps.indexOf(install);
    expect(
      steps.take(index).map((step) => step['run']),
      contains(contains('bun install --frozen-lockfile')),
    );
    expect(
      steps.skip(index + 1).map((step) => step['run']),
      contains(contains('test rust')),
    );
  });

  test('mobile automation only reads Rust as an external EDaya repository', () {
    for (final file in files(p.join(root, '.github'))) {
      if (!RegExp(r'\.(ya?ml|m?js|ts|sh)$').hasMatch(file.path)) continue;
      expect(
        file.readAsStringSync(),
        isNot(
          matches(
            RegExp(
              r'edaya_backend\b|staff-client|edaya_frontend|FRONTEND_CHECKOUT_TOKEN|\.ci/staff',
              caseSensitive: false,
            ),
          ),
        ),
        reason: file.path,
      );
    }
  });

  test(
    'client inputs require the Rust schema and track contract and lock changes',
    () {
      final dir = Directory.systemTemp.createTempSync('mobile-client-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final sha = 'a' * 40;
      final lock = File(p.join(dir.path, 'Cargo.lock'))
        ..writeAsStringSync('first');
      final schema = File(p.join(dir.path, 'contracts/openapi.json'));
      expect(
        () => clientInputs(dir.path, sha),
        throwsA(isA<FileSystemException>()),
      );
      schema.parent.createSync();
      schema.writeAsStringSync('{"openapi":"3.0.0"}');
      final original = clientInputs(dir.path, sha);
      expect(clientInputs(dir.path, sha).key, original.key);
      expect(clientInputs(dir.path, 'b' * 40).key, isNot(original.key));
      schema.writeAsStringSync('{"openapi":"3.1.0"}');
      final edited = clientInputs(dir.path, sha);
      expect(edited.key, isNot(original.key));
      lock.writeAsStringSync('second');
      expect(clientInputs(dir.path, sha).key, isNot(edited.key));
    },
  );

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
        'schemaFingerprint': 'schema',
      };
      final ids =
          jsonFile(
                p.join(root, 'tooling/integration_tests/scenarios.json'),
              )['api']
              as List;
      final results = {
        'commit': 'a',
        'backendCommit': 'b',
        'clientChecksum': 'c',
        'lockSha256': 'd',
        'schemaFingerprint': 'schema',
        'suites': {
          'api': {
            'passed': true,
            'counts': {'passed': ids.length, 'total': ids.length},
            'scenarios': ids,
          },
        },
      };
      checkIntegration(results, input, 'api');
      expect(
        () => checkIntegration(
          {...results, 'schemaFingerprint': 'stale'},
          input,
          'api',
        ),
        throwsStateError,
      );
      final unregistered =
          jsonFile(
                p.join(root, 'tooling/integration_tests/scenarios.json'),
              )['admin']
              as List;
      expect(
        () => checkIntegration(
          {
            ...results,
            'suites': {
              'admin': {
                'passed': true,
                'counts': {
                  'total': unregistered.length,
                  'passed': unregistered.length,
                },
                'scenarios': [...unregistered.skip(1), 'unknown'],
              },
            },
          },
          input,
          'admin',
        ),
        throwsStateError,
      );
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
  test('automatic triggers delegate once and separate release permissions', () {
    final entries = <String>[];
    for (final file in files(p.join(root, '.github/workflows'))) {
      final name = p.basenameWithoutExtension(file.path);
      final triggers = (workflow(name)['on'] as YamlMap).keys;
      if (name.startsWith('_')) {
        expect(triggers, ['workflow_call'], reason: name);
      } else if (!destinations.containsKey(name)) {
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
  test('one automatic preparation and one manual entry per app', () {
    final jobs = workflow('_pipeline')['jobs'] as YamlMap;
    expect(
      jobs['report']['needs'],
      unorderedEquals(jobs.keys.where((k) => k != 'report')),
    );
    expect(jobs['shared']['uses'], './.github/workflows/_shared.yml');
    final shared = workflow('_shared')['jobs'];
    expect(shared['prepare']['needs'], ['gate']);
    expect(shared['rust']['if'], contains('.rust'));
    expect(shared['fingerprint']['needs'], ['gate', 'prepare']);
    for (final task in ['unit', 'quality', 'api']) {
      expect(jobs[task]['if'], contains(task == 'api' ? '.api' : '.common'));
    }
    expect(jobs['reserve']['if'], contains('.reserve'));
    expect(workflow('_reserve_store_build')['concurrency']['queue'], 'max');
    final tasks = workflow('_app')['jobs'];
    for (final task in ['quality', 'unit', 'integration']) {
      expect(tasks[task]['with']['app'], r'${{ inputs.app }}');
      expect(
        tasks[task]['if'],
        contains(task == 'integration' ? '.integration' : '.verify'),
      );
      if (task != 'integration') expect(tasks[task]['secrets'], isNull);
    }
    expect(tasks['browser']['needs'], ['web']);
    for (final app in destinations.keys) {
      expect(jobs[app]['uses'], './.github/workflows/$app.yml');
      expect(jobs[app]['if'], contains('.apps.$app.check'));
      expect(jobs[app]['needs'], contains('shared'));
      final entry = workflow(app);
      expect(
        entry['on'].keys,
        unorderedEquals(['workflow_dispatch', 'workflow_call']),
      );
      expect(entry['permissions']['contents'], 'read');
      final stages = entry['jobs'];
      expect(stages['prepare']['if'], "inputs.plan == ''");
      expect(stages['prepare']['with']['app'], app);
      expect(stages['prepare']['with']['mode'], 'pr');
      expect(stages['tasks']['uses'], './.github/workflows/_app.yml');
      expect(stages['tasks']['with']['app'], app);
      expect(stages['qualification']['if'], "inputs.plan == ''");
      final needs = jobs['qualify_$app']['needs'];
      expect(needs, containsAll(['api', 'quality', 'unit', app]));
      expect(jobs['qualification']['needs'], contains(app));
      for (final other in destinations.keys.where((x) => x != app)) {
        expect(needs, isNot(contains(other)));
      }
      for (final platform in destinations[app]!) {
        expect(
          tasks[platform]['uses'],
          './.github/workflows/_build_$platform.yml',
        );
        expect(tasks[platform]['if'], contains('.build.$platform'));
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
  });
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

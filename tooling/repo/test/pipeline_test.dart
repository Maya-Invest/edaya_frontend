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
  test('app paths select the right entries before any job starts', () {
    // These workflows use only *, ** and ordered exclusions.
    bool matches(String entry, String file) {
      final paths = workflow(entry)['on']['push']['paths'] as YamlList;
      var included = false;
      for (final glob in paths.cast<String>()) {
        final exclude = glob.startsWith('!');
        final pattern = glob
            .substring(exclude ? 1 : 0)
            .split('**')
            .map((part) => part.split('*').map(RegExp.escape).join('[^/]*'))
            .join('.*');
        if (RegExp(
          '^$pattern'
          r'$',
        ).hasMatch(file))
          included = !exclude;
      }
      return included;
    }

    final entries = [...destinations.keys, 'common'];
    for (final example in {
      'apps/admin/tool/release-check.ts': ['admin'],
      'external_packages/Syncfusion/version/Flutter/Packages/flutter_charts/lib/charts.dart':
          ['admin'],
      'apps/guardian/lib/main.dart': ['guardian'],
      'apps/teacher/ios/Runner/App.swift': ['teacher'],
      '.github/workflows/guardian.yml': ['guardian'],
      'apps/teacher/README.md': <String>[],
      'docs/setup.md': <String>[],
      'pubspec.lock': entries,
      'packages/edaya_shared/lib/session.dart': entries,
      'packages/edaya_auth/test/login.dart': ['common'],
      'tooling/apple/release.rb': ['guardian', 'teacher', 'common'],
      '.github/workflows/_build_web.yml': ['admin'],
      '.github/workflows/_build_ios.yml': ['guardian', 'teacher'],
    }.entries) {
      expect(
        entries.where((name) => matches(name, example.key)),
        example.value,
        reason: example.key,
      );
    }
  });

  test(
    'Admin uses the shared Flutter job with only the pinned Rust fixture',
    () {
      final job = workflow('admin')['jobs']['integration'];
      expect(job['uses'], './.github/workflows/_integration_app.yml');
      expect(job['with']['app'], 'admin');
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
  test(
    'automatic triggers enter independent graphs and filter before scheduling',
    () {
      final entries = <String>[];
      for (final file in files(p.join(root, '.github/workflows'))) {
        final name = p.basenameWithoutExtension(file.path);
        final entry = workflow(name);
        final triggers = entry['on'] as YamlMap;
        if (name.startsWith('_')) {
          expect(triggers.keys, ['workflow_call'], reason: name);
          continue;
        }
        entries.add(name);
        expect(
          triggers.keys,
          unorderedEquals(['push', 'pull_request', 'workflow_dispatch']),
        );
        expect(triggers['push']['paths'], triggers['pull_request']['paths']);
        expect(triggers['pull_request']['branches'], ['main', 'staging']);
        expect(entry['permissions']['contents'], 'read');
        expect(entry['concurrency']['group'], contains('github.workflow'));
        final jobs = entry['jobs'] as YamlMap;
        expect(jobs['prepare']['with']['app'], name);
        expect(jobs['prepare']['uses'], './.github/workflows/_shared.yml');
        if (name == 'common') {
          expect(
            jobs.keys,
            unorderedEquals(['prepare', 'checks', 'qualification']),
          );
          continue;
        }
        expect(triggers['push']['paths'], contains('apps/$name/**'));
        for (final other in destinations.keys.where((x) => x != name)) {
          expect(file.readAsStringSync(), isNot(contains(other)), reason: name);
        }
        expect(
          triggers['workflow_dispatch']['inputs']['release']['default'],
          false,
        );
        expect(
          jobs['report']['needs'],
          unorderedEquals(jobs.keys.where((k) => k != 'report')),
        );
        expect(jobs['report']['with']['app'], name);
        expect(
          jobs['qualification']['needs'],
          containsAll(['integration', 'quality', 'unit', 'release_checks']),
        );
        for (final job in ['integration', 'quality', 'unit', 'qualification']) {
          expect(jobs[job]['with']['app'], name);
          expect(jobs[job]['if'], contains('.apps.$name.'));
        }
        for (final platform in ['web', 'ios', 'android']) {
          final supported = destinations[name]!.contains(platform);
          expect(jobs.containsKey(platform), supported);
          expect(jobs.containsKey('publish_$platform'), supported);
          if (!supported) continue;
          final build = jobs[platform];
          expect(build['uses'], './.github/workflows/_build_$platform.yml');
          expect(build['if'], contains('.build.$platform'));
          expect(jobs['qualification']['needs'], contains(platform));
          final publish = jobs['publish_$platform'];
          expect(publish['needs'], contains('qualification'));
          expect(publish['if'], contains("outputs.release == 'true'"));
          expect(publish['permissions']['deployments'], 'write');
          if (platform != 'web') {
            expect(build['with']['app'], name);
            expect(publish['with']['app'], name);
            expect(
              build['secrets']['${platform.toUpperCase()}_SIGNING_BUNDLE'],
              contains("outputs.release == 'true'"),
            );
          }
        }
        expect(jobs.containsKey('reserve'), name != 'admin');
        expect(jobs.containsKey('browser'), name == 'admin');
      }
      expect(entries, unorderedEquals(['common', ...destinations.keys]));
      expect(workflow('_reserve_store_build')['concurrency']['queue'], 'max');
      expect(workflow('_shared')['jobs']['rust']['if'], contains('.rust'));
    },
  );
  test('only Admin web publication receives Cloudflare credentials', () {
    const token = 'CLOUDFLARE_API_TOKEN';
    const reference = r'${{ secrets.CLOUDFLARE_API_TOKEN }}';
    for (final app in destinations.keys) {
      final jobs = workflow(app)['jobs'] as YamlMap;
      for (final name in jobs.keys) {
        final secrets = jobs[name]['secrets'];
        if (app == 'admin' && name == 'publish_web') {
          expect(secrets, {token: reference});
        } else {
          expect(secrets?[token], isNull, reason: name.toString());
        }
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

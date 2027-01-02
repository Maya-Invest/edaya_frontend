import 'dart:io';
import 'package:edaya_repo/src/client.dart';
import 'package:edaya_repo/src/pipeline.dart';
import 'package:edaya_repo/src/execution.dart';
import 'package:edaya_repo/src/runtime.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';
import '../bin/backend_ref.dart' as backend;
import '../bin/push_checks.dart' as push;

final _workflows = <String, YamlMap>{};
YamlMap workflow(String name) => _workflows.putIfAbsent(name, () {
  final file = File(p.join(root, '.github/workflows/$name.yml'));
  return loadYaml(file.readAsStringSync()) as YamlMap;
});

const events = {
  'push': 'push',
  'pr': 'pull_request',
  'deploy': 'workflow_dispatch',
};
final scopes = ['admin', 'guardian', 'teacher', 'staff', 'entry', 'common'];

Set<String> calledWorkflows(YamlMap entry) {
  final paths = <String>{};
  void visit(YamlMap current) {
    for (final job in (current['jobs'] as YamlMap).values) {
      final uses = job['uses'] as String?;
      if (uses == null || !uses.startsWith('./.github/workflows/')) continue;
      if (paths.add(uses.substring(2))) {
        visit(workflow(p.basenameWithoutExtension(uses)));
      }
    }
  }

  visit(entry);
  return paths;
}

YamlList rustSteps() =>
    (loadYaml(
              File(
                p.join(root, '.github/actions/checks/rust/action.yml'),
              ).readAsStringSync(),
            )
            as YamlMap)['runs']['steps']
        as YamlList;

void main() {
  test('Staff groups partition all test files exactly once', () {
    final dir = p.join(root, 'apps/staff');
    final groups = [
      for (final group in push.staffGroups) push.staffFiles(group, dir),
    ];
    final all =
        Directory(p.join(dir, 'test'))
            .listSync(recursive: true, followLinks: false)
            .whereType<File>()
            .where((f) => f.path.endsWith('_test.dart'))
            .map((f) => p.relative(f.path, from: dir))
            .toList()
          ..sort();
    expect(groups.expand((group) => group), unorderedEquals(all));
    for (final (index, group) in groups.indexed) {
      expect(group, isNotEmpty);
      expect(group, [
        for (var i = index; i < all.length; i += groups.length) all[i],
      ]);
    }
    expect(() => push.staffFiles('other', dir), throwsArgumentError);
    expect(
      () => push.staffFiles('first', p.join(dir, 'missing')),
      throwsStateError,
    );
  });

  test('Native PR finalizes and reports the actual outcome on one runner', () {
    final setup =
        workflow('_prepare_pr')['jobs']['prepare']['steps'] as YamlList;
    final compile = setup.singleWhere(
      (s) => s['name'] == 'Compile native qualification tool',
    );
    expect(
      compile['if'],
      "(inputs.app == 'guardian' || inputs.app == 'teacher') && !fromJSON(steps.gate.outputs.ctx).docs",
    );
    expect(setup.last['if'], compile['if']);
    expect(
      compile['run'],
      contains('dart compile exe tooling/repo/bin/repo.dart'),
    );
    final job = workflow('_native_pr_report')['jobs']['report'];
    final steps = job['steps'] as YamlList;
    expect(job['if'], 'always()');
    expect(steps.first['with']['ref'], r'${{ github.sha }}');
    expect(steps[1]['id'], 'qualification');
    expect(steps[1]['if'], 'inputs.qualify && !cancelled()');
    expect(steps[1]['uses'], './.github/actions/qualify-native-pr');
    expect(steps.last['if'], 'always()');
    expect(steps.last['run'], 'node .github/scripts/report.mjs');
    expect(
      steps.last['env']['QUALIFICATION_RESULT'],
      r'${{ steps.qualification.outcome }}',
    );
    final action = loadYaml(
      File(
        p.join(root, '.github/actions/qualify-native-pr/action.yml'),
      ).readAsStringSync(),
    );
    final checks = action['runs']['steps'] as YamlList;
    expect(steps[1]['env']['MOBILE_APP'], r'${{ inputs.app }}');
    expect(
      setup.last['with']['name'],
      startsWith(r'${{ inputs.app }}-checker-'),
    );
    expect(
      checks.first['with']['name'],
      setup.last['with']['name'].replaceAll('inputs.app', 'env.MOBILE_APP'),
    );
    expect(checks[1]['with']['name'], startsWith('prepared-'));
    expect(
      checks[2]['with']['pattern'],
      startsWith(r'stage-${{ env.MOBILE_APP }}-'),
    );
    expect(checks[3]['run'], contains('ci finalize'));
    expect(
      checks.last['with']['name'],
      startsWith(r'qualified-${{ env.MOBILE_APP }}-'),
    );
    for (final step in checks.where((s) => s['uses'] != null)) {
      expect(
        step['with']['name'] ?? step['with']['pattern'],
        endsWith(r'-${{ github.run_id }}-${{ github.run_attempt }}'),
      );
    }
  });

  test('push and PR reports only fetch the pinned validation script', () {
    final job = workflow('_report')['jobs']['report'];
    final steps = job['steps'] as YamlList;
    expect(job['if'], 'always()');
    expect(
      job['env']['SPARSE_REPORT'],
      contains("github.event_name == 'pull_request'"),
    );
    expect(
      job['env']['SPARSE_REPORT'],
      contains("github.event_name == 'push'"),
    );
    expect(
      job['env']['SPARSE_REPORT'],
      contains("github.ref != 'refs/heads/main'"),
    );
    expect(
      job['env']['SPARSE_REPORT'],
      contains("github.ref != 'refs/heads/staging'"),
    );
    expect(steps.first['if'], "env.SPARSE_REPORT == 'true'");
    expect(steps.first['with']['ref'], r'${{ github.sha }}');
    expect(steps.first['with']['persist-credentials'], false);
    expect(
      steps.first['with']['sparse-checkout'],
      '/.github/scripts/report.mjs',
    );
    expect(steps.first['with']['sparse-checkout-cone-mode'], false);
    expect(steps[1]['if'], "env.SPARSE_REPORT != 'true'");
    expect(steps[1]['uses'], startsWith('actions/checkout@'));
    expect(steps.last['run'], 'node .github/scripts/report.mjs');
    expect(steps.last['if'], isNull);
  });

  test('branch planning reuses frozen inputs and skips unselected work', () {
    final branch = workflow('_prepare_push');
    final job = branch['jobs']['prepare'];
    final steps = job['steps'] as YamlList;
    expect(steps.first['with']['fetch-depth'], 0);
    expect(steps.first['with']['persist-credentials'], false);
    expect(steps[1]['run'], 'node .github/ci/entries.mjs --check');
    expect(steps[2]['id'], 'gate');
    expect(steps[2]['env']['MODE'], 'branch');
    expect(job['outputs']['ctx'], r'${{ steps.gate.outputs.ctx }}');
    expect(job['outputs']['plan'], r'${{ steps.plan.outputs.plan }}');
    final plan = steps.indexWhere((s) => s['id'] == 'plan');
    expect(plan, greaterThan(3));
    expect(steps[plan - 1]['with']['name'], startsWith('prepared-'));
    expect(steps.last['with']['name'], startsWith('execution-plan-'));
    for (final step in steps.skip(3)) {
      expect(step['if'], contains('!fromJSON(steps.gate.outputs.ctx).docs'));
      expect(step['uses'], isNot('./.github/actions/setup'));
    }
    for (final step in steps.skip(plan)) {
      expect(step['if'], contains("inputs.app != 'staff'"));
    }
    final seed = steps.singleWhere(
      (s) => s['uses'] == './.github/actions/flutter',
    )['with']['seed'];
    expect(seed, contains("github.ref == 'refs/heads/dev'"));
    expect(seed, contains('github.event.repository.default_branch'));
  });

  test('Staff PR browser build follows the web task', () {
    expect(
      workflow('staff-pr')['jobs']['browser']['if'],
      contains(
        "contains(fromJSON(needs.prepare.outputs.ctx).tasks.staff, 'web')",
      ),
    );
  });

  test('app paths select the right entries before any job starts', () {
    // These workflows use only *, ** and ordered exclusions.
    bool matches(String entry, String file, String event) {
      final trigger = event == 'pr' ? 'pull_request' : 'push';
      final paths =
          workflow('$entry-$event')['on'][trigger]['paths'] as YamlList;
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
        ).hasMatch(file)) {
          included = !exclude;
        }
      }
      return included;
    }

    final entries = scopes;
    // Check the generated filters against Pub's resolved transitive dependencies.
    final graph = {
      for (final row in jsonFile(
        p.join(root, '.dart_tool/package_graph.json'),
      )['packages'])
        row['name'] as String: (row['dependencies'] as List).cast<String>(),
    };
    final consumers = {
      for (final app in destinations.keys.where((a) => a != 'entry'))
        app: reachable(
          loadYaml(
            File(p.join(root, 'apps', app, 'pubspec.yaml')).readAsStringSync(),
          )['name'],
          graph,
        ),
    };
    for (final trigger in events.keys) {
      for (final example in {
        'tooling/web/worker.mjs': entries,
        'apps/entry/web/.well-known/assetlinks.json': ['entry'],
        'apps/guardian/web/index.html': ['guardian'],
        'apps/staff/lib/main.dart': ['staff'],
        for (final app in consumers.keys)
          'apps/$app/pubspec.yaml': [app, 'common'],
        '.github/ci/publish/stores.job.yml': ['common'],
        '.github/actions/checks/staff/action.yml': ['staff', 'common'],
        '.github/actions/checks/chromium/action.yml': entries,
        '.github/workflows/_native_pr_report.yml': [
          if (trigger == 'pr') ...['guardian', 'teacher'],
        ],
        '.github/actions/checks/rust/action.yml': [
          'admin',
          'guardian',
          'teacher',
          'common',
        ],
        'apps/guardian/lib/main.dart': ['guardian'],
        'apps/teacher/ios/Runner/App.swift': ['teacher'],
        for (final event in events.keys)
          '.github/workflows/guardian-$event.yml': ['guardian'],
        'apps/teacher/README.md': <String>[],
        'docs/setup.md': <String>[],
        'pubspec.lock': entries.where((name) => name != 'entry').toList(),
        for (final package in Directory(
          p.join(root, 'packages'),
        ).listSync().whereType<Directory>())
          if (File(p.join(package.path, 'pubspec.yaml')).existsSync())
            'packages/${p.basename(package.path)}/lib/code.dart': [
              for (final app in entries)
                if (app == 'common' ||
                    (consumers[app]?.contains(p.basename(package.path)) ??
                        false))
                  app,
            ],
        for (final asset in entryAssets.keys)
          asset: ['guardian', 'teacher', 'staff', 'entry', 'common'],
        'packages/edaya_shared/lib/fonts/Inter-Bold.ttf': [
          'guardian',
          'teacher',
          'staff',
          'common',
        ],
        'packages/edaya_workbench/test/button_test.dart': ['common'],
        'packages/edaya_auth/test/login.dart': ['common'],
        'tooling/apple/release.rb': ['guardian', 'teacher', 'common'],
        '.github/workflows/_prepare_staff.yml': <String>[],
        '.github/workflows/_prepare_pr.yml': [if (trigger == 'pr') ...entries],
        '.github/workflows/_prepare_push.yml': [
          if (trigger == 'push') ...entries,
        ],
        '.github/workflows/_prepare.yml': [if (trigger == 'deploy') ...entries],
        '.github/workflows/_gate.yml': [if (trigger == 'deploy') ...entries],
        '.github/workflows/_staff.yml': [if (trigger != 'deploy') 'staff'],
        '.github/workflows/_build_web.yml': [
          if (trigger == 'deploy') ...entries.where(destinations.containsKey),
        ],
        '.github/workflows/_test_web_release.yml': [
          if (trigger == 'deploy') ...entries.where(destinations.containsKey),
        ],
        '.github/workflows/_pr_web.yml': [
          if (trigger == 'pr') ...['admin', 'guardian', 'teacher'],
          if (trigger != 'deploy') 'entry',
        ],
        for (final platform in ['ios', 'android']) ...{
          '.github/workflows/_build_$platform.yml': [
            if (trigger == 'deploy') ...['guardian', 'teacher'],
          ],
          '.github/workflows/_pr_$platform.yml': [
            if (trigger == 'pr') ...['guardian', 'teacher'],
          ],
        },
        '.github/workflows/_integration.yml': [
          if (trigger != 'push') ...[
            'admin',
            'guardian',
            'teacher',
            if (trigger == 'deploy') 'staff',
            'common',
          ],
        ],
        '.github/workflows/_publish_play.yml': [
          if (trigger == 'deploy') ...['guardian', 'teacher'],
        ],
        '.github/workflows/_deploy_cloudflare.yml': [
          if (trigger == 'deploy') ...entries.where(destinations.containsKey),
        ],
      }.entries) {
        expect(
          entries.where((name) => matches(name, example.key, trigger)),
          example.value,
          reason: '$trigger ${example.key}',
        );
      }
    }
  });

  test(
    'Admin uses the shared Flutter job with only the pinned Rust fixture',
    () {
      final job = workflow('admin-pr')['jobs']['integration'];
      expect(job['uses'], './.github/workflows/_integration.yml');
      expect(job['with']['app'], 'admin');
      final runner = workflow('_integration');
      final fixture = (runner['jobs']['integration']['steps'] as YamlList)
          .singleWhere(
            (step) => step['uses'] == './.github/actions/checks/rust',
          );
      expect(
        fixture['with']['backend-token'],
        r'${{ secrets.BACKEND_CHECKOUT_TOKEN }}',
      );
      final steps = rustSteps();
      final source = steps.singleWhere(
        (s) => s['with']?['repository'] != null,
      )['with'];
      expect(source['repository'], 'Maya-Invest/edaya_backend');
      expect(source['ref'], r'${{ env.CI_BACKEND_SHA }}');
      expect(runner['env']['SUITE'], contains("inputs.app == 'admin'"));
    },
  );

  test('Guardian installs the Rust PDF renderer before running the suite', () {
    final runner = workflow('_integration')['jobs']['integration']['runs-on'];
    expect(runner, 'ubuntu-24.04');
    final steps = rustSteps();
    final install = steps.singleWhere(
      (step) => step['uses'] == './.github/actions/checks/chromium',
    );
    expect(install['if'], "inputs.app == 'guardian'");
    expect(install['with']['directory'], '.ci/rust/tooling/cloudflare');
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

  test('Chromium uses the locked shell with a dependency fallback on PRs', () {
    final action = loadYaml(
      File(
        p.join(root, '.github/actions/checks/chromium/action.yml'),
      ).readAsStringSync(),
    );
    final steps = action['runs']['steps'] as YamlList;
    expect(steps.first['if'], "github.event_name == 'pull_request'");
    expect(
      steps.first['run'],
      contains('playwright install --only-shell chromium'),
    );
    expect(steps.first['run'], contains('chromium.launch()'));
    expect(
      steps.first['run'],
      contains('install --with-deps --only-shell chromium'),
    );
    expect(steps.last['if'], "github.event_name != 'pull_request'");
    expect(
      steps.last['run'],
      'node_modules/.bin/playwright install --with-deps chromium',
    );
  });

  test('Admin PR builds and tests the same staged bundle in one job', () {
    final job = workflow('_pr_web')['jobs']['build'];
    expect(job['runs-on'], 'ubuntu-24.04');
    final steps = job['steps'] as YamlList;
    final deploy = workflow('_build_web')['jobs']['build']['steps'] as YamlList;
    expect(steps.take(deploy.length), equals(deploy));
    final browser =
        workflow('_test_web_release')['jobs']['browser']['steps'] as YamlList;
    final tools = browser.indexWhere(
      (s) => s['uses']?.startsWith('oven-sh/setup-bun@') == true,
    );
    expect(
      steps.skip(deploy.length).take(browser.length - tools),
      equals(browser.skip(tools)),
    );
    final transfer = steps
        .skip(deploy.length + browser.length - tools)
        .toList();
    expect(transfer.length, 2);
    expect(transfer.first['run'], 'node .github/scripts/staging-web.mjs seal');
    expect(transfer.last['with']['name'], startsWith('staging-admin-'));
    for (final step in transfer) {
      expect(step['if'], contains("inputs.app == 'admin'"));
      expect(step['if'], contains("github.base_ref == 'staging'"));
    }
    expect(
      steps.where((s) => s['uses'] == './.github/actions/setup'),
      hasLength(1),
    );
    expect(
      steps.where(
        (s) => s['uses']?.startsWith('actions/download-artifact@') == true,
      ),
      isEmpty,
    );
    expect(
      steps
          .where((s) => s['uses'] == './.github/actions/stage')
          .map((s) => s['with']['stage']),
      [r'web_${{ inputs.app }}', 'test_web'],
    );
    expect(
      steps.singleWhere(
        (s) => s['uses'] == './.github/actions/checks/chromium',
      )['with']['directory'],
      'tooling/web',
    );
    expect(
      steps[steps.length - transfer.length - 3]['run'],
      contains('bun tooling/web/release-check.ts'),
    );
    expect(
      steps[steps.length - transfer.length - 2]['run'],
      contains('--dry-run'),
    );
    expect(
      steps[steps.length - transfer.length - 2]['run'],
      contains('diff -qr'),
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
              r'Maya-Invest/edaya_backend[_-]|staff-client|edaya_mobile|edaya_frontend_legacy|FRONTEND_CHECKOUT_TOKEN|\.ci/staff',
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

  test('Staff release requires both Wasm and JavaScript fallback assets', () {
    final dir = Directory.systemTemp.createTempSync('staff-web-');
    addTearDown(() => dir.deleteSync(recursive: true));
    File(p.join(dir.path, 'pubspec.yaml')).createSync();
    Directory(p.join(dir.path, 'apps/guardian')).createSync(recursive: true);
    IOOverrides.runZoned(() {
      File asset(String name) =>
          File(p.join(root, webDirectory('staff'), name));
      for (final name in [
        'index.html',
        'main.dart.js',
        'flutter_bootstrap.js',
        'assets/FontManifest.json',
      ]) {
        asset(name).createSync(recursive: true);
      }
      expect(() => webFiles('staff'), throwsStateError);
      asset('main.dart.wasm').createSync();
      expect(() => webFiles('staff'), throwsStateError);
      asset('main.dart.mjs').createSync();
      expect(webFiles('staff'), hasLength(6));
      asset('main.dart.js').deleteSync();
      expect(() => webFiles('staff'), throwsStateError);
    }, getCurrentDirectory: () => dir);
  });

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
    'Linux preparation seeds only on releases and dev or default branch pushes',
    () {
      final steps =
          workflow('_prepare')['jobs']['prepare']['steps'] as YamlList;
      final flutter = steps.singleWhere(
        (step) => step['uses'] == './.github/actions/flutter',
      );
      expect(
        flutter['with']['seed'],
        r"${{ fromJSON(inputs.ctx).mode == 'release' || (github.event_name == 'push' && (github.ref == 'refs/heads/dev' || github.ref == format('refs/heads/{0}', github.event.repository.default_branch))) }}",
      );
    },
  );

  test('cache maintenance is isolated from app checks and publication', () {
    final warm = workflow('cache-warm');
    expect(warm['permissions'], {'contents': 'read'});
    final job = warm['jobs']['warm'];
    expect(job['if'], contains('github.event.repository.default_branch'));
    expect(job['strategy']['matrix']['runner'], ['ubuntu-24.04', 'macos-15']);
    expect(job['steps'].last['uses'], './.github/actions/flutter');
    expect(job['steps'].last['with']['seed'], 'true');
    final flutter = loadYaml(
      File(
        p.join(root, '.github/actions/flutter/action.yml'),
      ).readAsStringSync(),
    );
    final steps = flutter['runs']['steps'] as YamlList;
    final sdk = steps.singleWhere((step) => step['id'] == 'sdk')['with'];
    final pub = steps.singleWhere((step) => step['id'] == 'pub')['with'];
    expect(sdk['restore-keys'], isNull);
    expect(pub['key'], contains("hashFiles('pubspec.lock')"));
    expect(pub['restore-keys'], r'${{ steps.flutter.outputs.PUB-CACHE-KEY }}-');
    expect(
      steps.any((step) => step['run'] == 'dart pub get --enforce-lockfile'),
      isTrue,
    );
  });

  test('iOS deployment jobs use the Intel macOS runner pool', () {
    for (final (name, job) in [
      ('_build_ios', 'ios'),
      ('_upload_testflight', 'publish'),
      ('_submit_app_review', 'submit'),
    ]) {
      expect(workflow(name)['jobs'][job]['runs-on'], 'macos-15-intel');
    }
  });

  test('unsigned GitHub-hosted builds seed native caches for internal PRs', () {
    for (final platform in ['ios', 'android']) {
      final flow = workflow('_pr_$platform');
      final job = flow['jobs'][platform];
      expect(flow['on']['workflow_call']['secrets'], isNull);
      expect(job['environment'], isNull);
      expect(job['env']['RELEASE_MODE'], 'false');
      expect(
        job['env']['SEED_NATIVE_CACHE'],
        r"${{ github.event_name == 'pull_request' && github.event.pull_request.head.repo.full_name == github.repository }}",
      );
      expect(
        job['runs-on'],
        platform == 'ios'
            ? r"${{ inputs.app == 'teacher' && 'macos-15-intel' || 'macos-15' }}"
            : 'ubuntu-24.04',
      );
      final steps = job['steps'] as YamlList;
      expect(steps.last['with']['stage'], platform + r'_${{ inputs.app }}');
      expect(
        steps.any(
          (step) => step['run']?.contains('ci native $platform') == true,
        ),
        isTrue,
      );
      if (platform == 'android') {
        expect(
          steps.singleWhere(
            (step) =>
                step['uses']?.startsWith('gradle/actions/setup-gradle@') ==
                true,
          )['with']['cache-read-only'],
          r"${{ env.SEED_NATIVE_CACHE != 'true' }}",
        );
      }
    }
    final ios = workflow('_pr_ios')['jobs']['ios'];
    expect(
      (ios['steps'] as YamlList).singleWhere(
        (s) => s['id'] == 'setup',
      )['with']['seed-flutter'],
      r"${{ env.SEED_NATIVE_CACHE == 'true' }}",
    );
    expect(
      ios['env']['DEVELOPER_DIR'],
      '/Applications/Xcode_26.1.1.app/Contents/Developer',
    );
    final steps = ios['steps'] as YamlList;
    final repositories = steps.singleWhere(
      (step) => step['id'] == 'repositories',
    )['with'];
    expect(repositories['key'], contains('runner.arch'));
    expect(repositories['restore-keys'], contains('runner.arch'));
    final compile = steps.indexWhere(
      (step) => step['run']?.contains('ci native ios') == true,
    );
    final saves = steps.where(
      (step) => step['uses']?.startsWith('actions/cache/save@') == true,
    );
    expect(saves, hasLength(2));
    for (final id in ['repositories', 'swift']) {
      final restore = steps.singleWhere((step) => step['id'] == id);
      final save = saves.singleWhere(
        (step) => step['with']['path'] == restore['with']['path'],
      );
      expect(steps.indexOf(save), greaterThan(compile));
      expect(
        save['if'],
        "env.SEED_NATIVE_CACHE == 'true' && steps.$id.outputs.cache-hit != 'true'",
      );
      expect(
        save['with']['key'],
        '\${{ steps.$id.outputs.cache-primary-key }}',
      );
    }
    expect(steps.last['uses'], './.github/actions/stage');
    expect(steps.last['with']['stage'], r'ios_${{ inputs.app }}');
  });

  test(
    'native Deploy workflows still restrict cache writes to release mode',
    () {
      final android =
          workflow('_build_android')['jobs']['android']['steps'] as YamlList;
      final gradle = android.singleWhere(
        (step) =>
            step['uses']?.startsWith('gradle/actions/setup-gradle@') == true,
      );
      expect(gradle['with']['cache-read-only'], r'${{ !inputs.release_mode }}');
      final ios = workflow('_build_ios')['jobs']['ios']['steps'] as YamlList;
      final setup = ios.singleWhere((step) => step['id'] == 'setup');
      expect(setup['with']['seed-flutter'], r'${{ inputs.release_mode }}');
      final repositories = ios.singleWhere(
        (step) => step['id'] == 'repositories',
      )['with'];
      expect(repositories['path'], '.cache/swiftpm/repositories');
      expect(repositories['key'], isNot(contains('inputs.app')));
      final artifacts = ios.singleWhere(
        (step) => step['id'] == 'swift',
      )['with'];
      expect(artifacts['path'], contains('inputs.app'));
      expect(artifacts['restore-keys'], isNull);
      final saves = ios.where(
        (step) => step['uses']?.startsWith('actions/cache/save@') == true,
      );
      expect(saves, hasLength(2));
      for (final save in saves) {
        expect(save['if'], startsWith('inputs.release_mode &&'));
      }
    },
  );

  test(
    'fixture fallback queues by revision and preserves attempt isolation',
    () {
      final jobs = workflow('_prepare_rust')['jobs'];
      final fallback = jobs['fallback'];
      expect(fallback['concurrency']['queue'], 'max');
      expect(
        fallback['concurrency']['group'],
        contains('fromJSON(inputs.ctx).backend'),
      );
      expect(fallback['if'], "needs.backend.outputs.revision == ''");
      final steps = fallback['steps'] as YamlList;
      final cache = steps.singleWhere((step) => step['id'] == 'compiled');
      expect(cache['with']['key'], contains('env.CI_BACKEND_SHA'));
      expect(cache['with']['restore-keys'], isNull);
      final hot = jobs['backend']['steps'] as YamlList;
      final lookup = hot.singleWhere((step) => step['id'] == 'lookup');
      expect(lookup['if'], contains("github.event_name == 'pull_request'"));
      expect(lookup['with'], cache['with']);
      expect(
        hot.singleWhere((step) => step['id'] == 'warm')['run'],
        'node .github/scripts/fixture.mjs cached',
      );
      expect(hot.last['if'], contains("steps.warm.outputs.revision != ''"));
      final build = steps.singleWhere(
        (step) => step['uses'] == './.github/actions/build-fixture',
      );
      expect(build['if'], "steps.cached.outputs.revision == ''");
      for (final job in jobs.values) {
        expect(
          job['steps'].last['with']['name'],
          r'rust-fixture-${{ github.run_id }}-${{ github.run_attempt }}',
        );
      }
    },
  );

  test('one flat entry per scope and trigger with disjoint push branches', () {
    final entries = <String>[];
    for (final file in files(p.join(root, '.github/workflows'))) {
      final name = p.basenameWithoutExtension(file.path);
      expect(p.basename(p.dirname(file.path)), 'workflows');
      if (name.startsWith('_')) {
        expect(workflow(name)['on'].keys, ['workflow_call'], reason: name);
      } else if (name == 'staging-web') {
        final web = workflow(name);
        expect(web['on'].keys, ['push']);
        expect(web['on']['push']['branches'], ['staging']);
        expect(web['jobs']['publish']['environment'], 'staging');
        expect(web['jobs']['publish']['needs'], 'select');
        expect(
          web['jobs']['select']['if'],
          contains("github.run_attempt == '1'"),
        );
      } else if (name == 'staging-source') {
        expect(workflow(name)['on'], {
          'pull_request': {
            'branches': ['staging'],
          },
        });
        expect(workflow(name)['permissions'], isEmpty);
      } else if (name == 'cache-warm') {
        expect(workflow(name)['on'].keys, ['schedule', 'workflow_dispatch']);
      } else {
        entries.add(name);
      }
    }
    expect(
      entries,
      unorderedEquals([
        for (final scope in scopes)
          for (final event in events.keys) '$scope-$event',
      ]),
    );
    for (final scope in scopes) {
      final push = workflow('$scope-push')['on']['push'];
      final pr = workflow('$scope-pr')['on']['pull_request'];
      final deploy = workflow('$scope-deploy')['on']['push'];
      expect(push['branches'], ['**', '!main', '!staging']);
      expect(deploy['branches'], [
        'main',
        if (!{'admin', 'staff'}.contains(scope)) 'staging',
      ]);
      expect(pr['branches'], ['main', 'staging']);
      if (scope != 'common') {
        expect(push['paths'], contains('apps/$scope/**'));
      }
    }
    expect(workflow('_reserve_store_build')['concurrency']['queue'], 'max');
    expect(workflow('_shared')['jobs']['rust']['if'], contains('.rust'));
    expect(workflow('_shared')['jobs'].keys, [
      'gate',
      'prepare',
      'fingerprint',
      'rust',
    ]);
    expect(workflow('_prepare_push')['jobs'].keys, ['prepare']);
    final pr = workflow('_prepare_pr');
    expect(pr['jobs'].keys, ['prepare']);
    final job = pr['jobs']['prepare'];
    expect(
      job['env']['TARGET'],
      contains("github.base_ref == 'main' && 'production'"),
    );
    final steps = job['steps'] as YamlList;
    expect(steps.first['with']['ref'], r'${{ github.sha }}');
    expect(steps[2]['env']['MODE'], 'pr');
    expect(
      steps[2]['env']['BASE_SHA'],
      r'${{ github.event.pull_request.base.sha }}',
    );
    expect(steps[2]['run'], contains('pull_request'));
    for (final step in steps.skip(3)) {
      expect(step['if'], contains('!fromJSON(steps.gate.outputs.ctx).docs'));
    }
    expect(
      steps.singleWhere((step) => step['id'] == 'plan')['if'],
      contains("inputs.app != 'staff'"),
    );
    final release = workflow(
      '_shared',
    )['on']['workflow_call']['outputs']['release']['value'];
    expect(release, isNot(contains("inputs.app != 'staff'")));
    expect(release, contains("inputs.app != 'common'"));
    expect(
      release,
      contains("inputs.source_ref == '' && inputs.backend_ref == ''"),
    );
  });

  for (final scope in scopes) {
    for (final event in events.entries) {
      final name = '$scope-${event.key}';
      final branch = event.key == 'push';
      final pr = event.key == 'pr';
      final deploy = event.key == 'deploy';
      final staticEntry = scope == 'entry';
      final integrated = !staticEntry && scope != 'staff';
      final releaseCapable = destinations.containsKey(scope) && deploy;
      test('$name schedules only the intended jobs and permissions', () {
        final entry = workflow(name);
        expect(
          entry['on'].keys,
          unorderedEquals([event.value, if (deploy) 'push']),
        );
        final trigger = deploy ? 'push' : event.value;
        final paths = (entry['on'][trigger]['paths'] as YamlList)
            .cast<String>();
        final calls = calledWorkflows(entry);
        expect(
          paths.where((path) => path.startsWith('.github/workflows/_')),
          unorderedEquals(calls),
        );
        expect(
          calls.contains('.github/workflows/_prepare_rust.yml'),
          deploy || (pr && integrated),
        );
        expect(calls.contains('.github/workflows/_fingerprint.yml'), deploy);
        expect(
          calls.contains('.github/workflows/_common.yml'),
          deploy && !staticEntry,
        );
        final label = {
          'push': 'Push',
          'pr': 'PR',
          'deploy': 'Deploy',
        }[event.key];
        expect(
          entry['name'],
          '${scope[0].toUpperCase()}${scope.substring(1)} / $label',
        );
        expect(entry['permissions']['contents'], 'read');
        expect(entry['concurrency']['group'], contains('github.workflow'));
        final jobs = entry['jobs'] as YamlMap;
        for (final job in jobs.values) {
          expect(job['uses'], startsWith('./.github/workflows/_'));
        }
        expect(jobs['prepare']['with']['app'], scope);
        final preparation = !deploy ? '_prepare_${event.key}' : '_shared';
        expect(jobs['prepare']['uses'], './.github/workflows/$preparation.yml');
        if (deploy) {
          final inputs = entry['on']['workflow_dispatch']['inputs'];
          expect(
            inputs.keys,
            unorderedEquals([
              'target',
              'source_ref',
              'backend_ref',
              if (releaseCapable) 'release',
            ]),
          );
          expect(inputs['target']['default'], 'staging');
          if (releaseCapable) {
            expect(inputs['release']['default'], false);
            expect(
              jobs['prepare']['with']['release'],
              r'${{ inputs.release || false }}',
            );
          }
        }
        if (!releaseCapable) {
          for (final job in jobs.values) {
            expect(job['permissions'], isNull);
            expect(
              job['secrets']?.keys ?? [],
              everyElement('BACKEND_CHECKOUT_TOKEN'),
            );
          }
          expect(entry['permissions'].values, everyElement('read'));
        }
        if (pr && integrated) {
          expect(jobs['rust']['needs'], ['prepare']);
          expect(jobs['rust']['if'], contains('.rust'));
          final dependent = jobs[scope == 'common' ? 'api' : 'integration'];
          expect(dependent['needs'], ['prepare', 'rust']);
          expect(
            dependent['if'],
            contains(
              'needs.rust.outputs.revision == fromJSON(needs.prepare.outputs.ctx).backend',
            ),
          );
          for (final job in ['quality', 'unit', 'android', 'ios', 'web']) {
            if (jobs.containsKey(job)) expect(jobs[job]['needs'], ['prepare']);
          }
        }
        if (scope == 'common') {
          final checks = deploy
              ? ['checks']
              : [if (pr) 'rust', 'quality', 'unit', if (pr) 'api'];
          if (pr) {
            final guard = jobs['qualification']['with']['checks_passed'];
            for (final job in checks) {
              expect(guard, contains('needs.$job.result =='));
            }
          }
          expect(
            jobs.keys,
            unorderedEquals(['prepare', ...checks, 'qualification']),
          );
          expect(jobs['qualification']['needs'], ['prepare', ...checks]);
          return;
        }
        if (scope == 'staff' && !deploy) {
          expect(
            jobs.keys,
            unorderedEquals(['prepare', 'validate', if (pr) 'browser']),
          );
          expect(jobs['validate']['needs'], ['prepare']);
          expect(jobs['validate']['uses'], './.github/workflows/_staff.yml');
          expect(jobs['validate']['with']['web'], deploy);
          if (pr) {
            expect(jobs['browser']['needs'], ['prepare']);
            expect(jobs['browser']['with']['group'], 'browser');
            expect(jobs['browser']['with']['web'], true);
          }
          if (!deploy) {
            expect(jobs['validate']['strategy']['fail-fast'], false);
            expect(jobs['validate']['strategy']['matrix']['group'], [
              'quality',
              ...push.staffGroups,
            ]);
            expect(jobs['validate']['with']['group'], r'${{ matrix.group }}');
          } else {
            expect(jobs['validate']['strategy'], isNull);
            expect(jobs['validate']['with']['group'], isNull);
          }
          final steps =
              workflow('_staff')['jobs']['validate']['steps'] as YamlList;
          final validation = steps[steps.length - 3];
          expect(validation['uses'], './.github/actions/checks/staff');
          expect(validation['with']['web'], r'${{ inputs.web }}');
          expect(
            steps[steps.length - 2]['run'],
            'node .github/scripts/staging-web.mjs seal',
          );
          expect(steps.last['with']['name'], startsWith('staging-staff-'));
          for (final step in steps.skip(steps.length - 2)) {
            expect(step['if'], contains('inputs.web'));
            expect(step['if'], contains("github.event_name == 'pull_request'"));
            expect(step['if'], contains("github.base_ref == 'staging'"));
          }
          return;
        }

        expect(
          jobs['report']['needs'],
          unorderedEquals(jobs.keys.where((k) => k != 'report')),
        );
        expect(jobs['report']['with']['app'], scope);
        expect(jobs['report']['if'], 'always()');
        final combined = pr && ['guardian', 'teacher'].contains(scope);
        final qualifier = jobs[combined ? 'report' : 'qualification'];
        final guard =
            (combined ? qualifier['with']['qualify'] : qualifier['if'])
                as String;
        if (combined) {
          expect(jobs.containsKey('qualification'), isFalse);
          expect(
            qualifier['uses'],
            './.github/workflows/_native_pr_report.yml',
          );
          expect(qualifier['with']['results'], r'${{ toJSON(needs) }}');
        }
        final row = 'apps.$scope';
        final flags = {
          'quality': '$row.verify',
          'unit': '$row.verify',
          'integration': '$row.integration',
          'rust': 'rust',
          'android': '$row.build.android',
          'ios': '$row.build.ios',
          'web': '$row.build.web',
          'browser': '$row.build.web',
          'release_checks': 'common',
          'reserve': 'reserve',
        };
        expect(guard, contains("needs.prepare.result == 'success'"));
        for (final dependency in qualifier['needs']) {
          if (dependency == 'prepare') continue;
          expect(
            guard,
            contains(
              'needs.$dependency.result == (fromJSON(needs.prepare.outputs.plan).${flags[dependency]!} '
              "&& 'success' || 'skipped')",
            ),
            reason:
                '$name must reject abandoned or unexpectedly skipped $dependency jobs',
          );
        }
        expect(
          qualifier['needs'],
          unorderedEquals(
            jobs.keys.where(
              (k) =>
                  !['qualification', 'report'].contains(k) &&
                  !k.startsWith('publish_'),
            ),
          ),
        );
        expect(jobs.containsKey('integration'), !branch && integrated);
        expect(jobs.containsKey('unit'), !staticEntry);
        expect(jobs.containsKey('quality'), !staticEntry);
        for (final job in [
          if (!branch && integrated) 'integration',
          if (!staticEntry) ...['quality', 'unit'],
          if (!combined) 'qualification',
        ]) {
          expect(jobs[job]['with']['app'], scope);
          if (!branch || job == 'qualification') {
            expect(jobs[job]['if'], contains('.apps.$scope.'));
          } else {
            expect(jobs[job]['if'], "needs.prepare.outputs.plan != ''");
          }
        }
        for (final job in [
          if (!staticEntry) ...['quality', 'unit'],
        ]) {
          expect(jobs[job]['uses'], './.github/workflows/_check.yml');
          expect(jobs[job]['with']['task'], job);
        }
        expect(
          jobs.containsKey('release_checks'),
          releaseCapable && !staticEntry,
        );
        expect(
          jobs.containsKey('reserve'),
          releaseCapable && applicationPaths.containsKey(scope),
        );
        expect(jobs.containsKey('browser'), deploy);
        for (final platform in ['web', 'ios', 'android']) {
          final supported =
              (!branch || staticEntry) &&
              destinations[scope]!.contains(platform);
          expect(jobs.containsKey(platform), supported);
          expect(
            jobs.containsKey('publish_$platform'),
            supported && releaseCapable,
          );
          if (!supported) continue;
          final build = jobs[platform];
          final target = deploy ? 'build' : 'pr';
          expect(build['uses'], './.github/workflows/_${target}_$platform.yml');
          expect(build['if'], contains('.build.$platform'));
          expect(build['with']['app'], scope);
          if (!releaseCapable) {
            expect(build['secrets'], isNull);
            expect(build['with']['release_mode'], isNull);
            continue;
          }
          final publish = jobs['publish_$platform'];
          expect(publish['needs'], contains('qualification'));
          expect(publish['if'], contains("outputs.release == 'true'"));
          expect(publish['permissions']['deployments'], 'write');
          if (platform != 'web') {
            expect(publish['with']['app'], scope);
            expect(jobs['reserve']['permissions']['contents'], 'write');
            expect(
              build['secrets']['${platform.toUpperCase()}_SIGNING_BUNDLE'],
              contains("outputs.release == 'true'"),
            );
          }
        }
      });
    }
  }
  const approval = 'EDAYA_FLUTTER_APPROVAL';
  const approvalRef = r'${{ secrets.EDAYA_FLUTTER_APPROVAL }}';
  const cloudflareToken = 'CLOUDFLARE_API_TOKEN';
  const cloudflareRef = r'${{ secrets.EDAYA_FLUTTER_WORKER_TOKEN }}';

  test('an approved dispatch precedes every release effect', () {
    const push = "github.event_name == 'push'";
    final release = workflow(
      '_shared',
    )['on']['workflow_call']['outputs']['release']['value'];
    expect(release, contains("github.event_name == 'workflow_dispatch'"));
    expect(release, isNot(contains(push)));
    expect(release, contains("github.run_attempt == '1'"));
    for (final effect in {
      '_reserve_store_build': 'reserve',
      '_deploy_cloudflare': 'publish',
      '_publish_play': 'publish',
      '_upload_testflight': 'publish',
      '_submit_app_review': 'submit',
    }.entries) {
      final publisher = workflow(effect.key);
      final secrets = publisher['on']['workflow_call']['secrets'];
      if (effect.key == '_deploy_cloudflare') {
        expect(secrets, isNull);
      } else {
        expect(secrets[approval], isNotNull);
      }
      final job = publisher['jobs'][effect.value];
      expect(job['if'], contains("github.event_name == 'workflow_dispatch'"));
      expect(job['if'], contains("github.run_attempt == '1'"));
      expect(job['if'], contains("github.event.inputs.release == 'true'"));
      expect(job['if'], isNot(contains(push)));
      expect(job['environment'], isNotNull);
      final steps = job['steps'] as YamlList;
      expect(steps[1]['run'], 'node .github/scripts/release.mjs approve');
      expect(steps[1]['env'][approval], approvalRef);
    }
  });

  test('only protected release callers forward approval by name', () {
    const protected = {
      'reserve': '_reserve_store_build',
      'publish_web': '_deploy_cloudflare',
      'publish_android': '_publish_play',
      'publish_ios': '_upload_testflight',
    };
    for (final app in scopes) {
      for (final event in events.keys) {
        final jobs = workflow('$app-$event')['jobs'] as YamlMap;
        for (final name in jobs.keys) {
          final job = jobs[name];
          final secrets = job['secrets'];
          expect(secrets, isNot('inherit'));
          final publisher = protected[name];
          if (publisher != null) {
            expect(destinations.containsKey(app), isTrue);
            expect(event, 'deploy');
            expect(job['uses'], './.github/workflows/$publisher.yml');
            expect(job['if'], contains("outputs.release == 'true'"));
            if (name != 'publish_web') {
              expect(secrets?[approval], approvalRef, reason: '$app $name');
            }
          } else {
            expect(secrets?[approval], isNull, reason: '$app $name');
          }
          if (name == 'publish_web') {
            expect(job['with']['app'], app);
            expect(secrets, isNull);
          } else {
            expect(secrets?[cloudflareToken], isNull, reason: name.toString());
          }
        }
      }
    }
    final review = workflow('_upload_testflight')['jobs']['review'];
    expect(review['uses'], './.github/workflows/_submit_app_review.yml');
    expect(review['secrets'][approval], approvalRef);
  });

  test('only qualified web publication receives Cloudflare credentials', () {
    final deploy = workflow('_deploy_cloudflare');
    expect(deploy['on']['workflow_call']['secrets'], isNull);
    final publish = deploy['jobs']['publish'];
    expect(publish['if'], contains("context.mode == 'release'"));
    expect(
      publish['environment'],
      r'${{ fromJSON(inputs.plan).context.target }}',
    );
    final step = (publish['steps'] as YamlList).singleWhere(
      (step) => step['env']?[cloudflareToken] != null,
    );
    expect(step['if'], "steps.guard.outputs.publish == 'true'");
    expect(step['env'][cloudflareToken], cloudflareRef);
    expect(step['id'], 'worker');
    final receipt = (publish['steps'] as YamlList).singleWhere(
      (step) => step['run'] == 'node .github/scripts/publication.mjs record',
    );
    expect(receipt['env']['WEB_RESULT'], r'${{ steps.worker.outputs.result }}');
    expect(
      step['env']['EDAYA_WEB_PUBLICATION'],
      r'${{ secrets.EDAYA_WEB_PUBLICATION }}',
    );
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
        expect(caller['concurrency']['group'], contains('inputs.app'));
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

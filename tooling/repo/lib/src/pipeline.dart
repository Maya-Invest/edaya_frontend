import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'android.dart' show buildAndroidArtifact;
import 'client.dart';
import 'execution.dart';
import 'integration.dart';
import 'runtime.dart';

final nativeStages = {
  for (final platform in ['android', 'ios'])
    for (final app in applicationPaths.keys)
      '${platform}_$app': (platform: platform, app: app),
};

const preparedPath = '.ci-evidence/prepared.json';
const qualifiedPath = '.ci-evidence/qualification.json';
String fileHash(String path) =>
    digest(File(p.join(root, path)).readAsBytesSync());

void requireEqual(Object? actual, Object? expected, String field) {
  if (jsonEncode(actual) != jsonEncode(expected)) {
    throw StateError('Mismatched $field');
  }
}

Future<Map<String, dynamic>> identity(String target) async {
  final env = Platform.environment;
  final sha = commit(await run(['git', 'rev-parse', 'HEAD'], quiet: true));
  requireEqual(sha, env['CI_SOURCE_SHA'] ?? sha, 'checked-out source');
  final client = checkClient();
  return {
    'sourceCommit': sha,
    'backendCommit': client['backendCommit'],
    'schemaFingerprint': client['schemaFingerprint'],
    'environment': environment(target),
    'apiUrl': releaseApiUrl(target),
    'runId': env['GITHUB_RUN_ID'] ?? 'local',
    'attempt': env['GITHUB_RUN_ATTEMPT'] ?? '1',
    'release': env['RELEASE_MODE'] == 'true',
    'dependencyLockChecksum': fileHash('pubspec.lock'),
    'clientChecksum': fileHash('.generated/client.json'),
    if ((env['EDAYA_STORE_BUILD'] ?? '').isNotEmpty)
      'storeBuild': int.parse(env['EDAYA_STORE_BUILD']!),
  };
}

Future<void> prepareInputs(String target) async {
  final data = await identity(target);
  final lock = File(p.join(root, '.release/pubspec.lock'));
  lock.parent.createSync(recursive: true);
  File(p.join(root, 'pubspec.lock')).copySync(lock.path);
  writeJson(p.join(root, preparedPath), data);
}

Future<Map<String, dynamic>> verifyPrepared(String target) async {
  final data = jsonFile(p.join(root, preparedPath));
  requireEqual(data, await identity(target), 'prepared inputs');
  requireEqual(
    fileHash('.release/pubspec.lock'),
    data['dependencyLockChecksum'],
    'frozen lockfile',
  );
  return data;
}

List<String> buildFiles(String stage, String target, bool release) {
  if (!release) return ['.ci-evidence/native/$stage.json'];
  final build = nativeStages[stage]!;
  final app = build.app;
  final dir = '.release/$app';
  if (build.platform == 'android') {
    return [
      '$dir/manifest.json',
      '$dir/SHA256SUMS',
      '$dir/signatures.json',
      '$dir/android/edaya-$app-$target.aab',
      if (target == 'staging') '$dir/android/edaya-$app-$target.apk',
    ];
  }
  return ['$dir/apple-build.json', '$dir/ios/edaya-$app-$target.ipa'];
}

String webDirectory(String app) {
  if (destinations[app]?.contains('web') != true) {
    throw ArgumentError('Unknown web app $app');
  }
  return '.release/$app/web';
}

Map<String, String> webFiles(String app) {
  final directory = webDirectory(app);
  final dir = Directory(p.join(root, directory));
  if (dir
      .listSync(recursive: true, followLinks: false)
      .any((entry) => entry is Link)) {
    throw StateError('Unexpected web symlink');
  }
  final manifest = hashes(dir.path);
  for (final name in [
    'index.html',
    if (app == 'entry') ...[
      '_headers',
      '.well-known/assetlinks.json',
      '.well-known/apple-app-site-association',
      ...entryAssets.values,
    ] else ...[
      'main.dart.js',
      'flutter_bootstrap.js',
      'assets/FontManifest.json',
      if (wasmWebApps.contains(app)) ...['main.dart.wasm', 'main.dart.mjs'],
    ],
  ]) {
    if (!manifest.containsKey(name)) {
      throw StateError('Missing web asset $name');
    }
  }
  return {
    for (final entry in manifest.entries)
      '$directory/${entry.key}': entry.value,
  };
}

String webDigest(String target, Map<String, String> manifest) => fingerprint([
  environment(target),
  manifest,
  for (final path in webTools) fileHash(path),
]);

Map<String, String> stageFiles(String stage, String target, bool release) {
  if (stage.startsWith('web_')) return webFiles(stage.substring(4));
  final paths = switch (stage) {
    _ when nativeStages.containsKey(stage) => buildFiles(
      stage,
      target,
      release,
    ),
    _
        when stage.startsWith('integration_') &&
            integrationSuites.contains(stage.substring(12)) =>
      [suiteEvidencePath(stage.substring(12))],
    'quality_common' => ['.ci-evidence/staging-runner/summary.json'],
    'unit_common' || 'test_web' => <String>[],
    _
        when destinations.containsKey(stage.replaceFirst('unit_', '')) &&
            stage.startsWith('unit_') =>
      ['.ci-evidence/widgets-${stage.substring(5)}.json'],
    _ when destinations.keys.any((app) => stage == 'quality_$app') =>
      <String>[],
    _ => throw ArgumentError('Unknown qualification stage $stage'),
  };
  return {for (final path in paths) path: fileHash(path)};
}

Json executionPlan(Json input) {
  final plan = jsonDecode(Platform.environment['CI_PLAN']!) as Json;
  final ctx = plan['context'];
  for (final entry in {
    'source': 'sourceCommit',
    'backend': 'backendCommit',
    'run': 'runId',
    'attempt': 'attempt',
    'target': 'environment',
  }.entries) {
    requireEqual(ctx[entry.key], input[entry.value], entry.key);
  }
  requireEqual(ctx['mode'] == 'release', input['release'], 'execution mode');
  validatePlan(plan);
  return plan;
}

Future<void> recordStage(String stage, String target) async {
  final input = await verifyPrepared(target);
  final recordPath = '.ci-evidence/stages/$stage.json';
  final plan = executionPlan(input);
  final app = plan['context']['app'] as String;
  if ((stage.startsWith('web_') || stage == 'test_web') &&
      !requiredStages(plan, app).contains(stage)) {
    throw StateError('Unplanned web stage $stage');
  }
  if (nativeStages.containsKey(stage) &&
      input['release'] == true &&
      input['storeBuild'] == null) {
    throw StateError('A signed native stage requires a reservation');
  }
  if (stage.startsWith('unit_') && stage != 'unit_common') {
    requireEqual(
      jsonFile(
        p.join(root, '.ci-evidence/widgets-${stage.substring(5)}.json'),
      )['fingerprint'],
      sourceFingerprint(),
      'widget fingerprint',
    );
  }
  final files = stageFiles(stage, target, input['release'] as bool);
  writeJson(p.join(root, recordPath), {
    'stage': stage,
    'plan': fingerprint(plan),
    if (stage == 'web_$app' || stage == 'test_web')
      'webDigest': webDigest(target, webFiles(app)),
    'inputs': input,
    'files': files,
  });
  final transfer = Directory(p.join(root, '.ci/transfer', stage));
  if (transfer.existsSync()) transfer.deleteSync(recursive: true);
  for (final path in [recordPath, ...files.keys]) {
    final destination = File(p.join(transfer.path, path));
    destination.parent.createSync(recursive: true);
    File(p.join(root, path)).copySync(destination.path);
  }
}

void checkIntegration(
  Map<String, dynamic> results,
  Map<String, dynamic> input,
  String suite,
) {
  requireEqual(results['commit'], input['sourceCommit'], 'integration source');
  requireEqual(
    results['backendCommit'],
    input['backendCommit'],
    'integration backend',
  );
  requireEqual(
    results['clientChecksum'],
    input['clientChecksum'],
    'integration client',
  );
  requireEqual(
    results['lockSha256'],
    input['dependencyLockChecksum'],
    'integration lock',
  );
  final suites = results['suites'];
  if (suites is! Map || suites.length != 1 || !suites.containsKey(suite)) {
    throw StateError('Expected evidence for $suite only');
  }
  final result = suites[suite];
  final counts = result?['counts'];
  requireEqual(
    results['schemaFingerprint'],
    input['schemaFingerprint'],
    'integration schema',
  );
  final required =
      (jsonFile(p.join(root, 'tooling/integration_tests/scenarios.json'))[suite]
              as List)
          .cast<String>();
  final ids = result?['scenarios'];
  if (ids is! List ||
      ids.length != required.length ||
      !ids.toSet().containsAll(required) ||
      counts?['total'] != required.length) {
    throw StateError(
      'Integration scenarios differ from the registry for $suite',
    );
  }
  if (result?['passed'] != true ||
      counts?['total'] is! int ||
      counts['total'] <= 0 ||
      counts['passed'] != counts['total']) {
    throw StateError('Incomplete integration suite $suite');
  }
}

void validateStage(
  Map<String, dynamic> record,
  String stage,
  Map<String, dynamic> input,
  Map<String, String> files,
) {
  requireEqual(record['inputs'], input, '$stage inputs');
  requireEqual(record['stage'], stage, 'stage name');
  requireEqual(record['files'], files, '$stage evidence files');
}

Future<void> finalize(String target) async {
  final input = await verifyPrepared(target);
  final plan = executionPlan(input);
  final app = Platform.environment['MOBILE_APP'] ?? 'common';
  final required = requiredStages(plan, app);
  final needsNumber =
      input['release'] == true && required.any(nativeStages.containsKey);
  requireEqual(
    input.containsKey('storeBuild'),
    needsNumber,
    'native build allocation',
  );
  final artifacts = <String, dynamic>{};
  String? web;
  for (final stage in required) {
    final record = jsonFile(p.join(root, '.ci-evidence/stages/$stage.json'));
    requireEqual(record['plan'], fingerprint(plan), '$stage plan');
    final files = stageFiles(stage, target, input['release'] as bool);
    final expected = {...input};
    if (!nativeStages.containsKey(stage)) expected.remove('storeBuild');
    validateStage(record, stage, expected, files);
    if (nativeStages.containsKey(stage) || stage == 'web_$app') {
      artifacts[stage] = files;
    }
    if (stage == 'web_$app' || stage == 'test_web') {
      web = webDigest(target, webFiles(app));
      requireEqual(record['webDigest'], web, 'verified web payload');
    }
    if (stage.startsWith('integration_')) {
      checkIntegration(
        jsonFile(p.join(root, files.keys.single)),
        input,
        stage.substring(12),
      );
    }
  }
  writeJson(p.join(root, qualifiedPath), {
    ...input,
    'application': app,
    'stages': required,
    'plan': fingerprint(plan),
    'webDigest': ?web,
    'checks': {
      'verification': true,
      'integration': required.any((stage) => stage.startsWith('integration_')),
    },
    'artifacts': artifacts,
  });
}

Future<void> verifyPublication(String platform, String target) async {
  final input = await verifyPrepared(target);
  requireEqual(input['release'], true, 'release mode');
  final env = Platform.environment;
  requireEqual(
    env['GITHUB_REF'],
    'refs/heads/${backendBranch(target)}',
    'release branch',
  );
  requireEqual(env['GITHUB_SHA'], input['sourceCommit'], 'release revision');
  final report = jsonFile(p.join(root, qualifiedPath));
  for (final entry in input.entries) {
    requireEqual(report[entry.key], entry.value, 'qualified ${entry.key}');
  }
  final plan = executionPlan(input);
  final selected = env['MOBILE_APP']!;
  requireEqual(report['checks'], {
    'verification': true,
    'integration': selected != 'entry',
  }, 'qualification');
  requireEqual(report['application'], selected, 'qualified application');
  requireEqual(report['plan'], fingerprint(plan), 'qualified plan');
  requireEqual(
    report['stages'],
    requiredStages(plan, selected),
    'required stages',
  );
  requireEqual(
    plan['apps'][selected]['build'][platform],
    true,
    'planned publication',
  );
  if (platform == 'web') {
    final manifest = webFiles(selected);
    requireEqual(report['artifacts']['web_$selected'], manifest, 'web files');
    requireEqual(
      report['webDigest'],
      webDigest(target, manifest),
      'web digest',
    );
    return;
  }
  for (final app in releaseApps(selected)) {
    final stage = '${platform}_$app';
    requireEqual(
      report['artifacts']?[stage],
      stageFiles(stage, target, true),
      'qualified $stage files',
    );
  }
}

Future<void> validationBuild(String platform, String target) async {
  final api = releaseApiUrl(target);
  if (!['android', 'ios'].contains(platform)) {
    throw ArgumentError('Expected android or ios');
  }
  for (final app in releaseApps(Platform.environment['MOBILE_APP'])) {
    final cwd = p.join(root, applicationPaths[app]!);
    if (platform == 'android' &&
        File(p.join(cwd, 'android/key.properties')).existsSync()) {
      throw StateError(
        'Validation requires a checkout without distribution signing properties',
      );
    }
    final flags = [
      '--release',
      if (platform == 'ios') ...['--no-pub', '--no-codesign'],
      ...releaseDartDefines(target),
    ];
    if (platform == 'android') {
      await buildAndroidArtifact('apk', flags, cwd: cwd);
    } else {
      await run(['flutter', 'build', 'ios', ...flags], cwd: cwd);
    }
    final file = platform == 'ios'
        ? 'build/ios/iphoneos/Runner.app/Runner'
        : 'build/app/outputs/flutter-apk/app-release.apk';
    writeJson(p.join(root, '.ci-evidence/native/${platform}_$app.json'), {
      'environment': target,
      'apiUrl': api,
      'apps': {app: fileHash(p.join(cwd, file))},
    });
  }
}

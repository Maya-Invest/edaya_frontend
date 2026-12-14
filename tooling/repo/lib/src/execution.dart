import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';
import 'runtime.dart';
import 'client.dart';

typedef Json = Map<String, dynamic>;
const destinations = {
  'admin': ['web'],
  'guardian': ['android', 'ios'],
  'teacher': ['android', 'ios'],
};

String fingerprint(Object value) => digest(utf8.encode(jsonEncode(value)));
String adminUrl(String target) => environment(target) == 'production'
    ? 'https://api-rs.edayaplus.com'
    : 'https://staging.api-rs.edayaplus.com';

Set<String> reachable(String start, Map<String, List<String>> graph) {
  final seen = <String>{};
  void visit(String name) {
    if (!seen.add(name)) return;
    final dependencies = graph[name];
    if (dependencies == null) throw StateError('Unknown dependency $name');
    for (final dependency in dependencies) {
      visit(dependency);
    }
  }

  visit(start);
  return seen;
}

// Keep test-only inputs in the verification hash. Build numbers and opaque
// signing material never participate in the deployment decision.
bool runtimeFile(String path, String platform) {
  final local = path.split('/').skip(2).join('/');
  if (RegExp(
    r'^(test|test_driver|integration_test|example|docs)/|\.md$',
  ).hasMatch(local)) {
    return false;
  }
  if (RegExp(r'^(android|ios|web|macos|linux|windows)/').hasMatch(local)) {
    return local.startsWith('$platform/');
  }
  if (local.startsWith('tool/')) {
    return local == 'tool/worker.mjs' || local == 'tool/build_web.dart';
  }
  return !['analysis_options.yaml', '.metadata', '.gitignore'].contains(local);
}

Future<Json> inputHashes(String target) async {
  final packages =
      jsonFile(p.join(root, '.dart_tool/package_graph.json'))['packages']
          as List;
  final graph = {
    for (final row in packages)
      row['name'] as String: (row['dependencies'] as List).cast<String>(),
  };
  final lock =
      loadYaml(
            File(p.join(root, 'pubspec.lock')).readAsStringSync(),
          )['packages']
          as YamlMap;
  final paths =
      (await run([
          'git',
          'ls-files',
          '-z',
          '--cached',
          '--others',
          '--exclude-standard',
          '--',
          'apps',
          'packages',
          'branding',
          'tooling/apple',
        ], quiet: true)).split('\x00').where((path) => path.isNotEmpty).toList()
        ..sort();
  final cache = <String, String>{};
  String hash(String path) => cache.putIfAbsent(
    path,
    () => digest(File(p.join(root, path)).readAsBytesSync()),
  );
  final client = checkClient();
  final inputs = <String, dynamic>{};
  for (final entry in destinations.entries) {
    final app = entry.key;
    final dir = 'apps/$app';
    final name =
        loadYaml(
              File(p.join(root, dir, 'pubspec.yaml')).readAsStringSync(),
            )['name']
            as String;
    final deps = reachable(name, graph).toList()..sort();
    final selected = paths
        .where(
          (path) =>
              path.startsWith('$dir/') ||
              (path.startsWith('packages/') &&
                  deps.contains(path.split('/')[1])) ||
              path.startsWith('branding/'),
        )
        .toList();
    final base = {
      'target': target,
      'app': app,
      'defines': app == 'admin'
          ? [adminUrl(target), target == 'production']
          : releaseDartDefines(target),
      'dependencies': {for (final dep in deps) dep: lock[dep]},
      'override': loadYaml(
        File(p.join(root, 'pubspec.yaml')).readAsStringSync(),
      )['dependency_overrides'],
      'client': client['artifacts'],
      'sdk': hash('.github/actions/flutter/action.yml'),
    };
    inputs[app] = {
      'source': fingerprint([
        base,
        {for (final path in selected) path: hash(path)},
      ]),
      for (final platform in entry.value)
        platform: fingerprint([
          base,
          platform,
          hash('.github/workflows/_build_$platform.yml'),
          if (platform == 'web') hash('tooling/repo/bin/workflow.dart'),
          if (platform == 'android')
            [
              hash('tooling/repo/lib/src/android.dart'),
              Platform.environment['PLAY_VERSION_CODE_BASE'] ?? '1000000',
            ],
          if (platform == 'ios')
            [
              hash('tooling/apple/release.rb'),
              hash('tooling/apple/Gemfile.lock'),
              jsonFile(p.join(root, 'tooling/apple/apps.json'))[app],
            ],
          if (platform != 'web')
            Platform.environment['${app.toUpperCase()}_${platform.toUpperCase()}_CONFIG_REVISION'] ??
                '',
          {
            for (final path in selected.where(
              (path) => runtimeFile(path, platform),
            ))
              path: hash(path),
          },
        ]),
    };
  }
  return inputs;
}

Json planFor(Json context, Json hashes, Json receipts) {
  final mode = context['mode'];
  if (!['release', 'pr', 'branch'].contains(mode)) {
    throw ArgumentError('Invalid mode');
  }
  final apps = <String, dynamic>{};
  final selected = (context['selected'] as List).cast<String>();
  final tasks = context['tasks'] as Json;
  if (selected.any((app) => !destinations.containsKey(app)) ||
      tasks.keys.any((app) => !selected.contains(app))) {
    throw StateError('Invalid application selection');
  }
  var reserve = false;
  var common = context['common'] as bool;
  var api = mode != 'branch' && context['api'] == true;
  var rust = false;
  for (final entry in destinations.entries) {
    final app = entry.key;
    final affected = selected.contains(app);
    final requested = affected
        ? (tasks[app] as List).cast<String>()
        : <String>[];
    if (affected &&
        (requested.isEmpty ||
            requested.any(
              (task) =>
                  !['verify', 'integration', ...entry.value].contains(task),
            ))) {
      throw StateError('Invalid tasks for $app');
    }
    final build = <String, bool>{};
    for (final platform in entry.value) {
      final previous = receipts['${platform}_$app'];
      final candidate = hashes[app][platform];
      if (candidate is! String || candidate.isEmpty) {
        throw StateError('Missing $app $platform fingerprint');
      }
      // Retry missing or stale deliveries even if a later push touched another
      // app. An affected Worker must also be compared with the live deployment.
      build[platform] = switch (mode) {
        'pr' => requested.contains(platform),
        'release' =>
          previous?['input'] != candidate ||
              (platform == 'web' && requested.contains(platform)),
        _ => false,
      };
    }
    final publishing = mode == 'release' && build.containsValue(true);
    if (publishing) {
      common = api = true;
      if (app != 'admin') reserve = true;
    }
    final integration =
        publishing || (mode != 'branch' && requested.contains('integration'));
    final verify =
        publishing ||
        requested.contains('verify') ||
        (affected && mode == 'branch');
    final check = verify || integration || build.containsValue(true);
    rust = rust || integration;
    apps[app] = {
      'check': check,
      'verify': verify,
      'integration': integration,
      'build': build,
      'hashes': hashes[app],
      'reason': check
          ? 'required'
          : mode == 'release'
          ? 'published'
          : 'outside-change',
    };
  }
  return {
    'context': context,
    'apps': apps,
    'common': common,
    'api': api,
    'rust': api || rust,
    'reserve': reserve,
    'previous': receipts,
  };
}

List<String> requiredStages(Json plan, String scope) {
  final mode = plan['context']['mode'];
  if (scope != 'all' &&
      (mode != 'release' || plan['apps'][scope]?['check'] != true)) {
    throw StateError('Cannot qualify $scope');
  }
  if (scope == 'all' && mode == 'release') {
    throw StateError('Releases qualify per application');
  }
  final hashes = {
    for (final key in destinations.keys) key: plan['apps'][key]['hashes'],
  };
  final expected = planFor(plan['context'], hashes, plan['previous']);
  if (fingerprint(expected) != fingerprint(plan)) {
    throw StateError('Inconsistent application or platform selection');
  }
  final required = [
    if (plan['common'] == true) ...['quality_common', 'unit_common'],
    if (plan['api'] == true) 'integration_api',
  ];
  for (final entry in destinations.entries) {
    final app = entry.key;
    if (scope != 'all' && scope != app) continue;
    final row = plan['apps'][app];
    if (row['verify'] == true) required.addAll(['quality_$app', 'unit_$app']);
    if (row['integration'] == true) {
      required.add(
        app == 'admin' ? 'integration_admin' : 'integration_${app}_v2',
      );
    }
    for (final platform in entry.value) {
      if (row['build'][platform] == true) {
        required.add('${platform}_$app');
        if (platform == 'web') required.add('test_web');
      }
    }
  }
  return required;
}

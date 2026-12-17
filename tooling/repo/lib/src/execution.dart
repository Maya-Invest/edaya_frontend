import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';
import 'runtime.dart';
import 'client.dart';

typedef Json = Map<String, dynamic>;
const destinations = {
  'admin': ['web'],
  'staff': ['web'],
  'entry': ['web'],
  'guardian': ['android', 'ios', 'web'],
  'teacher': ['android', 'ios', 'web'],
};

String fingerprint(Object value) => digest(utf8.encode(jsonEncode(value)));

const webTools = [
  'tooling/web/cloudflare.config.ts',
  'tooling/web/worker.mjs',
  'tooling/web/package-lock.json',
];
final entryAssets = {
  'packages/edaya_shared/assets/brand/edaya-horizontal-couleur.png': 'logo.png',
  for (final font in [
    'Inter-Regular.ttf',
    'Poppins-SemiBold.ttf',
    'Inter-OFL.txt',
    'Poppins-OFL.txt',
  ])
    'packages/edaya_shared/assets/fonts/$font': font,
};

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
    return platform == 'web' &&
        const ['tool/build_web.dart', 'tool/main_web.dart'].contains(local);
  }
  return !['analysis_options.yaml', '.metadata', '.gitignore'].contains(local);
}

Future<Json> inputHashes(String target, String app) async {
  if (app == 'common') return {};
  final platforms = destinations[app];
  if (platforms == null) throw StateError('Unknown application $app');
  final cache = <String, String>{};
  String hash(String path) => cache.putIfAbsent(
    path,
    () => digest(File(p.join(root, path)).readAsBytesSync()),
  );
  final webInputs = [
    for (final path in [...webTools, 'tooling/repo/bin/workflow.dart'])
      hash(path),
  ];
  if (app == 'entry') {
    final source = fingerprint({
      for (final file in files('$root/apps/entry/web'))
        p.relative(file.path, from: root): hash(
          p.relative(file.path, from: root),
        ),
      for (final path in entryAssets.keys) path: hash(path),
    });
    return {
      app: {
        'source': source,
        'web': fingerprint([
          target,
          app,
          source,
          webInputs,
          hash('.github/workflows/_build_web.yml'),
        ]),
      },
    };
  }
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
  final dir = 'apps/$app';
  final name =
      loadYaml(
            File(p.join(root, dir, 'pubspec.yaml')).readAsStringSync(),
          )['name']
          as String;
  final deps = reachable(name, graph).toList()..sort();
  // Local package versions alone do not identify the code built into Admin.
  // Include the reachable vendored libraries and their runtime assets.
  final external = <String>[
    for (final dep in deps)
      if (lock[dep]?['source'] == 'path' &&
          (lock[dep]['description']['path'] as String).startsWith(
            'external_packages/',
          ))
        lock[dep]['description']['path'] as String,
  ];
  final paths = (await run(
    [
      'git',
      'ls-files',
      '-z',
      '--cached',
      '--others',
      '--exclude-standard',
      '--',
      'apps/$app',
      'packages',
      'branding',
      for (final dir in external) ...[
        '$dir/pubspec.yaml',
        '$dir/lib',
        '$dir/assets',
      ],
      if (app != 'admin') 'tooling/apple',
    ],
    quiet: true,
  )).split('\x00').where((path) => path.isNotEmpty).toList()..sort();
  final client = checkClient();
  final selected = paths
      .where(
        (path) =>
            path.startsWith('$dir/') ||
            (path.startsWith('packages/') &&
                deps.contains(path.split('/')[1])) ||
            path.startsWith('branding/') ||
            path.startsWith('external_packages/'),
      )
      .toList();
  final base = {
    'target': target,
    'app': app,
    'defines': releaseDartDefines(target),
    'dependencies': {for (final dep in deps) dep: lock[dep]},
    'override': loadYaml(
      File(p.join(root, 'pubspec.yaml')).readAsStringSync(),
    )['dependency_overrides'],
    'client': client['artifacts'],
    'sdk': hash('.github/actions/flutter/action.yml'),
  };
  return {
    app: {
      'source': fingerprint([
        base,
        {for (final path in selected) path: hash(path)},
      ]),
      for (final platform in platforms)
        platform: fingerprint([
          base,
          platform,
          hash('.github/workflows/_build_$platform.yml'),
          if (platform == 'web') webInputs,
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
    },
  };
}

Json planFor(Json context, Json hashes, Json receipts) {
  final mode = context['mode'];
  final app = context['app'] as String;
  final tasks = context['tasks'] as Json;
  final selected = (context['selected'] as List).cast<String>();
  if (!['release', 'pr', 'branch'].contains(mode)) {
    throw ArgumentError('Invalid mode');
  }
  if (app == 'common') {
    if (mode == 'release' ||
        tasks.isNotEmpty ||
        selected.isNotEmpty ||
        receipts.isNotEmpty ||
        hashes.isNotEmpty) {
      throw StateError('Shared checks cannot contain application tasks');
    }
    final api = mode != 'branch' && context['api'] == true;
    return {
      'context': context,
      'apps': <String, dynamic>{},
      'common': true,
      'api': api,
      'rust': api,
      'reserve': false,
      'previous': receipts,
    };
  }
  final platforms = destinations[app];
  if (platforms == null ||
      selected.length != 1 ||
      selected.single != app ||
      tasks.length != 1 ||
      !tasks.containsKey(app) ||
      hashes.length != 1 ||
      !hashes.containsKey(app) ||
      receipts.keys.any(
        (key) => !platforms.any((platform) => key == '${platform}_$app'),
      )) {
    throw StateError('Inconsistent workflow scope for $app');
  }
  final requested = (tasks[app] as List).cast<String>();
  if (requested.isEmpty ||
      requested.any(
        (task) => !['verify', 'integration', ...platforms].contains(task),
      )) {
    throw StateError('Invalid tasks for $app');
  }
  final entry = app == 'entry';
  final integrated = app != 'staff' && !entry;
  if ((!integrated && requested.contains('integration')) ||
      (entry && (requested.length != 1 || requested.single != 'web'))) {
    throw StateError('Unsupported checks for $app');
  }
  final nativeRequested =
      requested.contains('ios') || requested.contains('android');
  final build = <String, bool>{};
  for (final platform in platforms) {
    final previous = receipts['${platform}_$app'];
    final candidate = hashes[app][platform];
    if (candidate is! String || candidate.isEmpty) {
      throw StateError('Missing $app $platform fingerprint');
    }
    // Reconcile only this app's deliveries. An affected Worker must also
    // be compared with the live deployment after a possible rollback.
    build[platform] = switch (mode) {
      'pr' => requested.contains(platform),
      'release' =>
        platform == 'web'
            ? requested.contains('web')
            : nativeRequested && previous?['input'] != candidate,
      'branch' => entry,
      _ => false,
    };
  }
  final publishing = mode == 'release' && build.containsValue(true);
  final shared = publishing && !entry;
  final integration =
      integrated &&
      (publishing || (mode != 'branch' && requested.contains('integration')));
  final verify =
      !entry &&
      (publishing || requested.contains('verify') || mode == 'branch');
  final check = verify || integration || build.containsValue(true);
  return {
    'context': context,
    'apps': {
      app: {
        'check': check,
        'verify': verify,
        'integration': integration,
        'build': build,
        'hashes': hashes[app],
      },
    },
    'common': shared,
    'api': shared,
    'rust': integration || shared,
    'reserve': publishing && (build['android'] == true || build['ios'] == true),
    'previous': receipts,
  };
}

void validatePlan(Json plan) {
  final hashes = {
    for (final row in (plan['apps'] as Json).entries)
      row.key: row.value['hashes'],
  };
  final expected = planFor(plan['context'], hashes, plan['previous']);
  if (fingerprint(expected) != fingerprint(plan)) {
    throw StateError('Inconsistent application or platform selection');
  }
}

List<String> requiredStages(Json plan, String scope) {
  validatePlan(plan);
  final app = plan['context']['app'] as String;
  if (scope != app) throw StateError('Cannot qualify $scope from $app');
  final required = [
    if (plan['common'] == true) ...['quality_common', 'unit_common'],
    if (plan['api'] == true) 'integration_api',
  ];
  if (app == 'common') return required;
  final row = plan['apps'][app];
  if (row['check'] != true) throw StateError('No tasks to qualify for $app');
  if (row['verify'] == true) required.addAll(['quality_$app', 'unit_$app']);
  if (row['integration'] == true) {
    required.add(
      app == 'admin' ? 'integration_admin' : 'integration_${app}_v2',
    );
  }
  for (final platform in destinations[app]!) {
    if (row['build'][platform] == true) {
      required.add('${platform}_$app');
      if (platform == 'web') required.add('test_web');
    }
  }
  return required;
}

import 'dart:convert';
import 'dart:io';
import 'package:edaya_repo/src/execution.dart';
import 'package:edaya_repo/src/integration.dart';
import 'package:edaya_repo/src/pipeline.dart';
import 'package:edaya_repo/src/runtime.dart';
import 'package:edaya_repo/src/smoke.dart';
import 'package:edaya_repo/src/tools.dart';

Future<void> main(List<String> args) async {
  final env = Platform.environment;
  final target = environment(env['TARGET'] ?? 'staging');
  final scope = args.length == 2 ? args.last : 'common';
  if (scope != 'common' && !destinations.containsKey(scope)) {
    throw ArgumentError('Unknown application $scope');
  }
  switch (args.first) {
    case 'plan':
      final ctx = jsonDecode(env['CI_CONTEXT']!) as Json;
      final history = ctx['mode'] == 'release'
          ? jsonFile('.ci-evidence/history.json')
          : <String, dynamic>{};
      final plan = planFor(ctx, await inputHashes(target), history);
      final encoded = jsonEncode(plan);
      writeJson('.ci-evidence/execution-plan.json', plan);
      if (env['GITHUB_OUTPUT'] != null) {
        File(
          env['GITHUB_OUTPUT']!,
        ).writeAsStringSync('plan=$encoded\n', mode: FileMode.append);
      }
      stdout.writeln(encoded);
    case 'quality':
      if (scope == 'common') {
        await run(['dart', 'run', 'edaya_repo:repo', 'check']);
        await lintWorkflows();
        await run([
          'dart',
          'analyze',
          'bin',
          'lib',
          'test',
          'tool',
        ], cwd: '$root/tooling/repo');
        await run(['dart', 'analyze', 'packages/edaya_api_client/tool']);
        await run([
          'dart',
          'run',
          'melos',
          'exec',
          '--ignore=edaya_admin',
          '--ignore=edaya_teacher_v2',
          '--ignore=edaya_guardian_v2',
          '--',
          'dart',
          'analyze',
          'lib',
          'test',
        ]);
        await run([
          'dart',
          'run',
          'edaya_repo:levit_check',
          'packages/edaya_shared',
        ]);
        await stagingSmoke(validateRunner: true);
      } else {
        await run(['dart', 'analyze', 'lib', 'test'], cwd: '$root/apps/$scope');
        await run(['dart', 'run', 'edaya_repo:levit_check', 'apps/$scope']);
      }
    case 'unit':
      if (scope == 'common') {
        await run(['dart', 'run', 'edaya_repo:repo', 'test', 'tooling']);
        await run([
          'dart',
          'run',
          'melos',
          'exec',
          '--ignore=edaya_admin',
          '--ignore=edaya_teacher_v2',
          '--ignore=edaya_guardian_v2',
          '--ignore=edaya_repo',
          '--',
          'flutter',
          'test',
          '--no-pub',
          '--exclude-tags',
          // Melos joins the arguments into a shell command.
          "'integration || staging || design-review'",
        ]);
      } else {
        await runUnitTests(app: scope);
        if (scope != 'admin') {
          await run([
            'flutter',
            'test',
            '--no-pub',
            ...releaseDartDefines('production'),
            'test/login_api_switcher_test.dart',
          ], cwd: '$root/apps/$scope');
        }
      }
    case 'build-web':
      final dir = '$root/apps/admin';
      await run([
        'flutter',
        'build',
        'web',
        '--no-pub',
        '--release',
        '--no-web-resources-cdn',
        '--no-wasm-dry-run',
        '--pwa-strategy=none',
        '--dart-define=API_URL=${adminUrl(target)}',
        '--dart-define=PRODUCTION=${target == "production"}',
      ], cwd: dir);
      final output = Directory(webDirectory);
      if (output.existsSync()) {
        throw StateError('Web destination already exists');
      }
      final source = Directory('$dir/build/web');
      for (final file in files(source.path)) {
        final relative = file.path.substring(source.path.length + 1);
        if (relative == '.last_build_id') continue;
        final staged = File('$webDirectory/$relative');
        staged.parent.createSync(recursive: true);
        file.copySync(staged.path);
      }
    default:
      throw ArgumentError('Unknown workflow task');
  }
}

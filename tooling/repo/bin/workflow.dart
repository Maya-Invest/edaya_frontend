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
      final plan = planFor(
        ctx,
        await inputHashes(target, ctx['app'] as String),
        history,
      );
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
          '--ignore=edaya_staff',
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
          '--ignore=edaya_staff',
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
        if (applicationPaths.containsKey(scope)) {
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
      final app = env['MOBILE_APP']!;
      final output = Directory(webDirectory(app));
      if (output.existsSync()) {
        throw StateError('Web destination already exists');
      }
      final dir = '$root/apps/$app';
      final entry = app == 'entry';
      if (!entry) {
        await run([
          if (app == 'admin') ...[
            'dart',
            'tool/build_web.dart',
          ] else ...[
            'flutter',
            'build',
            'web',
            '--release',
            '--no-pub',
            '--no-web-resources-cdn',
            '--no-wasm-dry-run',
            '--pwa-strategy=none',
            if (applicationPaths.containsKey(app))
              '--target=tool/main_web.dart',
          ],
          ...releaseDartDefines(target),
          if (target == 'production') '--dart-define=PIN_WEB_API=true',
          '--output=build/ci-web',
        ], cwd: dir);
      }
      final source = Directory(entry ? '$dir/web' : '$dir/build/ci-web');
      for (final file in files(source.path)) {
        final relative = file.path.substring(source.path.length + 1);
        if (relative == '.last_build_id') continue;
        final staged = File('${output.path}/$relative');
        staged.parent.createSync(recursive: true);
        if (entry && relative == 'index.html') {
          staged.writeAsStringSync(
            file.readAsStringSync().replaceAll(
              '__PREFIX__',
              target == 'staging' ? 'staging.' : '',
            ),
          );
        } else {
          file.copySync(staged.path);
        }
      }
      if (entry) {
        for (final asset in entryAssets.entries) {
          File('$root/${asset.key}').copySync('${output.path}/${asset.value}');
        }
      }
      webFiles(app);
    default:
      throw ArgumentError('Unknown workflow task');
  }
}

import 'dart:io';

import 'package:yaml/yaml.dart';

/// Native plugin discovery can silently skip a directory-only analysis.
/// Include a known violation and require its diagnostic in the same run.
Future<void> main(List<String> paths) async {
  final config = loadYaml(File('analysis_options.yaml').readAsStringSync());
  final diagnostics =
      config['plugins']['levit_lints']['diagnostics'] as YamlMap;
  final rules = diagnostics.keys.map((k) => k.toString().toUpperCase()).toSet();
  if (rules.length != 12 || diagnostics.values.any((value) => value != true)) {
    throw StateError('Enable all twelve Levit 0.5 rules.');
  }
  for (final path
      in paths.isNotEmpty
          ? paths
          : [
              'apps/admin',
              'apps/admin_next',
              'apps/staff',
              'apps/staff_next',
              'apps/guardian',
              'apps/guardian_next',
              'apps/teacher_next',
              'apps/teacher',
              'packages/edaya_shared',
              'packages/edaya_workbench',
            ]) {
    await _prepare(path, diagnostics);
    final temp = Directory(path).createTempSync('levit_check_');
    try {
      final probe = File('${temp.path}/probe.dart')
        ..writeAsStringSync("""
import 'package:levit_flutter/levit_flutter.dart';
class Probe extends LevitController {
  @override
  void onInit() {}
}
""");
      final result = await Process.run('dart', [
        'analyze',
        '--format=machine',
        '$path/lib',
        if (Directory('$path/test').existsSync()) '$path/test',
        if (Directory('$path/integration_test').existsSync())
          '$path/integration_test',
        probe.path,
      ]);
      var loaded = false;
      final errors = <String>{};
      for (final line in result.stdout.toString().split('\n')) {
        final fields = line.split('|');
        if (fields.length < 8) continue;
        if (fields[3].endsWith(probe.path)) {
          loaded |= fields[2] == 'MUST_CALL_SUPER_LEVIT_LIFECYCLE';
        } else if (fields[0] != 'INFO' || rules.contains(fields[2])) {
          errors.add(line);
        }
      }
      if (!loaded || result.exitCode != 2 || errors.isNotEmpty) {
        stderr.writeln(errors.join('\n'));
        stderr.write(result.stderr);
        throw StateError(
          'Levit analysis failed for $path (plugin loaded: $loaded).',
        );
      }
      stdout.writeln('Levit diagnostics passed for $path.');
    } finally {
      temp.deleteSync(recursive: true);
    }
  }
}

/// An app outside the workspace resolves its own packages and repeats the
/// rules, which must stay the same.
Future<void> _prepare(String path, YamlMap diagnostics) async {
  final pubspec = loadYaml(File('$path/pubspec.yaml').readAsStringSync());
  if (pubspec['resolution'] == 'workspace') return;
  final own = loadYaml(File('$path/analysis_options.yaml').readAsStringSync());
  final repeated = own['plugins']?['levit_lints']?['diagnostics'];
  if (repeated is! YamlMap ||
      repeated.length != diagnostics.length ||
      diagnostics.keys.any((rule) => repeated[rule] != true)) {
    throw StateError('Repeat the workspace Levit rules in $path.');
  }
  if (File('$path/.dart_tool/package_config.json').existsSync()) return;
  final result = await Process.run('flutter', [
    'pub',
    'get',
  ], workingDirectory: path);
  if (result.exitCode != 0) {
    stderr.write(result.stderr);
    throw StateError('Could not resolve packages for $path.');
  }
}

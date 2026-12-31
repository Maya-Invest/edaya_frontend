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
              'apps/staff',
              'apps/guardian',
              'apps/teacher',
              'packages/edaya_shared',
              'packages/edaya_workbench',
            ]) {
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

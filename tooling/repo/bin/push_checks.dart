// Push and PR scheduling. Deploy checks still use workflow.dart.
import 'dart:io';
import 'package:edaya_repo/src/runtime.dart';
import 'package:path/path.dart' as p;
import 'workflow.dart' as workflow;

const _excluded = 'integration || staging || design-review';

// Stripe the sorted list so suites from the same feature land on different
// runners. A new test is included automatically, once, without a manifest.
const staffGroups = ['first', 'second', 'third'];

List<String> staffFiles(String group, String directory) {
  final offset = staffGroups.indexOf(group);
  if (offset < 0) throw ArgumentError('Unknown Staff group $group');
  final tests = [
    for (final file in files(p.join(directory, 'test')))
      if (file.path.endsWith('_test.dart'))
        p.relative(file.path, from: directory),
  ];
  if (tests.length < staffGroups.length) {
    throw StateError('Staff needs ${staffGroups.length} nonempty groups');
  }
  return [
    for (var i = offset; i < tests.length; i += staffGroups.length) tests[i],
  ];
}

Future<void> _quality(String app) async {
  await run(['dart', 'run', 'edaya_repo:levit_check', 'apps/$app']);
  await run(['dart', 'analyze', 'lib', 'test'], cwd: '$root/apps/$app');
}

Future<void> _flutter(String directory, [List<String> tests = const []]) async {
  await run([
    'flutter',
    'test',
    '--no-pub',
    '--concurrency=1',
    '--exclude-tags',
    _excluded,
    ...tests,
  ], cwd: directory);
}

Future<void> _otherPackages() async {
  await run(['dart', 'run', 'edaya_repo:repo', 'test', 'tooling']);
  // Keep workspace discovery for new packages. Melos joins shell arguments.
  await run([
    'dart',
    'run',
    'melos',
    'exec',
    '--concurrency=1',
    '--ignore=edaya_admin',
    '--ignore=edaya_staff',
    '--ignore=edaya_teacher_v2',
    '--ignore=edaya_guardian_v2',
    '--ignore=edaya_repo',
    '--ignore=edaya_shared',
    '--',
    'flutter',
    'test',
    '--no-pub',
    '--concurrency=1',
    '--exclude-tags',
    "'$_excluded'",
  ]);
}

Future<void> main(List<String> args) async {
  switch (args) {
    case ['staff', 'quality']:
      await _quality('staff');
    case ['staff', final group]:
      final directory = '$root/apps/staff';
      final tests = staffFiles(group, directory);
      stdout.writeln('Staff $group group: ${tests.length} test files');
      await _flutter(directory, tests);
    case ['quality', final app]
        when const ['guardian', 'teacher', 'admin'].contains(app):
      await _quality(app);
    case ['unit', 'common']:
      // Join both processes and propagate either failure before staging evidence.
      await Future.wait([
        _flutter('$root/packages/edaya_shared'),
        _otherPackages(),
      ]);
    default:
      await workflow.main(args);
  }
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'integration.dart';
import 'client.dart';
import 'runtime.dart';

/// Run the normal client suites against independent loopback Rust Workers.
Future<void> rustWorker({String? suite, bool benchmark = false}) async {
  if (suite != null && !integrationSuites.contains(suite)) {
    throw ArgumentError('Expected one of $integrationSuites');
  }
  final backend = p.absolute(
    Platform.environment['EDAYA_RUST_ROOT'] ??
        p.join(root, '../edaya_backend_rust'),
  );
  await verifyBackend(
    backend,
    allowModified: Platform.environment['CI'] != 'true',
  );
  final expected = checkClient()['schemaFingerprint'];
  if (digest(
        File(p.join(backend, 'contracts/openapi.json')).readAsBytesSync(),
      ) !=
      expected) {
    throw StateError('Prepared client contract differs from Rust Worker');
  }
  if (Platform.environment['EDAYA_RUST_REUSE_BUILD'] != '1') {
    await run(
      ['cargo', 'xtask', 'build', 'fixtures'],
      cwd: backend,
      timeout: const Duration(hours: 1),
    );
  }
  final failed = <String>[];
  for (final name
      in benchmark
          ? ['benchmark']
          : suite == null
          ? integrationSuites
          : [suite]) {
    final admin = name == 'admin';
    final port = admin
        ? 14987
        : benchmark
        ? 14991
        : 14988 + integrationSuites.indexOf(name);
    final fixtureTool = Platform.environment['EDAYA_FIXTURE_TOOL'];
    final server = await Process.start(fixtureTool ?? 'cargo', [
      if (fixtureTool == null) 'xtask',
      'serve',
      '--reuse-build',
      if (!admin) '--demo',
      '--label',
      admin ? 'admin' : 'mobile-$name',
      '--port',
      '$port',
    ], workingDirectory: backend);
    final errorLog = server.stderr.transform(utf8.decoder).listen(stderr.write);
    final signals = [ProcessSignal.sigint, ProcessSignal.sigterm]
        .map(
          (s) => s.watch().listen((_) {
            server.kill();
          }),
        )
        .toList();
    try {
      final line = await server.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .firstWhere((s) => s.startsWith('{'))
          .timeout(const Duration(minutes: 2));
      final ready = jsonDecode(line) as Map<String, dynamic>;
      if (ready['ready'] != true ||
          ready['url'] != 'http://127.0.0.1:$port' ||
          ready['schemaFingerprint'] != expected) {
        throw StateError('Invalid Worker readiness');
      }
      final env = {
        ...Platform.environment,
        'EDAYA_API_URL': ready['url'] as String,
        'EDAYA_TEST_OTP_FILE': ready['otp'] as String,
        'EDAYA_TEST_CLOCK_FILE': ready['clock'] as String,
        'EDAYA_TEST_POLICY_FILE': ready['policy'] as String,
        'EDAYA_CALENDAR_REFERENCE_DATE': '2026-09-17',
      };
      for (final key in [
        'SEED_AUTH_SESSIONS_FILE',
        'EDAYA_SCHOOL_ID',
        'EDAYA_TEACHER_EMAIL',
        'EDAYA_ACADEMIC_YEAR_ID',
        'EDAYA_CLASS_GROUP_ID',
      ]) {
        env.remove(key);
      }
      final client = await Process.start(
        Platform.resolvedExecutable,
        benchmark
            ? ['run', 'tooling/integration_tests/bin/rust_benchmark.dart']
            : ['run', 'edaya_repo:repo', 'test', 'integration', name],
        workingDirectory: root,
        environment: env,
        includeParentEnvironment: false,
        mode: ProcessStartMode.inheritStdio,
      );
      if (await client.exitCode != 0) failed.add(name);
    } finally {
      for (final sub in signals) {
        await sub.cancel();
      }
      server.kill();
      await server.exitCode;
      await errorLog.cancel();
    }
  }
  if (suite == null && !benchmark) await integration(validateOnly: true);
  if (failed.isNotEmpty) {
    throw StateError('Failed Rust integration suites: $failed');
  }
}

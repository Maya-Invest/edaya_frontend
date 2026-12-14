import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'runtime.dart';

String get generated =>
    p.join(root, 'packages/edaya_api_client/lib/src/generated');

String get _generator =>
    p.join(root, 'packages/edaya_api_client/tool/generate_api_bindings.dart');

String _runtimeFingerprint() => digest(
  utf8.encode(
    jsonEncode({
      for (final file in files(
        p.join(root, 'packages/edaya_api_client/lib'),
      ).where((file) => !file.path.contains('/src/generated/')))
        p.relative(file.path, from: root): digest(file.readAsBytesSync()),
    }),
  ),
);

typedef ClientInputs = ({
  String spec,
  String specDigest,
  String generatorHash,
  String runtimeHash,
  String key,
});

ClientInputs clientInputs(String backend, String sha) {
  final spec = p.join(backend, 'contracts/openapi.json');
  final specDigest = digest(File(spec).readAsBytesSync());
  final generatorHash = digest(File(_generator).readAsBytesSync());
  final runtimeHash = _runtimeFingerprint();
  final key = digest(
    utf8.encode(
      jsonEncode([
        commit(sha),
        specDigest,
        generatorHash,
        runtimeHash,
        Platform.version,
        digest(File(p.join(backend, 'Cargo.lock')).readAsBytesSync()),
        digest(File(p.join(root, 'pubspec.lock')).readAsBytesSync()),
        digest(
          File(
            p.join(root, 'tooling/repo/lib/src/client.dart'),
          ).readAsBytesSync(),
        ),
      ]),
    ),
  );
  return (
    spec: spec,
    specDigest: specDigest,
    generatorHash: generatorHash,
    runtimeHash: runtimeHash,
    key: key,
  );
}

Future<Map<String, dynamic>> acquireClient(
  String target, {
  String? backendRoot,
  String? override,
}) async {
  environment(target);
  final backend = p.absolute(backendRoot ?? p.join(root, '.ci/rust'));
  if (backendRoot == null) {
    final ref = override ?? backendBranch(target);
    if (!Directory(p.join(backend, '.git')).existsSync()) {
      await run([
        'git',
        'clone',
        '--no-checkout',
        'https://github.com/Maya-Invest/edaya_backend_rust.git',
        backend,
      ], quiet: true);
    }
    await run(['git', 'fetch', 'origin', ref], cwd: backend, quiet: true);
    final sha = commit(
      await run(['git', 'rev-parse', 'FETCH_HEAD'], cwd: backend, quiet: true),
    );
    await run(['git', 'checkout', '--detach', sha], cwd: backend, quiet: true);
  }
  final sha = commit(
    await run(['git', 'rev-parse', 'HEAD'], cwd: backend, quiet: true),
  );
  final expected = Platform.environment['CI_BACKEND_SHA'];
  if (expected != null && sha != commit(expected)) {
    throw StateError('Backend differs from resolved candidate');
  }
  final allowModified =
      backendRoot != null && Platform.environment['CI'] != 'true';
  if (!allowModified &&
      (await run(
        ['git', 'status', '--porcelain', '--untracked-files=no'],
        cwd: backend,
        quiet: true,
      )).isNotEmpty) {
    throw StateError('Client acquisition requires a clean backend checkout');
  }
  final (:spec, :specDigest, :generatorHash, :runtimeHash, :key) = clientInputs(
    backend,
    sha,
  );
  final cache = p.join(root, '.cache/clients', key);
  void restore(Map<String, dynamic> record) {
    if (Directory(generated).existsSync()) {
      Directory(generated).deleteSync(recursive: true);
    }
    for (final file in files(p.join(cache, 'client'))) {
      final destination = File(
        p.join(generated, p.relative(file.path, from: p.join(cache, 'client'))),
      );
      destination.parent.createSync(recursive: true);
      file.copySync(destination.path);
    }
    Directory(p.join(root, '.generated')).createSync(recursive: true);
    File(
      p.join(cache, 'bindings.json'),
    ).copySync(p.join(root, '.generated/client-bindings.json'));
    writeJson(p.join(root, '.generated/client.json'), record);
  }

  if (File(p.join(cache, 'record.json')).existsSync()) {
    final record = jsonFile(p.join(cache, 'record.json'));
    if (record['formatVersion'] == 1 &&
        record['schemaFingerprint'] == specDigest &&
        record['runtimeFingerprint'] == runtimeHash &&
        record['generator'] == generatorHash &&
        record['cacheKey'] == key &&
        record['backendCommit'] == sha &&
        jsonEncode(record['artifacts']) ==
            jsonEncode(hashes(p.join(cache, 'client'))) &&
        record['bindingsChecksum'] ==
            digest(File(p.join(cache, 'bindings.json')).readAsBytesSync())) {
      restore(record);
      return record;
    }
  }
  if (Directory(cache).existsSync()) {
    Directory(cache).deleteSync(recursive: true);
  }
  if (Directory(generated).existsSync()) {
    Directory(generated).deleteSync(recursive: true);
  }
  Directory(p.join(root, '.generated')).createSync(recursive: true);
  await run([
    'dart',
    'run',
    _generator,
    '--openapi',
    spec,
    '--bindings',
    p.join(root, '.generated/client-bindings.json'),
    '--output-dir',
    generated,
  ]);
  if (digest(File(spec).readAsBytesSync()) != specDigest) {
    throw StateError('Rust contract changed during generation');
  }
  final record = <String, dynamic>{
    'formatVersion': 1,
    'backendCommit': sha,
    'schemaFingerprint': specDigest,
    'artifacts': hashes(generated),
    'generator': generatorHash,
    'runtimeFingerprint': runtimeHash,
    'cacheKey': key,
    'bindingsChecksum': digest(
      File(p.join(root, '.generated/client-bindings.json')).readAsBytesSync(),
    ),
  };
  for (final file in files(generated)) {
    final destination = File(
      p.join(cache, 'client', p.relative(file.path, from: generated)),
    );
    destination.parent.createSync(recursive: true);
    file.copySync(destination.path);
  }
  File(
    p.join(root, '.generated/client-bindings.json'),
  ).copySync(p.join(cache, 'bindings.json'));
  writeJson(p.join(cache, 'record.json'), record);
  writeJson(p.join(root, '.generated/client.json'), record);
  return record;
}

Map<String, dynamic> checkClient() {
  final record = jsonFile(p.join(root, '.generated/client.json'));
  commit(record['backendCommit'] as String);
  if (record['formatVersion'] != 1 ||
      jsonEncode(hashes(generated)) != jsonEncode(record['artifacts'])) {
    throw StateError(
      'Prepared client missing or modified; run generate client',
    );
  }
  if (record['generator'] != digest(File(_generator).readAsBytesSync()) ||
      record['runtimeFingerprint'] != _runtimeFingerprint()) {
    throw StateError('Client generator or runtime changed; regenerate client');
  }
  if (record['bindingsChecksum'] !=
      digest(
        File(p.join(root, '.generated/client-bindings.json')).readAsBytesSync(),
      )) {
    throw StateError('Prepared bindings changed');
  }
  final expected = Platform.environment['CI_BACKEND_SHA'];
  if (expected != null && record['backendCommit'] != expected) {
    throw StateError('Prepared client and integration backend differ');
  }
  return record;
}

Future<void> verifyBackend(String backend, {bool allowModified = false}) async {
  final record = checkClient();
  if (await run(['git', 'rev-parse', 'HEAD'], cwd: backend, quiet: true) !=
          record['backendCommit'] ||
      (!allowModified &&
          (await run(
            ['git', 'status', '--porcelain', '--untracked-files=no'],
            cwd: backend,
            quiet: true,
          )).isNotEmpty)) {
    throw StateError('Integration backend differs from prepared client');
  }
}

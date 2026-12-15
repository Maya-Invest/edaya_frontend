import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:standard_message_codec/standard_message_codec.dart';

Future<void> main(List<String> args) async {
  var output = 'build/web';
  for (final arg in args) {
    if (arg.startsWith('--dart-define=')) continue;
    if (!RegExp(r'^--output=build/[a-zA-Z0-9_-]+$').hasMatch(arg)) {
      throw ArgumentError(
        'Expected --dart-define=KEY=VALUE or --output=build/NAME',
      );
    }
    output = arg.substring('--output='.length);
  }
  final build = await Process.start('flutter', [
    'build',
    'web',
    '--release',
    '--wasm',
    '--no-pub',
    '--no-web-resources-cdn',
    '--pwa-strategy=none',
    ...args,
  ], mode: ProcessStartMode.inheritStdio);
  exitCode = await build.exitCode;
  if (exitCode == 0) packageFonts(Directory('$output/assets'));
}

// Flutter publishes the shared package's native fonts on every platform.
// Replace only the Admin output, keeping both asset manifests in sync.
void packageFonts(Directory assets) {
  const prefix = 'packages/edaya_shared/assets/fonts/';
  const codec = StandardMessageCodec();
  final checksums =
      jsonDecode(File('assets/fonts/checksums.json').readAsStringSync()) as Map;
  final manifest = File('${assets.path}/FontManifest.json');
  final families = jsonDecode(manifest.readAsStringSync()) as List;
  final binary = File('${assets.path}/AssetManifest.bin');
  final entries =
      codec.decodeMessage(ByteData.sublistView(binary.readAsBytesSync()))
          as Map;
  final replacements = <String, String>{};
  for (final family in families) {
    for (final face in family['fonts']) {
      final asset = face['asset'] as String;
      if (!asset.startsWith(prefix) || !asset.endsWith('.ttf')) continue;
      final name = asset.substring(prefix.length);
      final web = name.replaceFirst(RegExp(r'\.ttf$'), '.woff2');
      final native = File('${assets.path}/$asset');
      final compressed = File('assets/fonts/$web');
      if (sha256.convert(native.readAsBytesSync()).toString() !=
              checksums[name] ||
          sha256.convert(compressed.readAsBytesSync()).toString() !=
              checksums[web]) {
        throw StateError('Stale $name. Run tool/encode_fonts.py.');
      }
      final variants = entries.remove(asset);
      if (variants is! List ||
          variants.length != 1 ||
          variants.single['asset'] != asset) {
        throw StateError('Unexpected Flutter asset entry for $asset');
      }
      variants.single['asset'] = face['asset'] = '$prefix$web';
      entries['$prefix$web'] = variants;
      replacements[asset] = web;
    }
  }
  if (replacements.length * 2 != checksums.length ||
      !replacements.containsKey('${prefix}Inter-Regular.ttf')) {
    throw StateError('Shared fonts changed. Refresh Admin web fonts.');
  }
  // Both engines fetch Roboto from Google when no default family is registered.
  families.add({
    'family': 'Roboto',
    'fonts': [
      {'asset': '${prefix}Inter-Regular.woff2', 'weight': 400},
    ],
  });
  for (final entry in replacements.entries) {
    File(
      'assets/fonts/${entry.value}',
    ).copySync('${assets.path}/$prefix${entry.value}');
    File('${assets.path}/${entry.key}').deleteSync();
  }
  final data = codec.encodeMessage(entries)!;
  final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  binary.writeAsBytesSync(bytes);
  File(
    '${binary.path}.json',
  ).writeAsStringSync(jsonEncode(base64Encode(bytes)));
  manifest.writeAsStringSync(jsonEncode(families));
}

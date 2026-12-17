import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tool/build_web.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Admin packages the shared fonts without changing their weights',
    () async {
      const prefix = 'packages/edaya_shared/assets/fonts/';
      final assets = Directory.systemTemp.createTempSync('admin-web-fonts-');
      addTearDown(() => assets.deleteSync(recursive: true));
      Future<void> copyAsset(String path) async {
        final data = await rootBundle.load(path);
        File('${assets.path}/$path')
          ..createSync(recursive: true)
          ..writeAsBytesSync(Uint8List.sublistView(data));
      }

      await copyAsset('AssetManifest.bin');
      await copyAsset('FontManifest.json');
      final manifest = File('${assets.path}/FontManifest.json');
      final original = manifest.readAsStringSync();
      final expected = jsonDecode(original) as List;
      for (final family in expected) {
        for (final face in family['fonts']) {
          final path = face['asset'] as String;
          if (path.startsWith(prefix)) {
            await copyAsset(path);
            face['asset'] = path.replaceFirst(RegExp(r'\.ttf$'), '.woff2');
          }
        }
      }
      packageFonts(assets);

      final families = jsonDecode(manifest.readAsStringSync()) as List;
      final fallback = families.singleWhere(
        (item) => item['family'] == 'Roboto',
      );
      expect(fallback['fonts'].single['asset'], '${prefix}Inter-Regular.woff2');
      families.remove(fallback);
      expect(families, expected);
      final binary = File('${assets.path}/AssetManifest.bin');
      final encoded = jsonDecode(
        File('${binary.path}.json').readAsStringSync(),
      );
      expect(base64Decode(encoded), binary.readAsBytesSync());
      final entries =
          const StandardMessageCodec().decodeMessage(
                ByteData.sublistView(binary.readAsBytesSync()),
              )
              as Map;
      final paths = entries.keys.cast<String>().where(
        (key) => key.startsWith(prefix),
      );
      expect(paths.where((key) => key.endsWith('.woff2')), hasLength(5));
      expect(paths.where((key) => key.endsWith('.ttf')), isEmpty);
      for (final path in paths.where((key) => key.endsWith('.woff2'))) {
        expect(entries[path].single['asset'], path);
        expect(
          File('${assets.path}/$path').readAsBytesSync().take(4),
          ascii.encode('wOF2'),
        );
        expect(
          File(
            '${assets.path}/${path.replaceAll('.woff2', '.ttf')}',
          ).existsSync(),
          isFalse,
        );
      }
    },
  );
}

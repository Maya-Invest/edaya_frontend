import 'package:flutter/services.dart';

/// Measures pages with the fonts people see. The default test font is far
/// wider and would report overflows that never happen.
Future<void> loadFonts() async {
  final manifest = await rootBundle.loadStructuredData<Map<String, List<String>>>(
    'FontManifest.json',
    (text) async => {
      for (final family
          in (const JSONMessageCodec().decodeMessage(const StringCodec().encodeMessage(text))
                  as List)
              .cast<Map<Object?, Object?>>())
        family['family']! as String: [
          for (final font in family['fonts']! as List) (font as Map)['asset'] as String,
        ],
    },
  );
  for (final MapEntry(key: family, value: files) in manifest.entries) {
    final loader = FontLoader(family);
    for (final file in files) {
      loader.addFont(rootBundle.load(file));
    }
    await loader.load();
  }
}

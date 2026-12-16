import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;
import 'import_file.dart';

Future<List<ImportFile>> pick(bool multiple) async {
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = '.csv,.xlsx'
    ..multiple = multiple;
  final done = Completer<web.FileList?>();
  input.onchange = ((web.Event _) {
    if (!done.isCompleted) done.complete(input.files);
  }).toJS;
  input.oncancel = ((web.Event _) {
    if (!done.isCompleted) done.complete(null);
  }).toJS;
  input.click();
  final files = await done.future;
  if (files == null) return [];
  final results = <ImportFile>[];
  for (var i = 0; i < files.length; i++) {
    final file = files.item(i)!;
    ImportFile.validate(file.name, file.size);
    results.add(
      ImportFile(
        file.name,
        (await file.arrayBuffer().toDart).toDart.asUint8List(),
      ),
    );
  }
  return results;
}

void save(String filename, String mime, Uint8List bytes) {
  final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: mime));
  final url = web.URL.createObjectURL(blob);
  try {
    web.HTMLAnchorElement()
      ..href = url
      ..download = filename
      ..click();
  } finally {
    web.URL.revokeObjectURL(url);
  }
}

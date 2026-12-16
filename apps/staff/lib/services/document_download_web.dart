import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

void savePdf(String filename, Uint8List bytes) {
  final blob = web.Blob(
    [bytes.toJS].toJS,
    web.BlobPropertyBag(type: 'application/pdf'),
  );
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

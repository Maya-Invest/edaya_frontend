import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

Future<Uint8List?> pickPhoto() async {
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = 'image/png,image/jpeg,image/webp';
  final result = Completer<web.File?>();
  input.onchange = ((web.Event _) {
    if (!result.isCompleted) result.complete(input.files?.item(0));
  }).toJS;
  input.oncancel = ((web.Event _) {
    if (!result.isCompleted) result.complete(null);
  }).toJS;
  input.click();
  final file = await result.future;
  if (file == null) return null;
  if (!const {'image/jpeg', 'image/png', 'image/webp'}.contains(file.type)) {
    throw const FormatException('Unsupported image');
  }
  return (await file.arrayBuffer().toDart).toDart.asUint8List();
}

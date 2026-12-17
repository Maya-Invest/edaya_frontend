import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;
import 'school_asset_service.dart';

Future<AssetFile?> pickSchoolImage() async {
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = AssetFile.allowed.join(',');
  final done = Completer<web.File?>();
  input.onchange = ((web.Event _) {
    if (!done.isCompleted) done.complete(input.files?.item(0));
  }).toJS;
  input.oncancel = ((web.Event _) {
    if (!done.isCompleted) done.complete(null);
  }).toJS;
  input.click();
  final file = await done.future;
  if (file == null) return null;
  AssetFile.validate(file.type, file.size);
  return AssetFile(
    file.name,
    file.type,
    (await file.arrayBuffer().toDart).toDart.asUint8List(),
  );
}

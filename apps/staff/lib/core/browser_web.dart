import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

String? read(String key) => web.window.localStorage.getItem(key);
void write(String key, String value) => web.window.localStorage.setItem(key, value);
void remove(String key) => web.window.localStorage.removeItem(key);
Iterable<String> sessionKeys() sync* {
  final session = web.window.sessionStorage;
  for (var i = 0; i < session.length; i++) {
    if (session.key(i) case final String key) yield key;
  }
}

String? readSession(String key) => web.window.sessionStorage.getItem(key);
void writeSession(String key, String? value) => value == null
    ? web.window.sessionStorage.removeItem(key)
    : web.window.sessionStorage.setItem(key, value);
void language(String code) => web.document.documentElement?.setAttribute('lang', code);
void setDocumentTitle(String title) => web.document.title = title;
void reload() => web.window.location.reload();
void leaveTo(String url) => web.window.location.assign(url);
void copyText(String value) => web.window.navigator.clipboard.writeText(value);

/// Lets the browser ask before a tab with unsaved work closes.
void guardUnload(bool Function() dirty) => web.window.addEventListener(
  'beforeunload',
  ((web.Event event) {
    if (dirty()) event.preventDefault();
  }).toJS,
);

typedef PickedFile = ({String name, String type, Uint8List bytes});

/// One file from the person's computer. Null when they change their mind.
Future<PickedFile?> pickFile(String accept) async => (await _pick(accept)).firstOrNull;

Future<List<PickedFile>> pickFiles(String accept) => _pick(accept, many: true);

Future<List<PickedFile>> _pick(String accept, {bool many = false}) async {
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..multiple = many
    ..accept = accept;
  final result = Completer<web.FileList?>();
  void settle(web.FileList? files) {
    if (!result.isCompleted) result.complete(files);
  }

  input
    ..onchange = ((web.Event _) => settle(input.files)).toJS
    ..oncancel = ((web.Event _) => settle(null)).toJS
    ..click();
  return _read(await result.future);
}

Future<List<PickedFile>> _read(web.FileList? files) async => [
  for (var i = 0; i < (files?.length ?? 0); i++)
    if (files!.item(i) case final file?)
      (
        name: file.name,
        type: file.type,
        bytes: (await file.arrayBuffer().toDart).toDart.asUint8List(),
      ),
];

/// Takes files dropped anywhere on the page until the returned call ends it.
/// [hover] tells whether files are being held over the page.
void Function() takeDrops(void Function(bool over) hover, void Function(List<PickedFile>) take) {
  final over = ((web.Event event) {
    event.preventDefault();
    hover(true);
  }).toJS;
  final leave = ((web.DragEvent event) {
    if (event.relatedTarget == null) hover(false);
  }).toJS;
  final drop = ((web.DragEvent event) {
    event.preventDefault();
    hover(false);
    _read(event.dataTransfer?.files).then((files) {
      if (files.isNotEmpty) take(files);
    });
  }).toJS;
  web.window
    ..addEventListener('dragover', over)
    ..addEventListener('dragleave', leave)
    ..addEventListener('drop', drop);
  return () => web.window
    ..removeEventListener('dragover', over)
    ..removeEventListener('dragleave', leave)
    ..removeEventListener('drop', drop);
}

void saveFile(String name, String type, Uint8List bytes) {
  final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: type));
  final url = web.URL.createObjectURL(blob);
  try {
    web.HTMLAnchorElement()
      ..download = name
      ..href = url
      ..click();
  } finally {
    web.URL.revokeObjectURL(url);
  }
}

void openTab(String url) => web.window.open(url, '_blank', 'noopener,noreferrer');

/// Changes only what the address bar shows, such as a link that carries a
/// secret and must not stay in the history.
void replaceAddress(String path) => web.window.history.replaceState(null, '', path);

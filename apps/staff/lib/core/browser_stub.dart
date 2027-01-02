import 'dart:typed_data';

final _local = <String, String>{}, _session = <String, String>{};

/// Outside a browser, storage lasts as long as the process. Tests clear it.
void clearStorage() {
  _local.clear();
  _session.clear();
}

String? read(String key) => _local[key];
void write(String key, String value) => _local[key] = value;
void remove(String key) => _local.remove(key);
Iterable<String> sessionKeys() => _session.keys;

String? readSession(String key) => _session[key];
void writeSession(String key, String? value) =>
    value == null ? _session.remove(key) : _session[key] = value;
void language(String code) {}
void setDocumentTitle(String title) {}
void reload() {}
void leaveTo(String url) {}
void guardUnload(bool Function() dirty) {}
void copyText(String value) {}

typedef PickedFile = ({String name, String type, Uint8List bytes});

/// What a test chooses when a page asks for files.
List<PickedFile> nextPick = const [];
Future<PickedFile?> pickFile(String accept) async => nextPick.firstOrNull;
Future<List<PickedFile>> pickFiles(String accept) async => nextPick;

void Function() takeDrops(void Function(bool over) hover, void Function(List<PickedFile>) take) =>
    () {};

/// The last file a page asked to save, for tests.
({String name, String type, Uint8List bytes})? lastSaved;
void saveFile(String name, String type, Uint8List bytes) =>
    lastSaved = (name: name, type: type, bytes: bytes);
void openTab(String url) {}
void replaceAddress(String path) {}

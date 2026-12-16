import 'dart:typed_data';
import 'import_file_stub.dart'
    if (dart.library.js_interop) 'import_file_web.dart'
    as platform;

class ImportFile {
  const ImportFile(this.name, this.bytes);
  final String name;
  final Uint8List bytes;
  static void validate(String name, int size) {
    if (name.length > 200 ||
        !RegExp(r'\.(xlsx|csv)$', caseSensitive: false).hasMatch(name) ||
        size <= 0 ||
        size > 5 * 1024 * 1024) {
      throw const FormatException('Invalid upload');
    }
  }
}

class FileTransfer {
  const FileTransfer();
  Future<List<ImportFile>> pick({required bool multiple}) =>
      platform.pick(multiple);
  void save(String filename, String mime, Uint8List bytes) =>
      platform.save(filename, mime, bytes);
}

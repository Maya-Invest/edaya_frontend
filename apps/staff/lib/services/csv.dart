import 'stub.dart' if (dart.library.js_interop) 'browser.dart' as browser;

String _cell(Object? value) {
  final text = value?.toString() ?? '';
  return text.contains(RegExp(r'[",\r\n]'))
      ? '"${text.replaceAll('"', '""')}"'
      : text;
}

String csvText(Iterable<Iterable<Object?>> rows) =>
    rows.map((row) => row.map(_cell).join(',')).join('\n');

void downloadCsv(String filename, Iterable<Iterable<Object?>> rows) =>
    browser.downloadCsv(filename, csvText(rows));

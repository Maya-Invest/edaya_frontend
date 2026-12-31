import 'dart:convert';

import 'browser.dart' as browser;

/// What a spreadsheet would run. A plain negative number is left alone.
final _formula = RegExp(r'[=+@\t\r]|-(?![\d., ]+$)');

String _cell(Object? value) {
  final text = value?.toString() ?? '';
  // A leading formula character would run when a spreadsheet opens the file.
  final safe = value is String && text.startsWith(_formula) ? "'$text" : text;
  return safe.contains(RegExp(r'[",\r\n;]')) ? '"${safe.replaceAll('"', '""')}"' : safe;
}

String csvText(Iterable<Iterable<Object?>> rows) =>
    rows.map((row) => row.map(_cell).join(',')).join('\n');

void downloadCsv(String filename, Iterable<Iterable<Object?>> rows) => browser.saveFile(
  filename,
  'text/csv;charset=utf-8',
  // Excel reads accents only when the file announces its encoding.
  utf8.encode('\uFEFF${csvText(rows)}'),
);

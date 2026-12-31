import 'package:edaya_shared/edaya_shared.dart';

class LogbookEntry {
  const LogbookEntry({
    required this.chapter,
    required this.content,

    this.chapters = const [],

    this.homework,
    this.objectives = const [],
  });

  factory LogbookEntry.fromJson(Map<String, dynamic> json) {
    final date = parseApiDateTime(json['date']);
    if (date == null) {
      throw FormatException('Logbook entry ${json['id']} has invalid date');
    }

    return LogbookEntry(
      chapter: json['chapter'] as String,
      content: json['content'] as String,

      homework: json['homework'] as String?,
      objectives: (json['objectives'] as List<dynamic>? ?? const [])
          .map((value) => value.toString())
          .toList(),
    );
  }

  final String chapter;
  final String content;

  final List<({String name, bool? completed, String? notes})> chapters;

  final String? homework;
  final List<String> objectives;
}

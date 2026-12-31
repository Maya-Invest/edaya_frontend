import 'dart:convert';

import '../../core/scope.dart';

/// The text of a lesson. Some lessons keep it inside a larger record written
/// by the teacher app, which must survive an edit made here.
class LessonNote {
  LessonNote(String? value) : raw = value ?? '' {
    try {
      final input = jsonDecode(raw);
      if (input is Json && input['edayaLogbook'] is Json) _envelope = input;
    } on FormatException {
      // Plain text.
    }
  }
  final String raw;
  Json? _envelope;
  Json? get _body => _envelope?['edayaLogbook'];

  String get content => _envelope == null ? raw : _body?['content'] as String? ?? '';
  List<String> get objectives => _body?.strings('objectives') ?? const [];
  String? get homework => _body?.opt('homework');

  String? update(String text) => _envelope == null
      ? (text.trim().isEmpty ? null : text.trim())
      : jsonEncode({
          ..._envelope!,
          'edayaLogbook': {..._body!, 'content': text},
        });
}

class LessonEntry {
  LessonEntry(this.lesson, this.progress) : note = LessonNote(lesson.opt('sessionNote'));
  final Json lesson;
  final LessonNote note;

  /// Chapters worked on: `{matterId, title, completed, notes}`.
  final List<Json> progress;
  String get id => lesson.id;
  bool get filled => note.raw.trim().isNotEmpty || progress.isNotEmpty;
}

class ClassLogbook {
  ClassLogbook(this.entries, this.chapters);
  final List<LessonEntry> entries;

  /// Chapters by their link to this class, which is what a logbook entry names.
  final Map<String, String> chapters;

  static Future<ClassLogbook> read(
    Workspace work,
    String classId,
    String offering,
    String? subject,
  ) async {
    final data = await work.client.getClassLogbook({
      'classGroupId': classId,
      'classSubjectId': offering,
    });
    final taught =
        subject ??
        data.list('classSubjectsRaw').where((r) => r.id == offering).firstOrNull?['subjectId'];
    final titles = {
      for (final row in data.list('subjectMattersRaw'))
        if (row['subjectId'] == taught) row.id: row.s('name'),
    };
    final chapters = {
      for (final row in data.list('classSubjectMattersRaw'))
        if (row['classSubjectId'] == offering && titles.containsKey(row['subjectMatterId']))
          row.id: titles[row['subjectMatterId']]!,
    };
    final done = <String, List<Json>>{};
    for (final row in data.list('classSubjectProgressRaw')) {
      final id = row.s('classSubjectMatterId');
      if (!chapters.containsKey(id)) continue;
      (done[row.s('lessonSessionId')] ??= []).add({
        'matterId': id,
        'title': chapters[id],
        'notes': row['notes'],
        'completed': row['completed'],
      });
    }
    return ClassLogbook(
      [
        for (final e in data.list('lessonSessionsRaw'))
          if (e['classGroupId'] == classId && e['classSubjectId'] == offering)
            LessonEntry(e, done[e.id] ?? const []),
      ]..sort((a, b) => b.lesson.s('startsAt').compareTo(a.lesson.s('startsAt'))),
      chapters,
    );
  }
}

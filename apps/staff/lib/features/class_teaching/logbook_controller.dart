import 'dart:convert';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'class_teaching_controller.dart';
import 'teaching_subject.dart';

class LessonNote {
  LessonNote(String? value) : raw = value ?? '' {
    try {
      final input = jsonDecode(raw);
      if (input is Json && input['edayaLogbook'] is Json) envelope = input;
    } on FormatException {
      /* Unstructured lesson text. */
    }
  }
  final String raw;
  Json? envelope;
  Json? get body => envelope?['edayaLogbook'];
  String get content =>
      body == null ? raw : (body?['content'] as String? ?? '');
  List<String> get extras => [
    ...(body?['objectives'] as List? ?? []).whereType<String>(),
    if (body?['homework'] is String) body!['homework'] as String,
  ].where((s) => s.trim().isNotEmpty).toList();
  String? update(String text) => envelope == null
      ? (text.trim().isEmpty ? null : text.trim())
      : jsonEncode({
          ...envelope!,
          'edayaLogbook': {...body!, 'content': text},
        });
}

class LessonEntry {
  LessonEntry(this.lesson, this.progress)
    : note = LessonNote(lesson['sessionNote']);
  final Json lesson;
  final LessonNote note;
  final List<Json> progress;
  String get id => lesson['id'];
  String get date => (lesson['startsAt'] as String).split('T').first;
  String get title => lesson['displayLabel'] ?? '';
}

class ClassLogbook {
  ClassLogbook(this.entries, this.chapters);
  final List<LessonEntry> entries;
  final Map<String, String> chapters;
  static Future<ClassLogbook> read(
    Workspace work,
    String classId,
    String offering,
    String subject,
  ) async {
    final response = await work.client.getClassLogbook({
      'classGroupId': classId,
      'classSubjectId': offering,
    });
    List<Json> list(String key) => rows(response[key] ?? []);
    final titles = <String, String>{
      for (final row in list('subjectMattersRaw'))
        if (row['subjectId'] == subject) row['id']: row['name'],
    };
    // A Rust logbook proposal addresses a chapter link for this class,
    // not the generic subject matter shared by the entire grade.
    final chapters = <String, String>{
      for (final row in list('classSubjectMattersRaw'))
        if (row['classSubjectId'] == offering &&
            titles.containsKey(row['subjectMatterId']))
          row['id']: titles[row['subjectMatterId']]!,
    };
    final items = <String, List<Json>>{};
    for (final row in list('classSubjectProgressRaw')) {
      final id = row['classSubjectMatterId'];
      if (!chapters.containsKey(id)) continue;
      (items[row['lessonSessionId']] ??= []).add({
        'matterId': id,
        'title': chapters[id],
        'notes': row['notes'],
        'completed': row['completed'],
      });
    }
    final entries = [
      for (final e in list('lessonSessionsRaw'))
        if (e['classGroupId'] == classId &&
            e['classSubjectId'] == offering &&
            (e['schoolId'] == null || e['schoolId'] == work.schoolId))
          LessonEntry(e, items[e['id']] ?? []),
    ];
    entries.sort(
      (a, b) =>
          (b.lesson['startsAt'] as String).compareTo(a.lesson['startsAt']),
    );
    return ClassLogbook(entries, chapters);
  }
}

enum LogbookExport { done, empty, failed }

class TeachingLogbookController extends ReadController<ClassLogbook> {
  TeachingLogbookController(this.page, this.item)
    : super(page.session, page.work);
  final ClassTeachingController page;
  final TeachingSubject item;
  @override
  bool get canLoad =>
      current &&
      page.canLoad &&
      page.tab == 'logbook' &&
      page.selected == item &&
      page.data!.group.allows('CLASS_LOGBOOK_READ', subject: item.subjectId);
  @override
  Future<ClassLogbook> read(LevitTaskContext task) =>
      ClassLogbook.read(work, page.classId, item.id, item.subjectId);
  List<Json> get periods => work.catalog['periods'] == null ? [] : work.periods;
  Json? get period => periods
      .where((p) => p['id'] == page.uri.queryParameters['periodId'])
      .firstOrNull;
  List<LessonEntry> get entries {
    final p = period;
    if (p == null) return data!.entries;
    return data!.entries
        .where(
          (e) =>
              e.date.compareTo(p['startDate'].split('T').first) >= 0 &&
              e.date.compareTo(p['endDate'].split('T').first) <= 0,
        )
        .toList();
  }

  final _busy = LxVar(false);
  final _status = LxVar<LogbookExport?>(null);
  bool get busy => _busy.value;
  LogbookExport? get status => _status.value;
  String? _request;
  bool get canVisit =>
      page.data!.group.allows('TIMETABLE_READ', subject: item.subjectId);
  void visit(LessonEntry entry) {
    if (canLoad && canVisit && entries.contains(entry)) {
      page.shell.router.openRelated(
        Uri(
          pathSegments: [
            '',
            'classes',
            page.classId,
            'timetable',
            entry.id,
            'logbook',
          ],
          queryParameters: {'week': entry.date},
        ),
      );
    }
  }

  void select(String? value) {
    if (busy || !canLoad) return;
    _status.value = null;
    _request = null;
    page.updateQuery({'periodId': value == '' ? null : value});
  }

  Future<void> export(String locale) async {
    final target = period;
    if (!canLoad || busy || target == null) return;
    _busy.value = true;
    _status.value = null;
    try {
      await work.client.requestDocumentIssuance({
        'templateKey': 'logbook.v1',
        'classGroupId': page.classId,
        'sourceId': page.classId,
        'academicYearId': work.yearId,
        'academicPeriodId': target['id'],
        'classSubjectId': item.id,
        'locale': locale,
        'requestId': _request ??= newUuid(),
      });
      if (canLoad) _status.value = LogbookExport.done;
      _request = null;
    } catch (error) {
      if (canLoad) {
        _status.value = switch (error) {
          ApiError(body: {'code': 'DOCUMENT_SOURCE_MISSING'}) =>
            LogbookExport.empty,
          _ => LogbookExport.failed,
        };
      }
    } finally {
      if (current) _busy.value = false;
    }
  }
}

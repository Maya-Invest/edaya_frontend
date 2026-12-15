import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/features/reference_catalog/reference_catalog_service.dart';

import 'subject_catalog.dart';

class SubjectService {
  SubjectService(this.work, this.level);
  final Workspace work;
  final String level;
  String get year => work.yearId!;
  SchoolClient get client => work.client;
  Json get context => {'gradeLevelId': level, 'academicYearId': year};
  bool _access(String permission) => work
      .scopes(permission)
      .any(
        (s) => switch (s) {
          SchoolGrantScope() => true,
          AllGrantScope(:final grain) => grain == GrantGrain.gradeLevel,
          GradeLevelGrantScope(:final gradeLevelId) => gradeLevelId == level,
          _ => false,
        },
      );
  bool get configure => _access('REPORT_CARD_CONFIGURE');
  bool get manage => _access('ACADEMIC_PROGRAM_MANAGE');
  // Rust checks school_for_year for chapter writes, but grade_access for subjects.
  bool get manageChapters => work
      .scopes('ACADEMIC_PROGRAM_MANAGE')
      .whereType<SchoolGrantScope>()
      .isNotEmpty;
  Future<Map<String, int>> revisions(String subject) async {
    if (!manage) throw ApiError(403, null);
    final rows = await client.classSubjects.listAll({'subjectId': subject});
    if (rows.any((row) => row['subjectId'] != subject)) {
      throw const FormatException('Wrong subject');
    }
    return {
      for (final row in rows)
        row['id'] as String: row['participationRevision'] as int,
    };
  }

  Future<void> editSubject(Json payload) async {
    if (!manage || payload.containsKey('reportModuleId') && !configure) {
      throw ApiError(403, null);
    }
    final row = await client.updateSubject(payload);
    checkRows([row]);
    if (row['id'] != payload['subjectId']) {
      throw const FormatException('Subject mismatch');
    }
  }

  Future<void> removeSubject(String id) async {
    if (!manage) throw ApiError(403, null);
    await client.removeSubject({'subjectId': id});
  }

  Future<void> saveChapter(Json payload) async {
    if (!manageChapters) throw ApiError(403, null);
    final row = await client.configureSubjectMatter(payload);
    if (row['id'] != payload['id'] ||
        row['subjectId'] != payload['subjectId']) {
      throw const FormatException('Chapter mismatch');
    }
  }

  Future<void> removeChapter(String id) async {
    if (!manageChapters) throw ApiError(403, null);
    await client.removeSubjectMatter({'subjectMatterId': id});
  }

  bool get inspect => manage || _access('ACADEMIC_PROGRAM_READ');
  bool get readable =>
      work.yearId != null &&
      (_access('ACADEMIC_CATALOG_READ') ||
          _access('ACADEMIC_CATALOG_MANAGE') ||
          configure);
  Future<List<CatalogEntry>> references(ReferenceCatalogKind kind) async =>
      kind.canRead(work)
      ? ReferenceCatalogService(work, kind).load()
      : const [];
  void verify(Json row) {
    if (row['academicYearId'] != year || row['gradeLevelId'] != level) {
      throw const FormatException('Wrong year or grade');
    }
  }

  void checkRows(List<Json> list) {
    final ids = <String>{};
    for (final r in list) {
      verify(r);
      final id = r['id'];
      if (r['schoolId'] != work.schoolId ||
          id is! String ||
          id.isEmpty ||
          !ids.add(id)) {
        throw const FormatException('Invalid catalog record');
      }
    }
  }

  Future<SubjectCatalog> read() async {
    if (!readable) throw ApiError(403, null);
    final config = await client.getReportConfiguration(context);
    verify(config);
    final settings = config['settings'] as Json;
    if (settings['academicYearId'] != year) {
      throw const FormatException('Wrong year');
    }
    final modules = rows(config['modules']),
        subjects = rows(config['subjects']);
    checkRows(modules);
    checkRows(subjects);
    final sections = modules.map(ReportModule.new).toList()
      ..sort(ReportModule.compare);
    final ids = subjects.map((r) => r['id'] as String).toList();
    final chapters = <String, List<SubjectChapter>>{};
    if (inspect) {
      final seen = <String>{};
      for (var i = 0; i < ids.length; i += 50) {
        final subset = ids.skip(i).take(50).toList();
        final entries = await client.subjectMatters.listAll({
          'subjectId': {r'$in': subset},
        });
        for (final r in entries) {
          final entry = SubjectChapter(r);
          if (!subset.contains(entry.subject) ||
              entry.id.isEmpty ||
              !seen.add(entry.id)) {
            throw const FormatException('Invalid chapter');
          }
          (chapters[entry.subject] ??= []).add(entry);
        }
      }
    }
    final items = <CatalogSubject>[];
    for (final r in subjects) {
      final entries = chapters[r['id']] ?? [];
      entries.sort((a, b) => a.order.compareTo(b.order));
      final subject = CatalogSubject(r, entries);
      if (subject.moduleId != null &&
          !sections.any((m) => m.id == subject.moduleId)) {
        throw const FormatException('Missing module');
      }
      items.add(subject);
    }
    items.sort(CatalogSubject.compare);
    return SubjectCatalog(
      settings['revision'],
      settings['passThreshold'],
      sections,
      items,
      await references(categoriesKind),
    );
  }

  Future<void> configureReport(Json payload) async {
    if (!configure) throw ApiError(403, null);
    final body = {...payload, ...context};
    final reply = payload.containsKey('action')
        ? await client.configureReportModules(body)
        : await client.configureReportSettings(body);
    verify(reply);
    if (reply['settings']['revision'] <= payload['expectedRevision']) {
      throw const FormatException('Revision mismatch');
    }
  }

  Future<void> createSubject(Json payload) async {
    if (!manage || payload.containsKey('reportModuleId') && !configure) {
      throw ApiError(403, null);
    }
    final reply = await client.configureSubject({...payload, ...context});
    checkRows([reply]);
    if (reply['id'] != payload['id']) {
      throw const FormatException('Subject mismatch');
    }
  }
}

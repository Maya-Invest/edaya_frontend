import 'dart:convert';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';

import 'import_file.dart';
import 'import_kind.dart';

class ImportDetail {
  ImportDetail(this.batch, this.files, this.lines, this.counts);
  final Json batch;
  final Map<String, Json> files;
  final List<Json> lines;
  final Json counts;
  String get id => batch['id'];
  int get revision => batch['revision'];
  String get state => batch['state'];
  bool get running => state == 'running';
  bool get validated => state == 'validated';
  int get ready => lines.where((e) => e['outcome'] == 'pending').length;
  Json? get approval {
    final digest = batch['previewDigest'];
    if (!validated ||
        digest is! String ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(digest) ||
        ready == 0) {
      return null;
    }
    return {'batchId': id, 'revision': revision, 'previewDigest': digest};
  }
}

class ImportService {
  ImportService(this.work, this.transfer);
  final Workspace work;
  final FileTransfer transfer;
  late final years = {
    for (final year in yearsFor(work.catalog, work.member))
      year['id'] as String: year['name'] as String,
  };
  Future<Json> _post(String endpoint, Json data) {
    if (work.grants.schoolId != work.schoolId ||
        work.grants.actorId != work.member.actor ||
        ImportKind.allowedFor(work).isEmpty) {
      throw ApiError(403, null);
    }
    return work.client.requestRoute<Json>(
      'POST',
      '/core/imports/$endpoint',
      body: data,
    );
  }

  void _require(bool condition) {
    if (!condition) throw const FormatException('Invalid import data');
  }

  bool owns(Json batch) =>
      batch['createdByStaffId'] == work.member.actor &&
      batch['createdBySubjectId'] == work.account.id &&
      batch['schoolId'] == work.schoolId;
  void _checkBatch(Json b, {String? id}) {
    _require(
      b['schoolId'] == work.schoolId &&
          b['id'] is String &&
          b['id'].isNotEmpty &&
          (id == null || b['id'] == id) &&
          b['revision'] is int &&
          b['revision'] > 0 &&
          b['academicYearId'] is String &&
          importModes.contains(b['defaultOnExisting']) &&
          importStates.contains(b['state']),
    );
  }

  Future<List<Json>> history({String? before}) async {
    final list = rows(
      (await _post('history', {'limit': 100, 'before': ?before}))['batches'],
    );
    for (final b in list) {
      _checkBatch(b);
    }
    return list;
  }

  Future<ImportDetail> status(ImportDetail old) async {
    final result = await _post('status', {'batchId': old.id});
    final Json b = result['batch'];
    _checkBatch(b, id: old.id);
    if (b['state'] == 'running' &&
        b['revision'] == old.revision &&
        b['academicYearId'] == old.batch['academicYearId']) {
      return ImportDetail(b, old.files, old.lines, result['counts']);
    }
    return detail(old.id);
  }

  ImportDetail _detail(Json d, String id) {
    final Json batch = d['batch'];
    _checkBatch(batch, id: id);
    final files = <String, Json>{};
    for (final row in rows(d['files'])) {
      _require(
        row['schoolId'] == work.schoolId &&
            row['batchId'] == id &&
            ImportKind.parse(row['type']) != null,
      );
      final String file = row['fileId'];
      if (!files.containsKey(file) ||
          files[file]!['revision'] < row['revision']) {
        files[file] = row;
      }
    }
    final lines = rows(d['rows']);
    final seen = <String>{};
    for (final row in lines) {
      final source = row['source'];
      final file = files[source['fileId']];
      _require(
        seen.add(row['id']) &&
            row['batchId'] == id &&
            row['schoolId'] == work.schoolId &&
            file != null &&
            file['type'] == row['type'] &&
            source['row'] is int &&
            importOutcomes.contains(row['outcome']) &&
            row['issues'] is List,
      );
    }
    return ImportDetail(batch, files, lines, d['counts']);
  }

  Future<ImportDetail> detail(String id) async =>
      _detail(await _post('detail', {'batchId': id}), id);
  Future<Json> create(Json settings) async {
    _require(years.containsKey(settings['academicYearId']));
    final b = await _post('create', settings);
    _checkBatch(b);
    _require(owns(b) && b['academicYearId'] == settings['academicYearId']);
    return b;
  }

  void _owner(ImportDetail d) {
    if (!owns(d.batch)) throw ApiError(403, null);
  }

  Future<ImportDetail> change(
    ImportDetail d,
    String action, [
    Json args = const {},
  ]) async {
    _owner(d);
    if (action == 'confirm') {
      final body = d.approval;
      _require(body != null);
      for (final line in d.lines.where((e) => e['outcome'] == 'pending')) {
        if (ImportKind.parse(line['type'])?.allowed(work) != true) {
          throw ApiError(403, null);
        }
      }
      args = body!;
    }
    _require(
      const {
        'confirm',
        'validate',
        'cancel',
        'retry',
        'settings',
        'resolve',
      }.contains(action),
    );
    final response = await _post(action, {...args, 'batchId': d.id});
    if (const {'validate', 'retry', 'resolve'}.contains(action)) {
      return _detail(response, d.id);
    }
    _checkBatch(response, id: d.id);
    _require(response['academicYearId'] == d.batch['academicYearId']);
    return ImportDetail(response, d.files, d.lines, d.counts);
  }

  Future<List<Json>> candidates(
    ImportDetail d,
    String row,
    String field,
  ) async {
    _owner(d);
    final response = await _post('candidates', {
      'batchId': d.id,
      'rowId': row,
      'field': field,
    });
    if (response['revision'] != d.revision) throw ApiError(409, null);
    return rows(response['candidates']);
  }

  Future<void> upload(
    ImportDetail d,
    ImportKind kind,
    ImportFile file,
    String? replace,
  ) async {
    _owner(d);
    if (!kind.allowed(work)) throw ApiError(403, null);
    ImportFile.validate(file.name, file.bytes.length);
    if (replace != null) {
      _require(d.files[replace]?['type'] == kind.key);
    }
    final saved = await _post('submit', {
      'batchId': d.id,
      'type': kind.key,
      'fileName': file.name,
      'fileId': ?replace,
      'base64': base64Encode(file.bytes),
    });
    _require(
      saved['batchId'] == d.id &&
          saved['schoolId'] == work.schoolId &&
          saved['type'] == kind.key &&
          (replace == null || saved['fileId'] == replace),
    );
  }

  Future<void> download(
    String endpoint,
    String format,
    Json data,
    bool Function() active,
  ) async {
    _require(
      ['template', 'report', 'export'].contains(endpoint) &&
          ['csv', 'xlsx'].contains(format),
    );
    if (endpoint != 'report' &&
        ImportKind.parse(data['type'])?.allowed(work) != true) {
      throw ApiError(403, null);
    }
    String? after;
    final seen = <String>{};
    var page = 0;
    do {
      if (!active()) return;
      final reply = await _post(endpoint, {
        ...data,
        'format': format,
        if (endpoint == 'export') ...{'limit': 500, 'after': ?after},
      });
      if (!active()) return;
      final String name = reply['fileName'];
      final String mime = reply['contentType'];
      _require(
        name.endsWith('.$format') &&
            !name.contains(RegExp(r'[/\\]')) &&
            mime ==
                (format == 'csv'
                    ? 'text/csv'
                    : 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'),
      );
      final suffix = endpoint == 'export' ? '-${++page}.$format' : '.$format';
      transfer.save(
        name.replaceFirst(RegExp(r'\.(xlsx|csv)$'), suffix),
        mime,
        base64Decode(reply['base64']),
      );
      after = endpoint == 'export' ? reply['nextCursor'] : null;
      _require(after == null || seen.add(after));
    } while (after != null);
  }
}

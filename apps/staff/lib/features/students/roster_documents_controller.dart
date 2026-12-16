import 'dart:convert';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'students_controller.dart';

class RosterDocumentsController extends LevitController {
  RosterDocumentsController(this.directory);
  final StudentsController directory;
  final _busy = LxVar(false), _failed = LxVar(false);
  final _remaining = LxVar<int?>(null);
  bool get busy => _busy.value;
  bool get failed => _failed.value;
  int? get remaining => _remaining.value;
  String? _key;
  String _rosterRequest = '';
  bool _sent = false;
  final _pending = <String, Json>{};
  final _batches = <String, String>{};
  bool get active =>
      !isClosed &&
      directory.here &&
      directory.selected == null &&
      directory.classId != null &&
      directory.work.forStudent('CLASS_READ', '', directory.classId) &&
      directory.work.yearId != null;
  bool get ready =>
      active && !busy && directory.data?.records.isNotEmpty == true;

  @override
  void onInit() {
    super.onInit();
    LxWorker.onChangeDistinct(
      lxComputed(() => directory.query.address(), isSensitive: true),
      (_) {
        _remaining.value = null;
        _failed.value = false;
      },
    );
  }

  Future<void> request(String language) async {
    if (!ready) return;
    final uri = directory.query.address();
    final group = directory.classId!,
        api = directory.work.client,
        year = directory.work.yearId!;
    bool valid() => active && directory.query.address() == uri;
    _busy.value = true;
    _failed.value = false;
    _remaining.value = null;
    try {
      final result = await api.getClassRosterMemberIds({
        'classGroupId': group,
        'q': ?directory.query.fields['q'],
        'status': ?directory.query.fields['status'],
      });
      if (!valid()) return;
      final ids = (result['studentIds'] as List)
          .cast<String>()
          .toSet()
          .toList();
      if (ids.isEmpty) throw const FormatException('Empty class');
      final key = jsonEncode([group, year, uri.query, language, ids]);
      if (key != _key) {
        _key = key;
        _sent = false;
        _rosterRequest = newUuid();
        _pending.clear();
        _batches.clear();
        for (final id in ids) {
          _pending[id] = {
            'sourceId': id,
            'studentId': id,
            'classGroupId': group,
            'requestId': newUuid(),
          };
        }
      }
      final base = {'locale': language, 'academicYearId': year};
      if (!_sent) {
        await api.requestDocumentIssuance({
          ...base,
          'templateKey': 'class-roster.v1',
          'requestId': _rosterRequest,
          'sourceId': group,
          'classGroupId': group,
        });
        if (!valid()) return;
        _sent = true;
      }
      final pending = _pending.values.toList();
      for (var offset = 0; offset < pending.length; offset += 50) {
        if (!valid()) return;
        final items = pending.skip(offset).take(50).toList();
        final batchKey = jsonEncode(items.map((e) => e['studentId']).toList());
        final response = await api.requestDocumentIssuanceBatch({
          ...base,
          'templateKey': 'student-id-card.v1',
          'requestId': _batches.putIfAbsent(batchKey, newUuid),
          'items': items,
        });
        if (!valid()) return;
        _batches.remove(batchKey);
        for (final row in rows(response['items'])) {
          if (row['issuanceId'] != null &&
              items.any((item) => item['sourceId'] == row['sourceId'])) {
            _pending.remove(row['sourceId']);
          }
        }
      }
      _remaining.value = _pending.length;
      if (_pending.isEmpty) _key = null;
    } catch (_) {
      if (valid()) _failed.value = true;
    } finally {
      if (!isClosed) _busy.value = false;
    }
  }
}

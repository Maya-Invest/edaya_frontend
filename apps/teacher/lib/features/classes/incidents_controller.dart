import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../live/entity_queries.dart';

class TeacherDisciplineController extends LevitController {
  TeacherDisciplineController({
    required this.classId,
    required this.client,
    this.incidentId,
    this.editFacts = false,
    required this.outbox,
  });
  final String classId;
  final SchoolClientFactory client;
  final String? incidentId;
  final bool editFacts;
  final _nextCursor = LxVar<String?>(null);
  late final nextCursor = _nextCursor.asReadable;
  final _readFailed = LxVar(false);
  late final readFailed = _readFailed.asReadable;
  bool failedContinuation = false;
  Completer<void>? _abort;
  final TeacherOutboxStore outbox;
  final _incidents = LxVar<List<Map<String, dynamic>>>([], isSensitive: true);
  late final incidents = _incidents.asReadable;
  final _students = LxVar<List<Map<String, dynamic>>>([], isSensitive: true);
  late final students = _students.asReadable;
  final _message = LxVar('');
  late final message = _message.asReadable;
  final _busy = LxVar(false);
  late final busy = _busy.asReadable;
  @override
  void onInit() {
    super.onInit();

    unawaited(load());
  }

  @override
  Future<void> onClose() async {
    _abort?.complete();
    _abort = null;
    await super.onClose();
  }

  Future<void> load({bool more = false}) async {
    if (isClosed || (more && (busy.value || nextCursor.value == null))) return;
    _abort?.complete();
    final abort = _abort = Completer<void>();
    bool current() => identical(_abort, abort) && !isClosed;
    _busy.value = true;
    if (readFailed.value) _message.value = '';
    _readFailed.value = false;
    try {
      final api = client();
      final id = incidentId;
      if (id != null) {
        final data = await api.getTeacherIncidentDetail({
          'classGroupId': classId,
          'incidentId': id,
        }, abortTrigger: abort.future);
        if (!current()) return;
        final incident = data['incident'] as Map<String, dynamic>;
        if (incident['id'] != id)
          throw const FormatException('Unexpected incident');
        final eligibility = data['eligibility'] as Map<String, dynamic>;
        final historical = ((eligibility['context'] as Map)['students'] as List)
            .cast<Map>();
        final names = <String, Map<String, dynamic>>{
          for (final student in historical)
            student['id'] as String: {
              'id': student['id'],
              'firstName': student['name'],
              'lastName': '',
            },
        };
        if (editFacts) {
          final placements = await api.enrollments.listAll(
            activeEnrollmentsForClass(classId),
          );
          if (!current()) return;
          final ids = placements
              .map((row) => row['studentId'] as String)
              .toSet()
              .toList();
          for (var start = 0; start < ids.length; start += 100) {
            final rows = await api.students.list({
              ...entitiesByIds(ids.skip(start).take(100).toList()),
              r'$limit': 100,
            });
            if (!current()) return;
            for (final row in rows) {
              names[row['id'] as String] = row;
            }
          }
        }
        _students.value = names.values.toList();
        _incidents.value = [
          {
            ...incident,
            'proposal': eligibility['official'],
            'eligibility': eligibility,
          },
        ];
      } else {
        final previousCount = incidents.value.length;
        final rows = more ? [...incidents.value] : <Map<String, dynamic>>[];
        var cursor = more ? nextCursor.value : null;
        do {
          final data = await api.getTeacherIncidents({
            'classGroupId': classId,
            'cursor': ?cursor,
          }, abortTrigger: abort.future);
          if (!current()) return;
          rows.addAll((data['items'] as List).cast<Map<String, dynamic>>());
          cursor = data['nextCursor'] as String?;
        } while (!more && cursor != null && rows.length < previousCount);
        _incidents.value = {
          for (final row in rows) row['id']: row,
        }.values.toList();
        _nextCursor.value = cursor;
      }
    } on Object catch (error) {
      if (!current()) return;
      if (error is ApiError && [401, 403, 404].contains(error.status)) {
        _incidents.value = [];
        _students.value = [];
        _nextCursor.value = null;
      }
      if (more && error is ApiError && error.status == 400) {
        _incidents.value = [];
        _nextCursor.value = null;
      }
      failedContinuation = more;
      _readFailed.value = true;
      _message.value = '$error';
    } finally {
      if (current()) {
        _abort = null;
        _busy.value = false;
      }
    }
  }

  Future<bool> save(
    Map<String, dynamic> incident,
    Map<String, dynamic> proposal, {
    String? reason,
  }) async {
    final eligibility = incident['eligibility'] as Map;
    final locked = eligibility['locked'] == true;
    if (locked && (reason?.trim().isEmpty ?? true)) return false;
    final pending = (eligibility['corrections'] as List)
        .cast<Map>()
        .where((r) => r['status'] == 'pending')
        .firstOrNull;
    final command = locked
        ? (pending == null
              ? 'request-teacher-correction'
              : 'revise-teacher-correction')
        : 'edit-teacher-incident';
    final body = <String, dynamic>{
      'requestId': newSchoolRequestId(),
      'expectedVersion': pending?['version'] ?? eligibility['version'],
      'proposal': proposal,
      if (locked) 'reason': reason,
      if (pending != null) 'correctionId': pending['id'],
    };
    return send(command, body, correction: locked);
  }

  Future<bool> followUp(String incidentId, String text) => send(
    'append-incident-follow-up',
    {'requestId': newSchoolRequestId(), 'incidentId': incidentId, 'text': text},
    correction: false,
  );
  Future<bool> send(
    String command,
    Map<String, dynamic> body, {
    required bool correction,
  }) async {
    if (busy.value) return false;
    _busy.value = true;
    try {
      await client().runCommand(command, body);
      if (isClosed) return true;
      _message.value = correction
          ? systemL10n().workflowCorrectionPending
          : systemL10n().workflowSynced;
    } on Object catch (error) {
      if (!isRetryableTeacherWriteFailure(error)) {
        if (!isClosed) _message.value = '$error';
        return false;
      }
      await outbox.enqueue(
        buildTeacherOutboxEntry(
          id: body['requestId'] as String,
          kind: TeacherOutboxKind.correction,
          idempotencyKey: body['requestId'] as String,
          payload: {'command': command, 'body': body},
          lastError: '$error',
        ),
      );
      if (!isClosed) _message.value = systemL10n().attendanceSavedLocally;
    } finally {
      if (!isClosed) _busy.value = false;
    }
    await load();
    return true;
  }
}

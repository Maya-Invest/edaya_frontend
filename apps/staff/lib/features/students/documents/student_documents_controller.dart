import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_staff/services/document_download.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';
import '../profile/student_profile_controller.dart';

typedef StudentDocumentsData = ({
  Map<String, Json> templates,
  List<Json> history,
  List<Json> placements,
  String? currency,
});
const annualKey = 'annual-report-card.v1';
const convocationKey = 'convocation.v1';
const generateKeys = {
  'schooling-certificate.v1',
  'enrollment-record.v1',
  'student-id-card.v1',
  'invoice.v1',
  'account-statement.v1',
  'payment-reminder.v1',
  'withdrawal-certificate.v1',
  convocationKey,
};
const convocationFields = ['recipient', 'date', 'location', 'reason'];

class StudentDocumentsController extends ReadController<StudentDocumentsData>
    with LevitTimeMixin {
  StudentDocumentsController(this.profile)
    : super(profile.session, profile.work);
  final StudentProfileController profile;
  late final fields = {
    for (final field in convocationFields) field: own(TextEditingController()),
  };
  final _busy = LxVar(false), _failed = LxVar(false), _invalid = LxVar(false);
  final _expanded = LxVar<String?>(null, isSensitive: true);
  final _requestIds = <String, String>{};
  bool get busy => _busy.value;
  bool get failed => _failed.value;
  bool get invalid => _invalid.value;
  bool expanded(String key) => _expanded.value == key;
  void toggle(String key) => _expanded.value = expanded(key) ? null : key;
  String get id => profile.id;
  @override
  bool get canLoad =>
      profile.documents && profile.can('STUDENT_READ') && work.yearId != null;
  bool get active => current && canLoad;
  bool get canPrepareAnnual =>
      profile.can('REPORT_CARD_GENERATE') || profile.can('REPORT_CARD_PUBLISH');
  bool get annual => profile.action == 'annual-report-card' && canPrepareAnnual;
  bool get form =>
      profile.action == 'generate-document' ||
      profile.action == 'void-document';
  List<String> get generatable =>
      data!.templates.keys.where(generateKeys.contains).toList();
  Set<String> get keys => {
    ...generatable,
    if (canPrepareAnnual) annualKey,
    for (final item in data!.history) item['templateKey'],
  };
  List<Json> copies(String key) =>
      data!.history.where((r) => r['templateKey'] == key).toList();
  String title(String key, String locale) =>
      data?.templates[key]?['titles']?[locale] ??
      copies(key).firstOrNull?['title'] ??
      key;
  bool canIssue(String key, [String? classId]) {
    if (!active) return false;
    final permission = switch (key) {
      'report-card.v1' || annualKey => 'REPORT_CARD_EXPORT',
      'annual-transcript.v1' => 'REPORT_CARD_READ',
      'invoice.v1' ||
      'payment-reminder.v1' ||
      'receipt.v1' ||
      'settlement-quittance.v1' => 'PAYMENT_READ',
      'account-statement.v1' => 'FINANCIAL_REPORT_READ',
      'class-roster.v1' => 'CLASS_READ',
      'teacher-timetable.v1' || 'class-timetable.v1' => 'TIMETABLE_READ',
      'logbook.v1' => 'CLASS_LOGBOOK_READ',
      'attendance-sheet.v1' => 'ATTENDANCE_READ',
      'incident-report.v1' => 'DISCIPLINE_READ',
      _ => 'STUDENT_READ',
    };
    return work.forStudent(permission, id, classId ?? profile.data?['classId']);
  }

  String? source(String key) {
    if (!canIssue(key)) return null;
    final placements = data!.placements.where(
      (p) => p['academicYearId'] == work.yearId,
    );
    return switch (key) {
      'schooling-certificate.v1' || 'enrollment-record.v1' =>
        placements.where((p) => p['status'] == 'active').firstOrNull?['id'],
      'withdrawal-certificate.v1' =>
        placements
            .where(
              (p) => p['status'] == 'closed' && p['endReason'] == 'withdrawn',
            )
            .firstOrNull?['id'],
      'invoice.v1' || 'account-statement.v1' || 'payment-reminder.v1' =>
        data!.currency?.isNotEmpty == true
            ? 'sya:${work.schoolId}:$id:${work.yearId}:${data!.currency}'
            : null,
      'student-id-card.v1' || convocationKey => id,
      _ => null,
    };
  }

  bool missingPhoto(String key) =>
      key == 'student-id-card.v1' &&
      profile.data?['photoUrl'] == null &&
      profile.data?['photoAttachmentId'] == null;
  bool canVoid(Json row) =>
      active &&
      data!.history.contains(row) &&
      work.forStudent(
        'DOCUMENT_VOID',
        id,
        row['classGroupId'] ?? profile.data?['classId'],
      ) &&
      {'ready', 'failed'}.contains(row['status']);
  bool canRun(Json row) =>
      active &&
      data!.history.contains(row) &&
      canIssue(row['templateKey'], row['classGroupId']) &&
      {'ready', 'preview', 'failed'}.contains(row['status']);
  String? get generateKey {
    if (profile.action != 'generate-document') return null;
    final key = profile.target ?? generatable.firstOrNull;
    return key != null && generatable.contains(key) && canIssue(key)
        ? key
        : null;
  }

  Json? get voidTarget => profile.action == 'void-document'
      ? data!.history
            .where((r) => r['id'] == profile.target && canVoid(r))
            .firstOrNull
      : null;
  void generate(String key) {
    if (!busy && canIssue(key) && source(key) != null) {
      profile.open('generate-document', target: key);
    }
  }

  void revoke(Json row) {
    if (!busy && canVoid(row)) profile.open('void-document', target: row['id']);
  }

  void close() {
    if (!busy) profile.open(null);
  }

  bool _done = false;
  @override
  void onInit() {
    super.onInit();
    final router = profile.directory.shell.router;
    own(
      router.guardExit((next) async {
        if (!active || _done || next == router.address) return true;
        if (busy) return false;
        if (!form || fields.values.every((f) => f.text.trim().isEmpty)) {
          return true;
        }
        final context = router
            .router
            .routerDelegate
            .navigatorKey
            .currentState
            ?.overlay
            ?.context;
        return context != null &&
            await confirmDiscard(context) &&
            active &&
            !busy;
      }),
    );
  }

  Future<List<Json>> _list(String key, Json body) async {
    final response = await work.client.requestRoute<Object?>(
      'POST',
      '/core/queries/$key',
      body: body,
    );
    return rows(response is Json ? response['items'] : response);
  }

  Future<String?> _currency(Json scope) async {
    if (!profile.can('PAYMENT_READ') && !profile.can('FINANCIAL_REPORT_READ')) {
      return null;
    }
    try {
      final result = await work.client.getStudentFinanceSummary(scope);
      if (result['studentId'] != null && result['studentId'] != id) return null;
      return result['currency']?.toString().trim();
    } on ApiError catch (e) {
      if (e.status == 401) rethrow;
      return null;
    }
  }

  @override
  Future<StudentDocumentsData> read(LevitTaskContext task) async {
    cancelTimer('poll');
    final query = {'studentId': id, 'academicYearId': work.yearId};
    final (templates, history, placements, currency) = await (
      _list('list-document-templates', {}),
      _list('list-document-issuances', query),
      profile.can('ENROLLMENT_READ')
          ? profile.history()
          : Future.value(<Json>[]),
      _currency(query),
    ).wait;
    task.throwIfCancelled();
    final owned =
        history
            .where(
              (row) =>
                  row['studentId'] == id &&
                  row['academicYearId'] == work.yearId &&
                  (row['schoolId'] == null || row['schoolId'] == work.schoolId),
            )
            .toList()
          ..sort((a, b) => '${b['createdAt']}'.compareTo('${a['createdAt']}'));
    if (active &&
        !form &&
        !annual &&
        owned.any((r) => {'requested', 'rendering'}.contains(r['status']))) {
      debounce('poll', const Duration(seconds: 5), () {
        if (active && !busy && !form && !annual) unawaited(refresh());
      });
    }
    return (
      templates: {
        for (final item in templates) item['templateKey'] as String: item,
      },
      history: owned,
      placements: placements,
      currency: currency,
    );
  }

  Future<void> _submit(
    String identity,
    Future<void> Function(String request) send, {
    bool dismiss = false,
    bool reload = true,
  }) async {
    if (busy || !active) return;
    _busy.value = true;
    _failed.value = false;
    final request = _requestIds.putIfAbsent(identity, newUuid);
    try {
      await send(request);
      if (!active) return;
      _requestIds.remove(identity);
      if (dismiss) {
        _done = true;
        profile.open(null);
      } else if (reload) {
        await refresh();
      }
    } catch (_) {
      if (active) _failed.value = true;
    } finally {
      if (current) _busy.value = false;
    }
  }

  Future<void> save(String language) async {
    if (!active || busy || data == null) return;
    final key = generateKey, row = voidTarget;
    final values = {
      for (final item in fields.entries) item.key: item.value.text.trim(),
    };
    _invalid.value = false;
    if (key != null && source(key) != null) {
      if (key == convocationKey && values.values.any((v) => v.isEmpty)) {
        _invalid.value = true;
        return;
      }
      await _submit('$language-$key-$values', (request) async {
        await work.client.requestDocumentIssuance({
          'requestId': request,
          'templateKey': key,
          'sourceId': source(key),
          'studentId': id,
          'academicYearId': work.yearId,
          'locale': language,
          if (key == convocationKey) 'staffFields': values,
        });
      }, dismiss: true);
    } else if (row != null) {
      if (values['reason']!.isEmpty) {
        _invalid.value = true;
        return;
      }
      await _submit('void-${row['id']}-$values', (request) async {
        await work.client.voidDocumentIssuance({
          'requestId': request,
          'issuanceId': row['id'],
          'reason': values['reason'],
        });
      }, dismiss: true);
    }
  }

  Future<void> run(Json row) async {
    if (!canRun(row) || busy) return;
    final String item = row['id'];
    final retry = row['status'] == 'failed';
    await _submit(item, (request) async {
      if (retry) {
        await work.client.retryDocumentIssuance({
          'requestId': request,
          'issuanceId': item,
        });
      } else {
        await DocumentDownload.save(
          session,
          work,
          item,
          'student',
          () => active && canRun(row),
        );
      }
    }, reload: retry);
  }
}

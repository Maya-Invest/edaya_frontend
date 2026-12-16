import 'dart:async';
import 'package:edaya_staff/services/document_download.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';
import 'teacher_form.dart';
import 'teacher_profile_controller.dart';

typedef DocumentData = ({Map<String, Json> templates, List<Json> history});

class TeacherDocumentsController extends ReadController<DocumentData>
    with LevitTimeMixin, TeacherForm {
  TeacherDocumentsController(this.profile)
    : super(profile.session, profile.work);
  @override
  final TeacherProfileController profile;
  static const template = 'teacher-timetable.v1';
  late final reason = own(TextEditingController());
  final _invalid = LxVar(false), _busy = LxVar(false), _failed = LxVar(false);
  final _details = LxVar<Set<String>>({});
  bool expanded(Json row) => _details.value.contains(row['id']);
  void toggle(Json row) {
    if (!active || data?.history.contains(row) != true) return;
    final id = row['id'] as String;
    _details.value = expanded(row)
        ? ({..._details.value}..remove(id))
        : {..._details.value, id};
  }

  bool get busy => _busy.value || saving;
  bool get invalid => _invalid.value;
  bool get failed => _failed.value;
  final _empty = LxVar(false);
  bool get noTimetable => _empty.value;
  final _requests = <String, String>{};
  @override
  bool get dirty => voiding && reason.text.trim().isNotEmpty;
  @override
  bool get canLoad =>
      profile.permitted &&
      profile.tab == 'documents' &&
      work.can('TIMETABLE_READ');
  bool get planning =>
      active &&
      work.can('TIMETABLE_MANAGE') &&
      WorkspaceLink.tools.allows(work.can);
  bool get generating => profile.action == 'generate-document';
  bool get hasTemplate => data?.templates[template] != null;
  bool get voiding => profile.action == 'void-document' && target != null;
  Json? get target => data?.history
      .where((r) => r['id'] == profile.target && canVoid(r))
      .firstOrNull;
  bool canVoid(Json row) =>
      work.can('DOCUMENT_VOID') &&
      const {'ready', 'failed'}.contains(row['status']);
  bool canDownload(Json row) =>
      const {'ready', 'preview'}.contains(row['status']);
  // The bound school client scopes Rust projections which omit schoolId.
  bool owns(Json r) =>
      (r['schoolId'] == null || r['schoolId'] == work.schoolId) &&
      r['templateKey'] == template &&
      r['sourceId'] == profile.id &&
      r['academicYearId'] == work.yearId;
  String title(String key, String language) =>
      data?.templates[key]?['titles']?[language] ?? key;
  void plan() {
    if (planning && !busy) {
      profile.page.shell.router.openRelated(
        Uri(
          path: '/configuration/tools',
          queryParameters: const {
            'task': 'generate-timetable',
            'taskStep': 'setup',
            'taskPanel': 'subjects',
          },
        ),
      );
    }
  }

  void generate() {
    if (active && hasTemplate && !busy) profile.openAction('generate-document');
  }

  void remove(Json row) {
    if (active && !busy && canVoid(row) && data!.history.contains(row)) {
      profile.openAction('void-document', target: row['id']);
    }
  }

  Future<List<Json>> _list(String key, Json body) async {
    final response = await work.client.requestRoute<Object?>(
      'POST',
      '/core/queries/$key',
      body: body,
    );
    return rows(response is Json ? response['items'] : response);
  }

  @override
  Future<DocumentData> read(LevitTaskContext task) async {
    cancelTimer('poll');
    final (templates, history) = await (
      _list('list-document-templates', {}),
      _list('list-document-issuances', {
        'sourceId': profile.id,
        'academicYearId': work.yearId,
      }),
    ).wait;
    task.throwIfCancelled();
    final owned = history.where(owns).toList();
    if (active &&
        canLoad &&
        !generating &&
        !voiding &&
        owned.any(
          (row) => const {'requested', 'rendering'}.contains(row['status']),
        )) {
      debounce('poll', const Duration(seconds: 5), () {
        if (active && canLoad && !busy) unawaited(refresh());
      });
    }
    return (
      templates: {
        for (final row in templates) row['templateKey'] as String: row,
      },
      history: owned,
    );
  }

  void submit(String language) {
    if (!active || busy || !canLoad) return;
    final api = work.client;
    final note = reason.text.trim();
    if (voiding && note.isEmpty) {
      _invalid.value = true;
      return;
    }
    if (!voiding && !(generating && hasTemplate)) return;
    final key = generating
        ? 'generate-$language'
        : 'void-${target!['id']}-$note';
    final request = _requests.putIfAbsent(key, newUuid);
    unawaited(
      commit(() async {
        if (generating) {
          _empty.value = false;
          try {
            await api.requestDocumentIssuance({
              'requestId': request,
              'sourceId': profile.id,
              'teacherId': profile.id,
              'locale': language,
              'academicYearId': work.yearId,
              'templateKey': template,
            });
          } on ApiError catch (error) {
            if (error.body case {'code': 'DOCUMENT_TIMETABLE_EMPTY'}) {
              if (active) _empty.value = true;
            }
            rethrow;
          }
        } else {
          await api.voidDocumentIssuance({
            'requestId': request,
            'issuanceId': target!['id'],
            'reason': note,
          });
        }
      }),
    );
  }

  static Uri location(String url, String origin) =>
      DocumentDownload.location(url, origin);

  Future<void> run(Json row) async {
    if (!active || busy || !canLoad || data?.history.contains(row) != true) {
      return;
    }
    _busy.value = true;
    _failed.value = false;
    try {
      final id = row['id'] as String;
      if (row['status'] == 'failed') {
        final request = _requests.putIfAbsent(id, newUuid);
        await work.client.retryDocumentIssuance({
          'requestId': request,
          'issuanceId': id,
        });
        if (!active) return;
        _requests.remove(id);
        await refresh();
      } else if (canDownload(row)) {
        await DocumentDownload.save(session, work, id, 'teacher', () => active);
      }
    } catch (_) {
      if (active) _failed.value = true;
    } finally {
      if (active) _busy.value = false;
    }
  }
}

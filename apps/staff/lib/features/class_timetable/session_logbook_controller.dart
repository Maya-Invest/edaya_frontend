import 'dart:convert';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_staff/features/class_teaching/logbook_controller.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'class_timetable_controller.dart';
import 'timetable.dart';

enum EntryStatus { failed, saved, requested, validated, conflict, denied }

typedef LessonBook = ({LessonEntry lesson, Map<String, String> chapters});
EntryStatus responseIssue(Object error) => switch (error) {
  ApiError(status: 403 || 401) => EntryStatus.denied,
  ApiError(status: 409 || 404) => EntryStatus.conflict,
  _ => EntryStatus.failed,
};

class SessionLogbookController extends ReadController<LessonBook> {
  SessionLogbookController(this.page, this.event)
    : super(page.session, page.work);
  final ClassTimetableController page;
  final TimetableEvent event;
  final _busy = LxVar(false),
      _confirm = LxVar(false),
      _status = LxVar<EntryStatus?>(null);
  bool get busy => _busy.value;
  bool get confirming => _confirm.value;
  EntryStatus? get status => _status.value;
  bool get manage =>
      canLoad &&
      !event.cancelled &&
      page.data!.allows('CLASS_LOGBOOK_MANAGE', event.offering);
  bool get validate =>
      canLoad &&
      !event.cancelled &&
      page.data!.allows('CLASS_LOGBOOK_VALIDATE', event.offering);
  bool get editing => manage && page.modal == 'session-logbook';
  @override
  bool get canLoad =>
      current &&
      page.canLoad &&
      page.selected == event &&
      page.tab == 'logbook' &&
      event.offering != null &&
      page.canLog(event);
  @override
  Future<LessonBook> read(LevitTaskContext task) async {
    final subject = page.data!.subjectIds[event.offering];
    if (subject == null) throw ApiError(404, null);
    final book = await ClassLogbook.read(
      work,
      page.classId,
      event.offering!,
      subject,
    );
    final lesson = book.entries.where((row) => row.id == event.id).firstOrNull;
    if (lesson == null) throw ApiError(404, null);
    return (lesson: lesson, chapters: book.chapters);
  }

  void edit() {
    if (!manage || busy || data == null) return;
    _status.value = null;
    _confirm.value = false;
    page.show('session-logbook');
  }

  void close([EntryStatus? result]) {
    if (!canLoad || busy) return;
    page.show(null);
    _status.value = result;
    if (result != null) refresh();
  }

  void confirm(bool value) {
    if (validate && !busy && data != null) _confirm.value = value;
  }

  String? _request;
  Future<void> lock() async {
    if (!confirming || busy || !validate || data == null) return;
    _busy.value = true;
    _status.value = null;
    try {
      // Rust returns TeacherWorkflowStateListResponse even for a single lesson.
      await work.client.runListCommand('validate-teacher-logbook', {
        'requestId': _request ??= newUuid(),
        'lessonSessionIds': [event.id],
      });
      if (!canLoad) return;
      _request = null;
      _confirm.value = false;
      _status.value = EntryStatus.validated;
      await refresh();
    } catch (error) {
      if (canLoad) _status.value = responseIssue(error);
    } finally {
      if (current) _busy.value = false;
    }
  }
}

class LogbookEditorController extends ReadController<Json> {
  LogbookEditorController(this.book) : super(book.session, book.work);
  final SessionLogbookController book;
  @override
  bool get canLoad => current && book.editing && book.data != null;
  final _busy = LxVar(false), _status = LxVar<EntryStatus?>(null);
  bool get busy => _busy.value;
  EntryStatus? get status => _status.value;
  bool get locked => data?['locked'] == true;
  final _content = LxVar('', isSensitive: true),
      _reason = LxVar('', isSensitive: true);
  final _progress = LxVar(<String, Json>{}, isSensitive: true);
  late final contentField = own(TextEditingController()),
      reasonField = own(TextEditingController());
  final notes = <String, TextEditingController>{};
  Json? _pending;
  late LessonNote _note;
  String _base = '', _last = '', _request = '';
  bool _saved = false;
  bool get other =>
      _pending != null && _pending!['authorSubjectId'] != work.account.id;
  bool get ready =>
      canLoad &&
      data != null &&
      !other &&
      !busy &&
      status != EntryStatus.conflict &&
      (!locked || _reason.value.trim().isNotEmpty);
  bool get dirty => data != null && !other && _base != jsonEncode(body);
  bool included(String id) => _progress.value.containsKey(id);
  bool finished(String id) => _progress.value[id]?['completed'] == true;
  Json get initial => {
    'workflow': 'logbook',
    'formatVersion': 2,
    'targetId': book.event.id,
    'sessionNote': null,
    'progress': [],
  };
  @override
  void onInit() {
    super.onInit();
    own(
      book.page.shell.router.guardExit((next) async {
        if (!canLoad || _saved || next == book.page.uri) return true;
        if (busy) return false;
        if (!dirty) return true;
        final context = book
            .page
            .shell
            .router
            .router
            .routerDelegate
            .navigatorKey
            .currentState
            ?.overlay
            ?.context;
        return context != null &&
            await confirmDiscard(context) &&
            canLoad &&
            !busy;
      }),
    );
  }

  @override
  Future<Json> read(LevitTaskContext task) async {
    final response = await work.client.getTeacherWorkflowState({
      'proposal': initial,
    }, abortTrigger: task.cancelled);
    if (!canLoad) throw ApiError(403, null);
    final Json official = response['official'];
    if (official['workflow'] != 'logbook' ||
        official['targetId'] != book.event.id) {
      throw ApiError(403, null);
    }
    task.throwIfCancelled();
    _pending = rows(
      response['corrections'] ?? [],
    ).where((r) => r['status'] == 'pending').firstOrNull;
    if (other) return response;
    final Json source = _pending?['proposal'] ?? official;
    if (source['workflow'] != 'logbook' ||
        source['targetId'] != book.event.id) {
      throw ApiError(403, null);
    }
    _note = LessonNote(source['sessionNote']);
    _content.value = contentField.text = _note.content;
    _reason.value = reasonField.text = _pending?['reason'] ?? '';
    _progress.value = {
      for (final row in rows(source['progress'] ?? []))
        row['matterId']: {
          'matterId': row['matterId'],
          'completed': row['completed'] == true,
          'notes': row['notes'],
        },
    };
    for (final id in book.data!.chapters.keys) {
      final field = notes.putIfAbsent(id, () => own(TextEditingController()));
      field.text = _progress.value[id]?['notes'] ?? '';
    }
    _base = jsonEncode(_body(response));
    return response;
  }

  void content(String text) {
    if (!busy) _content.value = text;
  }

  void reason(String text) {
    if (!busy) _reason.value = text;
  }

  void include(String id, bool selected) {
    if (busy || !canLoad || !book.data!.chapters.containsKey(id)) return;
    final progress = {..._progress.value};
    if (selected) {
      progress[id] = {
        'matterId': id,
        'completed': false,
        'notes': notes[id]!.text.isEmpty ? null : notes[id]!.text,
      };
    } else {
      progress.remove(id);
    }
    _progress.value = progress;
  }

  void change(String id, {bool? done, String? text}) {
    if (!included(id) || busy || !canLoad) return;
    _progress.value = {
      ..._progress.value,
      id: {
        ..._progress.value[id]!,
        'completed': ?done,
        if (text != null) 'notes': text.trim().isEmpty ? null : text.trim(),
      },
    };
  }

  Json _body(Json state) => {
    'expectedVersion': _pending?['version'] ?? state['version'],
    'proposal': {
      ...initial,
      'sessionNote': _note.update(_content.value),
      'progress': _progress.value.values.toList(),
    },
    if (state['locked'] == true) 'reason': _reason.value.trim(),
    if (_pending != null) 'correctionId': _pending!['id'],
  };
  Json get body => _body(data!);
  void close() {
    if (!busy) book.close();
  }

  Future<void> save() async {
    if (!ready) return;
    final command = body;
    final fingerprint = jsonEncode(command);
    if (_last != fingerprint) {
      _request = newUuid();
      _last = fingerprint;
    }
    command['requestId'] = _request;
    _busy.value = true;
    _status.value = null;
    try {
      if (_pending != null) {
        await work.client.reviseTeacherCorrection(command);
      } else if (locked) {
        await work.client.requestTeacherCorrection(command);
      } else {
        await work.client.saveTeacherLogbook(command);
      }
      if (!canLoad) return;
      _saved = true;
      book.close(locked ? EntryStatus.requested : EntryStatus.saved);
    } catch (error) {
      if (canLoad) _status.value = responseIssue(error);
    } finally {
      if (current) _busy.value = false;
    }
  }
}

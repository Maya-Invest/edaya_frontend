import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';
import 'package:edaya_staff/features/subject_catalog/subject_service.dart';
import 'teaching_subject.dart';

enum TeachingNotice {
  stale,
  assessment,
  protected,
  failed,
  disabled,
  enabled,
  exported,
  emptyLogbook,
}

class ClassTeachingController extends ReadController<TeachingData>
    with LevitTimeMixin {
  ClassTeachingController(this.shell, this.classId)
    : super(shell.session, shell.work);
  final AppShellController shell;
  final String classId;
  Uri get uri => shell.router.address;
  @override
  bool get canLoad =>
      current &&
      classId.isNotEmpty &&
      shell.route.classId == classId &&
      uri.pathSegments.elementAtOrNull(2) == 'teaching' &&
      work.yearId != null &&
      ['ACADEMIC_PROGRAM_READ', 'CLASS_LOGBOOK_READ'].any(work.can);
  @override
  Future<TeachingData> read(LevitTaskContext task) async {
    final group = await ClassContext.load(work, classId);
    return (group: group, subjects: await ClassTeachingService(group).load());
  }

  String? get detailId => uri.pathSegments.elementAtOrNull(3);
  String? get tab => uri.pathSegments.elementAtOrNull(4);
  String? get modal => uri.queryParameters['modal'];
  TeachingSubject? get selected =>
      data?.subjects.where((s) => s.id == detailId).firstOrNull;
  bool get canEditSubject =>
      selected != null &&
      canManage(selected!) &&
      SubjectService(work, data!.group.grade).readable &&
      SubjectService(work, data!.group.grade).manage;
  void editSubject() {
    if (!canLoad || busy || !canEditSubject) return;
    shell.router.open(
      Uri(
        pathSegments: [
          '',
          'configuration',
          'structure',
          'subjects',
          selected!.subjectId,
          'progression',
        ],
        queryParameters: {
          'gradeLevel': data!.group.grade,
          'modal': 'edit-subject',
          'fromTeaching': uri.toString(),
        },
      ),
    );
  }

  void select(String? value) {
    if (!canLoad || busy || value != null && selected == null) return;
    cancelTimer('filter');
    _confirm.value = null;
    _notice.value = null;
    shell.router.open(
      Uri(
        pathSegments: [
          '',
          'classes',
          classId,
          'teaching',
          if (value != null) ...[detailId!, value],
        ],
        queryParameters: query.isEmpty ? null : {'q': query},
      ),
    );
  }

  void updateQuery(Map<String, String?> changes) {
    if (!canLoad || busy || selected == null) return;
    final values = Map<String, dynamic>.of(uri.queryParametersAll);
    for (final pair in changes.entries) {
      if (pair.value == null) {
        values.remove(pair.key);
      } else {
        values[pair.key] = pair.value;
      }
    }
    shell.router.open(
      values.isEmpty
          ? Uri(path: uri.path)
          : uri.replace(queryParameters: values),
    );
  }

  String get query => uri.queryParameters['q'] ?? '';
  late final search = own(TextEditingController(text: query));
  late final _term = own(LxVar(query, isSensitive: true));
  final _busy = LxVar(false);
  final _notice = LxVar<TeachingNotice?>(null);
  final _confirm = LxVar<String?>(null);
  TeachingNotice? get notice => _notice.value;
  bool get problem => const {
    TeachingNotice.stale,
    TeachingNotice.assessment,
    TeachingNotice.protected,
    TeachingNotice.failed,
    TeachingNotice.emptyLogbook,
  }.contains(notice);
  bool get busy => _busy.value;
  bool confirming(TeachingSubject item) => _confirm.value == item.id;
  bool get exportAllowed => data?.group.allows('CLASS_LOGBOOK_READ') == true;
  bool canManage(TeachingSubject item) =>
      canLoad &&
      data?.subjects.contains(item) == true &&
      data!.group.allows('ACADEMIC_PROGRAM_MANAGE', subject: item.subjectId);
  int get overall {
    final items = data?.subjects;
    return items == null || items.isEmpty
        ? 0
        : (items.fold<num>(0, (s, item) => s + item.percentage) / items.length)
              .round();
  }

  List<TeachingSubject> matches(String language) =>
      data!.subjects.where((s) => s.matches(_term.value, language)).toList()
        ..sort(
          (a, b) => catalogLabel(
            a.title,
            language,
          ).compareTo(catalogLabel(b.title, language)),
        );
  @override
  void onInit() {
    super.onInit();
    LxWorker.onChangeDistinct(
      lxComputed(() => (selected, modal), isSensitive: true),
      (pair) {
        if (pair.$1 == null || pair.$2 != 'edit-subject') return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (canLoad && selected == pair.$1 && modal == 'edit-subject') {
            editSubject();
          }
        });
      },
    );
    LxWorker.onChangeDistinct(lxComputed(() => query, isSensitive: true), (
      value,
    ) {
      if (search.text.trim() != value) {
        search.text = value;
        _term.value = value;
      }
    });
  }

  void type(String value) {
    _term.value = value;
    _confirm.value = null;
    debounce('filter', const Duration(milliseconds: 240), () => submit(value));
  }

  void submit(String value) {
    if (!canLoad || detailId != null) return;
    cancelTimer('filter');
    _term.value = value;
    final fields = Map<String, dynamic>.of(uri.queryParametersAll)..remove('q');
    if (value.trim().isNotEmpty) fields['q'] = value.trim();
    if (query != value.trim()) {
      shell.router.replaceQuery(
        fields.isEmpty
            ? Uri(path: uri.path)
            : uri.replace(queryParameters: fields),
      );
    }
  }

  void open(TeachingSubject item) {
    if (!canLoad || busy || data?.subjects.contains(item) != true) return;
    cancelTimer('filter');
    shell.router.open(
      Uri(
        pathSegments: [
          '',
          'classes',
          classId,
          'teaching',
          item.id,
          'progression',
        ],
        queryParameters: search.text.trim().isEmpty
            ? null
            : {'q': search.text.trim()},
      ),
    );
  }

  void cancel() {
    if (!busy) _confirm.value = null;
  }

  Future<void> toggle(TeachingSubject item) async {
    if (busy || !canManage(item)) return;
    _notice.value = null;
    if (item.offered && !confirming(item)) {
      _confirm.value = item.id;
      return;
    }
    _confirm.value = null;
    _busy.value = true;
    try {
      await work.client.setClassSubjectOffered({
        'classSubjectId': item.id,
        'isOffered': !item.offered,
        'expectedParticipationRevision': item.revision,
      });
      if (!canLoad) return;
      await refresh();
      if (canLoad) {
        _notice.value = item.offered
            ? TeachingNotice.disabled
            : TeachingNotice.enabled;
      }
    } catch (error) {
      if (!canLoad) return;
      final issue = switch (error) {
        ApiError(body: {'code': 'SUBJECT_PARTICIPATION_REVISION_CONFLICT'}) =>
          TeachingNotice.stale,
        ApiError(body: {'code': 'SUBJECT_OFFERING_FUTURE_ASSESSMENTS'}) =>
          TeachingNotice.assessment,
        ApiError(body: {'code': 'SUBJECT_OFFERING_PROTECTED_LESSONS'}) =>
          TeachingNotice.protected,
        _ => TeachingNotice.failed,
      };
      if (issue == TeachingNotice.stale) await refresh();
      if (canLoad) _notice.value = issue;
    } finally {
      if (current) _busy.value = false;
    }
  }

  String? _request;
  Future<void> export(String language) async {
    if (!canLoad || busy || !exportAllowed) return;
    _busy.value = true;
    _notice.value = null;
    try {
      await work.client.requestDocumentIssuance({
        'templateKey': 'logbook.v1',
        'classGroupId': classId,
        'sourceId': classId,
        'requestId': _request ??= newUuid(),
        'locale': language,
        'academicYearId': work.yearId,
      });
      if (!canLoad) return;
      _request = null;
      _notice.value = TeachingNotice.exported;
    } catch (error) {
      if (canLoad) {
        _notice.value = switch (error) {
          ApiError(body: {'code': 'DOCUMENT_SOURCE_MISSING'}) =>
            TeachingNotice.emptyLogbook,
          _ => TeachingNotice.failed,
        };
      }
    } finally {
      if (current) _busy.value = false;
    }
  }
}

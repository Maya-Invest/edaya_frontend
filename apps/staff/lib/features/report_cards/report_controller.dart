import 'dart:async';
import 'dart:convert';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/class_context.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_period.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_staff/features/students/profile/student_profile_controller.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'report.dart';

typedef ReportData = ({
  List<Json> cards,
  String student,
  Map<String, String> teachers,
  ClassContext? group,
});

class ReportController extends ReadController<ReportData> {
  ReportController(this.shell, {this.profile, this.classId, this.resultId})
    : super(shell.session, shell.work);
  final AppShellController shell;
  final StudentProfileController? profile;
  final String? classId, resultId;
  bool get detail => profile == null;
  Uri get uri => shell.router.address;
  List<Json> get periods => schoolPeriods(work);
  String? get period => schoolPeriod(work, uri)?['id'];
  Map<String, String> get params => uri.queryParameters;
  ReportSelection get selection =>
      ReportSelection(data!.cards, periods, params, period, detail: detail);
  Json? get card => data == null ? null : selection.visible;
  String? get studentId => profile?.id ?? card?['studentId'];
  String? get groupId => card?['classGroupId'] ?? profile?.data?['classId'];
  @override
  bool get canLoad =>
      work.yearId != null &&
      periods.isNotEmpty &&
      (detail
          ? work.can('REPORT_CARD_READ')
          : profile!.active &&
                profile!.currentTab == 'report-card' &&
                profile!.can('REPORT_CARD_READ'));
  bool get active =>
      current &&
      canLoad &&
      (!detail ||
          shell.route.classId == classId &&
              shell.route.id == resultId &&
              shell.route.milestone?.id == 'R012');
  bool permits(String key) =>
      active &&
      studentId != null &&
      (work.forStudent(key, studentId!, groupId) ||
          data?.group?.allows(key) == true);
  bool get canGenerate =>
      !detail &&
      !selection.ambiguous &&
      (selection.annual || selection.period != null) &&
      permits('REPORT_CARD_GENERATE') &&
      (selection.stored?['status'] != 'published' ||
          permits('REPORT_CARD_PUBLISH'));
  bool get canPublish =>
      card != null && permits('REPORT_CARD_PUBLISH') && publishable(card!);
  bool get canComment =>
      card?['status'] == 'draft' &&
      selection.stored?['status'] != 'published' &&
      card?['version'] is int &&
      permits('REPORT_CARD_COMMENT');
  bool get canIssue =>
      card?['status'] == 'published' && permits('REPORT_CARD_EXPORT');
  bool get corrections =>
      permits('GRADE_VALIDATE') &&
      WorkspaceNavigation.enabledLinks.contains(WorkspaceLink.corrections);
  String? get editor =>
      canComment &&
          const [
            'report-comments',
            'homeroom-comment',
          ].contains(params['modal'])
      ? params['modal']
      : null;
  final _busy = LxVar(false),
      _history = LxVar(false),
      _confirm = LxVar<String?>(null),
      _notice = LxVar<String?>(null);
  bool get busy => _busy.value;
  bool get history => _history.value;
  String? get confirmation => _confirm.value;
  String? get notice => _notice.value;
  void toggleHistory() => _history.value = !history;
  final _requests = <String, Json>{};
  @override
  void onInit() {
    super.onInit();
    own(shell.router.guardExit((_) async => !active || !busy));
    LxWorker.onChangeDistinct(
      lxComputed(
        () => (
          params['reportPeriod'],
          params['annualTarget'],
          params['reportVersion'],
          params['periodId'],
        ),
        isSensitive: true,
      ),
      (_) {
        if (!active) return;
        _notice.value = null;
        _confirm.value = null;
        _history.value = false;
        if (detail) unawaited(refresh());
      },
    );
  }

  @override
  Future<ReportData> read(LevitTaskContext task) async {
    final api = work.client;
    final ids = periods.map((v) => v['id']).toSet();
    final group = detail ? await ClassContext.load(work, classId!) : null;
    final chosen = params['periodId'];
    final records = detail
        ? [await api.results.get(resultId!)]
        : await api.results.listAll({
            'studentId': profile!.id,
            'periodId': {r'$in': ids.toList()},
          });
    final cards = <Json>[];
    for (final result in records) {
      if (result['academicYearId'] != work.yearId ||
          !ids.contains(result['periodId']) ||
          detail &&
              (result['id'] != resultId ||
                  result['classGroupId'] != classId ||
                  chosen != null && chosen != result['periodId']) ||
          !detail && result['studentId'] != profile!.id) {
        continue;
      }
      if (group?.allows('REPORT_CARD_READ') != true &&
          !work.forStudent(
            'REPORT_CARD_READ',
            result['studentId'],
            result['classGroupId'],
          )) {
        continue;
      }
      if (result['revisedDraft'] != null &&
          !sameReport(result, result['revisedDraft'])) {
        throw ApiError(404, null);
      }
      cards.add(result);
    }
    if (detail && cards.length != 1) throw ApiError(404, null);
    var student = '';
    if (detail) {
      try {
        final studentId = cards.single['studentId'];
        final row = await api.students.get(studentId);
        if (row['id'] == studentId && row['schoolId'] == work.schoolId) {
          student = name(row);
        }
      } on ApiError catch (e) {
        if (![403, 404].contains(e.status)) rethrow;
      }
    }
    final teachers = <String, String>{};
    if (active && detail && work.can('STAFF_READ')) {
      final offerings = {
        for (final card in cards)
          for (final row in sections(card))
            if (row['classSubjectId'] != null) row['classSubjectId'],
      };
      if (offerings.isNotEmpty) {
        try {
          final assignments = await api.teacherAssignments.listAll({
            'academicYearId': work.yearId,
            'status': 'active',
            'classSubjectId': {r'$in': offerings.toList()},
          });
          final pairs = assignments.where(
            (v) =>
                v['academicYearId'] == work.yearId &&
                v['status'] == 'active' &&
                v['kind'] == 'subject' &&
                offerings.contains(v['classSubjectId']),
          );
          if (pairs.isNotEmpty) {
            final people = await api.teachers.listAll({
              'schoolId': work.schoolId,
              'id': {r'$in': pairs.map((v) => v['teacherId']).toSet().toList()},
            });
            for (final offer in offerings) {
              final ids = pairs
                  .where((v) => v['classSubjectId'] == offer)
                  .map((v) => v['teacherId'])
                  .toSet();
              final names = people
                  .where(
                    (v) =>
                        v['schoolId'] == work.schoolId &&
                        v['isActive'] == true &&
                        ids.contains(v['id']),
                  )
                  .map(name)
                  .toSet();
              if (names.isNotEmpty) teachers[offer] = names.join(', ');
            }
          }
        } on ApiError catch (e) {
          if (![403, 404].contains(e.status)) rethrow;
        }
      }
    }
    return (cards: cards, student: student, teachers: teachers, group: group);
  }

  void back() {
    if (!active || busy) return;
    if (editor != null) {
      edit();
      return;
    }
    final query = {...uri.queryParametersAll}
      ..removeWhere((k, v) => k.startsWith('modal') || k == 'reportVersion');
    shell.router.open(
      Uri(
        pathSegments: ['', 'classes', classId!, 'report-cards'],
        queryParameters: query.isEmpty ? null : query,
      ),
    );
  }

  void reviewQueue() {
    if (active && !busy && corrections) {
      shell.router.openRelated(
        Uri(
          path: '/school/corrections',
          queryParameters: {'workflow': 'grades'},
        ),
      );
    }
  }

  void _change(Map<String, String?> changes) {
    if (!active || busy) return;
    final q = Map<String, dynamic>.of(uri.queryParametersAll);
    for (final e in changes.entries) {
      if (e.value == null) {
        q.remove(e.key);
      } else {
        q[e.key] = e.value;
      }
    }
    shell.router.open(uri.replace(queryParameters: q));
  }

  void select(String? id) {
    if (detail ||
        id == null ||
        id != 'annual' && !periods.any((p) => p['id'] == id)) {
      return;
    }
    _change({
      'reportPeriod': id,
      'annualTarget': null,
      'reportVersion': null,
      'modal': null,
      'modalTarget': null,
    });
  }

  void annualTarget(String? id) {
    if (selection.annualTargets.contains(id)) {
      _change({'annualTarget': id, 'reportVersion': null});
    }
  }

  void toggleVersion() {
    if (selection.stored?['revisedDraft'] != null) {
      _change({
        'reportVersion': selection.reviewing ? 'published' : 'draft',
        'modal': null,
        'modalTarget': null,
      });
    }
  }

  void edit([String? key, String? target]) {
    if (key != null && !canComment) return;
    _change({'modal': key, 'modalTarget': target});
  }

  bool allowed(String key) =>
      active &&
      data != null &&
      switch (key) {
        'generate' => canGenerate,
        'publish' => canPublish,
        'pdf' => canIssue,
        _ => false,
      };
  void prepare([String? key]) {
    if (!active || busy || key != null && !allowed(key)) return;
    if (key != null && selection.annual && !detail) {
      profile!.open('annual-report-card', target: selection.period);
      return;
    }
    _confirm.value = key;
    _notice.value = null;
  }

  Future<void> confirm(String locale) async {
    final key = confirmation;
    if (key == null || busy || !allowed(key)) return;
    final row = card, term = selection.period;
    if (term == null || studentId == null) return;
    final api = work.client;
    final identity = jsonEncode([
      key,
      term,
      studentId,
      row?['id'],
      row?['version'],
      locale,
    ]);
    final request = _requests.putIfAbsent(
      identity,
      () => switch (key) {
        'generate' => {
          'id': row?['id'] ?? newUuid(),
          'studentId': studentId,
          'periodId': term,
          'generatedAt': DateTime.now().toUtc().toIso8601String(),
        },
        'publish' => publishReview(row!),
        _ => {
          'requestId': newUuid(),
          'templateKey': selection.annual
              ? 'annual-report-card.v1'
              : 'report-card.v1',
          'sourceId': row!['id'],
          'studentId': studentId,
          'classGroupId': groupId,
          'academicYearId': work.yearId,
          'academicPeriodId': term,
          'locale': locale,
        },
      },
    );
    _busy.value = true;
    _notice.value = null;
    try {
      switch (key) {
        case 'generate':
          await api.generateReportCardResult(request);
        case 'publish':
          await api.publishReportCardResult(request);
        case 'pdf':
          final result = await api.requestDocumentIssuance(request);
          if (result['status'] == 'failed') throw const FormatException();
      }
      if (!active) return;
      _requests.remove(identity);
      _confirm.value = null;
      _notice.value = key == 'pdf' ? 'issued' : 'saved';
      if (key != 'pdf') await refresh();
    } catch (e) {
      if (active) {
        final conflict = e is ApiError && e.status == 409;
        _notice.value = conflict ? 'stale' : 'failed';
        if (conflict) _confirm.value = null;
      }
    } finally {
      if (current) _busy.value = false;
    }
  }
}

class ReportCommentsController extends LevitController {
  ReportCommentsController(this.owner);
  final ReportController owner;
  late final row = owner.card!;
  late final homeroom = owner.editor == 'homeroom-comment';
  late final target = owner.params['modalTarget'];
  late final labels = <String, String>{};
  final inputs = <String, TextEditingController>{};
  final _original = <String, String>{};
  final _saving = LxVar(false),
      _issue = LxVar<String?>(null),
      _dirty = LxVar(false);
  final _requests = <String, String>{};
  bool get busy => _saving.value;
  bool get dirty => _dirty.value;
  String? get issue => _issue.value;
  bool get active =>
      !isClosed &&
      owner.active &&
      owner.data != null &&
      owner.card == row &&
      owner.canComment;
  void change(String _) => _dirty.value = inputs.entries.any(
    (e) => e.value.text.trim() != _original[e.key],
  );
  @override
  void onInit() {
    super.onInit();
    if (homeroom) {
      _original['home'] = row['teacherComment'] ?? '';
    } else {
      for (final item in sections(row)) {
        final id = item['sectionId'];
        if (id == null || target != null && id != target) continue;
        labels[id] = item['name'] ?? id;
        _original[id] = item['comment'] ?? '';
      }
    }
    for (final e in _original.entries) {
      inputs[e.key] = own(TextEditingController(text: e.value));
    }
    final router = owner.shell.router;
    own(
      router.guardExit((_) async {
        if (!active) return true;
        if (busy) return false;
        if (!dirty) return true;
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

  void cancel() {
    if (!busy) owner.edit();
  }

  Future<void> save() async {
    if (!active || busy || !dirty || issue == 'stale') return;
    final api = owner.work.client;
    final Json data = {
      'id': row['id'],
      'expectedVersion': row['version'],
      if (homeroom)
        'teacherComment': inputs['home']!.text.trim()
      else
        'sections': [
          for (final e in inputs.entries)
            if (e.value.text.trim() != _original[e.key])
              {
                'sectionId': e.key,
                'comment': e.value.text.trim().isEmpty
                    ? null
                    : e.value.text.trim(),
              },
        ],
    };
    data['requestId'] = _requests.putIfAbsent(jsonEncode(data), newUuid);
    _saving.value = true;
    _issue.value = null;
    try {
      if (homeroom) {
        await api.writeHomeroomReportComment(data);
      } else {
        await api.writeReportCardSectionComments(data);
      }
      if (!active) return;
      _saving.value = false;
      _dirty.value = false;
      owner.edit();
      unawaited(owner.refresh());
    } catch (e) {
      if (active) {
        _issue.value = e is ApiError && e.status == 409 ? 'stale' : 'failed';
      }
    } finally {
      if (!isClosed) _saving.value = false;
    }
  }
}

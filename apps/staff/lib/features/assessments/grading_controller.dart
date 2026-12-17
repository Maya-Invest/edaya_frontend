import 'dart:async';
import 'dart:convert';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'assessment_detail_controller.dart';
import 'assessments_controller.dart';
import 'marks_review.dart';

class GradingController extends ReadController<MarksReview> {
  GradingController(this.detail) : super(detail.page.session, detail.page.work);
  final AssessmentDetailController detail;
  AssessmentsController get page => detail.page;
  @override
  bool get canLoad => detail.active && detail.tab == 'grading';
  bool get active => current && canLoad;
  @override
  Future<MarksReview> read(LevitTaskContext task) =>
      review(abortTrigger: task.cancelled);

  Future<MarksReview> review({Future<void>? abortTrigger}) async {
    final value = MarksReview(
      await work.client.getAssessmentMarksReview({
        'assessmentId': detail.item.id,
      }, abortTrigger: abortTrigger),
    );
    if (value.id != detail.item.id ||
        value.assessment['classGroupId'] != page.group ||
        value.assessment['periodId'] != page.period?['id'] ||
        value.assessment['classSubjectId'] !=
            detail.item.row['classSubjectId']) {
      throw ApiError(404, null);
    }
    return value;
  }

  String? get mode => page.modal;
  String? get target => page.target;
  bool get enter => active && detail.grade;
  bool get taskValid =>
      page.task &&
      target == detail.item.id &&
      ['entry', 'correction'].contains(page.panel) &&
      !page.uri.queryParameters.containsKey('taskStep');
  bool get correcting =>
      mode == 'correct-mark' ||
      mode == 'request-correction' ||
      taskValid && page.panel == 'correction';
  List<Json> get editable {
    final r = data;
    if (!enter || r == null || page.task && !taskValid) return [];
    return r.students.where((s) {
      final String id = s['id'];
      if (correcting) {
        if (!r.correctable(id)) return false;
        return taskValid ||
            mode == 'request-correction' && target == null ||
            target == r.result(id)?['id'];
      }
      return mode == 'grade-entry' &&
          (taskValid || target == id) &&
          r.editable(id);
    }).toList();
  }

  bool decision(String key, Json row) =>
      active &&
      row['allowedActions']?[key] == true &&
      (key == 'withdraw' ? enter : page.validate);
  String studentName(String id) {
    final student = data?.students.where((v) => v['id'] == id).firstOrNull;
    return student == null ? id : name(student);
  }

  void action(String key, {String? id, String? panel}) =>
      page.action(key, target: id, panel: panel);
  void dismiss() => page.action(null);
  void changed() {
    if (!active) return;
    dismiss();
    unawaited(page.refresh());
  }
}

typedef GradeFields = ({
  TextEditingController score,
  TextEditingController notes,
  FocusNode focus,
});

class GradeEntryController extends LevitController {
  GradeEntryController(this.owner, this.confirm);
  final GradingController owner;
  final Future<bool> Function(BuildContext) confirm;
  late final String mode = owner.mode!;
  late final target = owner.target;
  late final _captured = own(LxVar(owner.data!, isSensitive: true));
  MarksReview get review => _captured.value;
  final _busy = LxVar(false), _frozen = LxVar(false);
  final _issue = LxVar<String?>(null);
  final _saved = LxVar(<String>{}, isSensitive: true);
  final _value = LxMap<String, GradeDraft>(isSensitive: true);
  final _notes = LxMap<String, String>(isSensitive: true);
  final _reason = LxVar('', isSensitive: true);
  final _requests = <String, String>{};
  late final reason = own(TextEditingController());
  final _baseline = <String, GradeDraft>{};
  final _priorNotes = <String, String>{};
  final _inputs = <String, GradeFields>{};
  late final roster = owner.editable;
  bool get correcting => owner.correcting;
  bool get active =>
      !isClosed && owner.active && mode == owner.mode && target == owner.target;
  bool get busy => _busy.value;
  bool get halted => _frozen.value;
  String? get issue => _issue.value;
  int get saved => _saved.value.length;
  bool get reasonNeeded => correcting || mode == 'reject-correction';
  bool get entry =>
      mode == 'grade-entry' ||
      mode == 'correct-mark' ||
      mode == 'request-correction';
  Json? get decision => review.correction(target);
  bool get available {
    if (!active) return false;
    if (entry) return roster.isNotEmpty && owner.enter;
    if (mode == 'submit-marks') {
      return owner.enter && review.draft && review.allowed('submit');
    }
    final item = decision;
    return item != null &&
        const [
          'withdraw-correction',
          'approve-correction',
          'reject-correction',
        ].contains(mode) &&
        owner.decision(mode.split('-').first, item);
  }

  GradeFields fields(String id) => _inputs[id]!;
  GradeDraft draft(String id) => _value[id] ?? _baseline[id]!;
  String note(String id) => _notes[id] ?? _priorNotes[id]!;
  void change(String id, {String? score, String? designation}) {
    if (busy || halted) return;
    final previous = draft(id);
    _value[id] = (
      score: score ?? previous.score,
      designation: designation ?? previous.designation,
    );
    _issue.value = null;
  }

  void comment(String id, String text) => _notes[id] = text;
  void explain(String text) => _reason.value = text;
  bool changed(String id) =>
      draft(id) != _baseline[id] || correcting && note(id) != _priorNotes[id];
  late final progress = lxComputed(
    () => (
      saved: saved,
      pending: [
        for (final row in roster)
          if (changed(row['id'])) row['id'] as String,
      ],
    ),
    isSensitive: true,
  );
  List<String> get pending => progress.value.pending;
  bool _done = false;
  bool get dirty =>
      !_done && (pending.isNotEmpty || _reason.value.trim().isNotEmpty);
  bool valid(String id) => review.values(draft(id)) != null;
  bool get ready =>
      available &&
      !busy &&
      !halted &&
      (!entry || pending.isNotEmpty && pending.every(valid)) &&
      (!reasonNeeded || _reason.value.trim().isNotEmpty);
  void next(String id) {
    final offset = roster.indexWhere((r) => r['id'] == id);
    for (final r in roster.skip(offset + 1)) {
      if (draft(r['id']).designation == 'scored') {
        fields(r['id']).focus.requestFocus();
        return;
      }
    }
    fields(id).focus.unfocus();
  }

  @override
  void onInit() {
    super.onInit();
    for (final row in roster) {
      final String id = row['id'];
      final result = review.result(id);
      final value = gradeDraft(result);
      _baseline[id] = value;
      _priorNotes[id] = result?['notes'] ?? '';
      _inputs[id] = (
        score: own(TextEditingController(text: value.score)),
        notes: own(TextEditingController(text: _priorNotes[id])),
        focus: own(FocusNode()),
      );
    }
    own(
      owner.page.shell.router.guardExit((next) async {
        if (!active) return true;
        if (busy) return false;
        if (!dirty) return true;
        final ctx = owner
            .page
            .shell
            .router
            .router
            .routerDelegate
            .navigatorKey
            .currentState
            ?.overlay
            ?.context;
        return ctx != null && await confirm(ctx) && active && !busy;
      }),
    );
  }

  void dismiss() {
    if (!busy) owner.dismiss();
  }

  Json _command(Json input) {
    final key = jsonEncode([mode, input]);
    return {...input, 'requestId': _requests.putIfAbsent(key, newUuid)};
  }

  ({MarksReview before, Json result})? _verification;
  void _stop(String issue) {
    _issue.value = issue;
    _frozen.value = true;
  }

  Future<void> verify() async {
    if (_verification == null || !active || busy) return;
    _busy.value = true;
    try {
      if (await _check() && pending.isEmpty) _finish();
    } finally {
      if (!isClosed) _busy.value = false;
    }
  }

  Future<bool> _check() async {
    final confirmed = _verification!;
    try {
      final next = await owner.review();
      if (!active) return false;
      _verification = null;
      if (!next.follows(confirmed.before, confirmed.result)) {
        _stop('stale');
        return false;
      }
      _captured.value = next;
      _issue.value = null;
      _frozen.value = false;
      return true;
    } catch (_) {
      if (active) _stop('verify');
      return false;
    }
  }

  Future<bool> _record() async {
    for (final id in pending) {
      if (!active || !owner.enter || !review.editable(id)) return false;
      final value = draft(id);
      final result = await owner.work.client.recordAssessmentResult(
        _command(review.payload(id, value)),
      );
      if (!active) return false;
      Levit.batch(() {
        _baseline[id] = value;
        _value.remove(id);
        _saved.value = {..._saved.value, id};
      });
      _verification = (before: review, result: result);
      if (!await _check()) return false;
    }
    return true;
  }

  Future<void> _decision() async {
    final api = owner.work.client;
    final reason = _reason.value.trim();
    if (correcting) {
      await api.requestAssessmentMarksCorrection(
        _command({
          ...review.revisions,
          'reason': reason,
          'changes': [
            for (final id in pending)
              {
                'resultId': review.result(id)!['id'],
                'proposed': {
                  ...review.values(draft(id))!,
                  'notes': note(id).trim().isEmpty ? null : note(id).trim(),
                },
              },
          ],
        }),
      );
    } else if (mode == 'submit-marks') {
      await api.submitAssessmentMarks(_command(review.revisions));
    } else {
      final body = _command({
        'correctionId': decision!['id'],
        'expectedVersion': decision!['version'],
        if (reasonNeeded) 'reason': reason,
      });
      switch (mode) {
        case 'approve-correction':
          await api.approveAssessmentMarksCorrection(body);
        case 'reject-correction':
          await api.rejectAssessmentMarksCorrection(body);
        case 'withdraw-correction':
          await api.withdrawAssessmentMarksCorrection(body);
        default:
          throw StateError('Invalid review action');
      }
    }
  }

  void _finish() {
    if (!active) return;
    _done = true;
    _busy.value = false;
    owner.changed();
  }

  Future<void> save() async {
    if (!ready) return;
    _busy.value = true;
    _issue.value = null;
    try {
      if (entry && !correcting) {
        if (!await _record()) return;
      } else {
        await _decision();
      }
      _finish();
    } catch (e) {
      if (!active) return;
      if (e is ApiError && e.status == 409) {
        _stop('stale');
      } else {
        _issue.value = e is ApiError && e.status == 403 ? 'denied' : 'save';
      }
    } finally {
      if (!isClosed) _busy.value = false;
    }
  }
}

import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'campaign_detail_controller.dart';

String targetName(Json target) => [
  'className',
  'subjectName',
  'teacherName',
].map((k) => target['${k}Snapshot'] ?? target[k]).join(' · ');

abstract class ReviewController extends ReadController<Json> {
  ReviewController(this.detail) : super(detail.session, detail.work);
  final CampaignDetailController detail;
  final _selected = LxVar<String?>(null, isSensitive: true);
  String? get selected => _selected.value;
  void select(String v) => _selected.value = v;
  @override
  bool get canLoad => detail.active;
}

class AudienceController extends ReviewController {
  AudienceController(super.detail);
  @override
  Future<Json> read(LevitTaskContext task) =>
      work.client.previewFamilyFeedbackAudience({
        'campaignId': detail.id,
      }, abortTrigger: task.cancelled);
}

class ResultsController extends ReviewController {
  ResultsController(super.detail);
  @override
  bool get canLoad =>
      super.canLoad &&
      const {
        'closed',
        'published',
        'archived',
      }.contains(detail.data?['status']);
  @override
  Future<Json> read(LevitTaskContext task) async {
    final result = await work.client.getFamilyFeedbackAggregateReview({
      'campaignId': detail.id,
    }, abortTrigger: task.cancelled);
    if (result['campaignId'] != detail.id) {
      throw const FormatException('Wrong campaign');
    }
    return result;
  }

  List<Json> get targets => rows(data?['targets'] ?? []);
  bool get filtering => selected?.isNotEmpty == true;
  bool get hasSuppression => visible.any(
    (target) =>
        target['overallSuppressed'] != false ||
        rows(target['questions'] ?? []).any((q) => !shown(target, q)),
  );
  List<Json> get visible => targets
      .where(
        (v) => selected == null || selected == '' || v['targetId'] == selected,
      )
      .toList();
  bool shown(Json target, Json q) =>
      target['overallSuppressed'] == false && q['suppressed'] == false;
  bool themes(Json target) =>
      data?['allowComment'] == true &&
      target['overallSuppressed'] == false &&
      target['themes'] != null;
}

class ModerationController extends ReviewController {
  ModerationController(super.detail);
  @override
  String? get selected => detail.target;
  Json? get target =>
      detail.permitted.where((v) => v['id'] == selected).firstOrNull;
  String? get blocked {
    if (detail.data?['allowComment'] != true) return 'disabled';
    if (!detail.moderator) return 'denied';
    if (detail.data?['answersPurgedAt'] != null) return 'purged';
    if (target == null) return 'empty';
    return null;
  }

  @override
  bool get canLoad => super.canLoad && blocked == null;
  @override
  void select(String v) {
    if (!detail.permitted.any((t) => t['id'] == v) || selected == v) return;
    detail.targetChanged(v);
    unawaited(refresh());
  }

  @override
  Future<Json> read(LevitTaskContext task) =>
      work.client.listFamilyFeedbackComments({
        'campaignId': detail.id,
        'targetId': selected,
      }, abortTrigger: task.cancelled);
}

class ThemeController extends LevitController {
  ThemeController(this.detail, this.confirm);
  final CampaignDetailController detail;
  final Future<bool> Function(BuildContext) confirm;
  final _busy = LxVar(false), _failed = LxVar(false);
  final _id = LxVar<String?>(null, isSensitive: true);
  final _drafts = LxVar(<String, String>{}, isSensitive: true);
  String get id => _id.value ?? detail.target!;
  String get draft =>
      _drafts.value[id] ??
      detail.permitted.firstWhere((t) => t['id'] == id)['themeDraft'] ??
      '';
  late final field = own(TextEditingController(text: draft));
  bool get busy => _busy.value;
  bool get failed => _failed.value;
  bool get active =>
      !isClosed &&
      detail.active &&
      detail.modal == 'theme' &&
      detail.blocker('theme') == null;
  bool get ready => active && !busy && draft.trim().isNotEmpty;
  void select(String v) {
    if (busy || !active || !detail.permitted.any((t) => t['id'] == v)) return;
    _id.value = v;
    field.text = draft;
    _failed.value = false;
  }

  void change(String text) => _drafts.value = {..._drafts.value, id: text};
  @override
  void onInit() {
    super.onInit();
    own(
      detail.page.shell.router.guardExit((next) async {
        if (!active) return true;
        if (busy) return false;
        if (_drafts.value.isEmpty) return true;
        final ctx = detail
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

  Future<void> save() async {
    if (!ready) return;
    _busy.value = true;
    _failed.value = false;
    try {
      await detail.work.client.saveFamilyFeedbackThemeDraft({
        'requestId': newUuid(),
        'campaignId': detail.id,
        'targetId': id,
        'themeDraft': draft.trim(),
      });
      if (!active) return;
      _busy.value = false;
      _drafts.value = {};
      await detail.changed();
    } catch (_) {
      if (active) _failed.value = true;
    } finally {
      if (!isClosed) _busy.value = false;
    }
  }
}

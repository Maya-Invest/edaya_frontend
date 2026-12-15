import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'campaigns_controller.dart';

const _stages = {
  'edit': {'draft', 'scheduled'},
  'schedule': {'draft'},
  'open': {'draft', 'scheduled'},
  'close': {'open'},
  'cancel': {'draft', 'scheduled', 'open'},
  'publish': {'closed'},
  'theme': {'closed'},
  'archive': {'published', 'cancelled'},
};
String? campaignBlocker(Json campaign, String action, DateTime now) {
  if (_stages[action]?.contains(campaign['status']) != true) return 'lifecycle';
  if ((action == 'theme' || action == 'publish') &&
      campaign['answersPurgedAt'] != null) {
    return 'purged';
  }
  if (action == 'theme' && campaign['allowComment'] != true) return 'disabled';
  if (action != 'open' && action != 'schedule') return null;
  if ((campaign['classCount'] ?? 0) == 0 &&
      (campaign['classGroupIds'] as List? ?? []).isEmpty) {
    return 'classes';
  }
  final start = campaign['opensAt'], end = campaign['closesAt'];
  if (action == 'schedule' && (start == null || end == null)) return 'dates';
  final a = DateTime.tryParse(start ?? ''), b = DateTime.tryParse(end ?? '');
  if (start != null && a == null ||
      end != null && b == null ||
      a != null && b != null && !b.isAfter(a)) {
    return 'invalid';
  }
  if (b != null && !b.isAfter(now)) return 'elapsed';
  return null;
}

class CampaignDetailController extends ReadController<Json> {
  CampaignDetailController(this.page, this.shellData, this.id)
    : super(page.session, page.work);
  final CampaignsController page;
  final ShellDataController shellData;
  final String id;
  @override
  bool get canLoad => page.active && page.selected == id;
  bool get active => current && canLoad;
  String get tab => page.uri.pathSegments.last;
  String? get modal => page.modal;
  bool get moderator => work.can('FAMILY_FEEDBACK_MODERATE');
  List<Json> get targets => rows(data?['targets'] ?? []);
  List<Json> get permitted =>
      targets.where((v) => v['canModerate'] == true).toList();
  List<String> get tabs => [
    'setup',
    'audience',
    if (tab == 'moderation' || data?['allowComment'] == true && moderator)
      'moderation',
    'results',
  ];
  bool authorized(String action) => switch (action) {
    'publish' => work.can('FAMILY_FEEDBACK_PUBLISH'),
    'theme' => moderator && permitted.isNotEmpty,
    _ => page.manage,
  };
  List<String> get actions => [
    for (final key in _stages.keys)
      if (_stages[key]!.contains(data?['status']) && authorized(key)) key,
  ];
  String? get primaryAction =>
      actions.where(const {'open', 'publish', 'close'}.contains).firstOrNull;
  String? blocker(String key) => !active || data == null || !authorized(key)
      ? 'denied'
      : campaignBlocker(data!, key, DateTime.now());
  String? get guidance => actions.map(blocker).whereType<String>().firstOrNull;
  Json? get template => data?['templateSnapshot'] ?? data?['template'];
  List<Json> get questions =>
      [...rows(template?['questions'] ?? [])]
        ..sort((a, b) => a['order'].compareTo(b['order']));
  String? get period =>
      work.periods
          .where((p) => p['id'] == data?['academicPeriodId'])
          .firstOrNull?['name'] ??
      data?['academicPeriodId'];
  List<String> get dateKeys {
    final item = data!;
    bool different(String plan, String actual) {
      if (item[actual] == null) return true;
      final a = DateTime.tryParse(item[plan] ?? '');
      final b = DateTime.tryParse(item[actual] ?? '');
      return a == null ||
          b == null ||
          a.millisecondsSinceEpoch ~/ 60000 !=
              b.millisecondsSinceEpoch ~/ 60000;
    }

    return [
      if (different('opensAt', 'openedAt')) 'opensAt',
      if (different('closesAt', 'closedAt')) 'closesAt',
      'openedAt',
      'closedAt',
      'publishedAt',
      'cancelledAt',
      'archivedAt',
    ].where((k) => item[k] != null).toList();
  }

  List<String> get groups {
    final names = {
      ...shellData.classNames,
      for (final t in targets) t['classGroupId']: t['classNameSnapshot'],
    };
    return [for (final id in data?['classGroupIds'] ?? []) names[id] ?? id];
  }

  final _target = LxVar<String?>(null, isSensitive: true);
  String? get target =>
      permitted.where((t) => t['id'] == _target.value).firstOrNull?['id'] ??
      permitted.firstOrNull?['id'];
  void targetChanged(String v) {
    if (permitted.any((t) => t['id'] == v)) _target.value = v;
  }

  final _busy = LxVar(false);
  final _error = LxVar<String?>(null);
  bool get busy => _busy.value;
  String? get error => _error.value;
  void select(String tab) {
    if (active && !busy && tabs.contains(tab)) page.open(id: id, tab: tab);
  }

  void action([String? key]) {
    if (!active || busy || key != null && blocker(key) != null) return;
    _error.value = null;
    page.action(key);
  }

  @override
  Future<Json> read(LevitTaskContext task) async {
    final row = await work.client.getFamilyFeedbackCampaign({
      'id': id,
    }, abortTrigger: task.cancelled);
    if (row['id'] != id || row['academicYearId'] != work.yearId) {
      throw const FormatException('Different campaign');
    }
    return row;
  }

  Future<void> changed() async {
    if (!current) return;
    unawaited(page.refresh());
    if (!active) return;
    page.action();
    await refresh();
  }

  Future<void> confirm(String key) async {
    if (modal != key || busy || blocker(key) != null) return;
    final api = work.client;
    final command = switch (key) {
      'schedule' => api.scheduleFamilyFeedbackCampaign,
      'open' => api.openFamilyFeedbackCampaign,
      'close' => api.closeFamilyFeedbackCampaign,
      'cancel' => api.cancelFamilyFeedbackCampaign,
      'publish' => api.publishFamilyFeedbackCampaign,
      'archive' => api.archiveFamilyFeedbackCampaign,
      _ => null,
    };
    if (command == null) return;
    _busy.value = true;
    _error.value = null;
    try {
      await command({'id': id, 'requestId': newUuid()});
      await changed();
    } catch (e) {
      if (active) {
        _error.value = e is ApiError && e.status == 403 ? 'denied' : 'save';
      }
    } finally {
      if (current) _busy.value = false;
    }
  }
}

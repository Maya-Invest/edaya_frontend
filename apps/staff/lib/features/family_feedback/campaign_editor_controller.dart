import 'dart:async';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_today.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';
import 'campaigns_controller.dart';
import 'campaign_detail_controller.dart';

String localTime(DateTime d) =>
    d.toLocal().toIso8601String().substring(0, 16).replaceFirst('T', ' ');
DateTime? parseTime(String raw) {
  final text = raw.trim();
  final d = DateTime.tryParse(text);
  return d != null && localTime(d) == text ? d : null;
}

class CampaignEditorController extends ReadController<Json>
    with LevitTimeMixin {
  CampaignEditorController(this.page, this.detail, this.confirm)
    : super(page.session, page.work);
  final CampaignsController page;
  final CampaignDetailController? detail;
  final Future<bool> Function(BuildContext) confirm;
  late final Json? initial = detail?.data;
  late final String id = initial?['id'] ?? newUuid();
  @override
  bool get canLoad =>
      page.active &&
      page.manage &&
      (detail == null
          ? page.modal == 'create'
          : page.modal == 'edit' && detail!.blocker('edit') == null);
  late final title = own(TextEditingController(text: initial?['title']));
  late final _name = own(LxVar(title.text, isSensitive: true));
  late final _template = own(LxVar<String?>(initial?['templateId']));
  late final _classes = own(
    LxVar(<String>{
      ...?initial?['classGroupIds']?.cast<String>(),
    }, isSensitive: true),
  );
  late final _period = own(
    LxVar<String?>(
      initial == null ? defaultPeriod : initial?['academicPeriodId'],
    ),
  );
  final _error = LxVar<String?>(null);
  final _busy = LxVar(false), _failed = LxVar(false);
  final _preview = LxVar<Json?>(null, isSensitive: true);
  final _time = LxVar(<String, String>{});
  bool _dirty = false;
  int _revision = 0;
  String? get error => _error.value;
  bool get busy => _busy.value;
  Json? get preview => _preview.value;
  bool get failed => _failed.value;
  List<Json> get options => rows(data?['templates'] ?? []);
  List<Json> get classes => rows(data?['classGroups'] ?? []);
  Set<String> get chosen => Set.unmodifiable(_classes.value);
  String? get template => _template.value;
  String? get period => _period.value;
  List<Json> get periods =>
      work.periods..sort((a, b) => a['startDate'].compareTo(b['startDate']));
  String? get defaultPeriod {
    final now = schoolToday(work);
    return (periods
            .where(
              (v) =>
                  v['startDate'].toString().split('T').first.compareTo(now) <=
                      0 &&
                  v['endDate'].toString().split('T').first.compareTo(now) >= 0,
            )
            .firstOrNull ??
        periods.lastOrNull)?['id'];
  }

  String _initialTime(String key) {
    final d = DateTime.tryParse(initial?[key] ?? '');
    return d == null ? '' : localTime(d);
  }

  late final dates = {
    for (final k in ['opensAt', 'closesAt'])
      k: own(TextEditingController(text: _initialTime(k))),
  };
  String value(String key) => _time.value[key] ?? _initialTime(key);
  String? _date(String key) => value(key) == _initialTime(key)
      ? (initial?[key])
      : parseTime(value(key))?.toUtc().toIso8601String();
  String? get validation {
    for (final key in dates.keys) {
      if (value(key).trim().isNotEmpty && parseTime(value(key)) == null) {
        return 'format';
      }
    }
    final a = DateTime.tryParse(_date('opensAt') ?? ''),
        b = DateTime.tryParse(_date('closesAt') ?? '');
    if (a != null && b != null && !b.isAfter(a)) return 'invalid';
    if (initial?['status'] == 'scheduled' && (a == null || b == null)) {
      return 'dates';
    }
    return null;
  }

  bool get all =>
      classes.isNotEmpty && classes.every((v) => chosen.contains(v['id']));
  bool get ready =>
      !busy &&
      canLoad &&
      data != null &&
      _name.value.trim().isNotEmpty &&
      _name.value.runes.length <= 160 &&
      template != null &&
      chosen.isNotEmpty &&
      validation == null;
  void name(String v) {
    _dirty = true;
    _name.value = v;
  }

  void date(String key, String v) {
    _dirty = true;
    _time.value = {..._time.value, key: v};
  }

  void pick(String key, DateTime d) {
    if (!current || busy) return;
    dates[key]!.text = localTime(d);
    date(key, dates[key]!.text);
  }

  void changePeriod(String v) {
    _period.value = v.isEmpty ? null : v;
    _update();
  }

  void chooseTemplate(String v) {
    _template.value = v;
    _update();
  }

  void toggle(String id) {
    final ids = {...chosen};
    if (!ids.remove(id)) ids.add(id);
    _classes.value = ids;
    _update();
  }

  void toggleAll() {
    _classes.value = all
        ? {}
        : {for (final row in classes) row['id'] as String};
    _update();
  }

  void _update() {
    _dirty = true;
    _error.value = null;
    project();
  }

  void project() {
    final rev = ++_revision;
    _preview.value = null;
    _failed.value = false;
    if (chosen.isEmpty || template == null) return;
    debounce('audience', const Duration(milliseconds: 180), () async {
      if (!current || rev != _revision || !canLoad) return;
      try {
        final p = await work.client.previewFamilyFeedbackAudience({
          if (initial == null)
            'academicYearId': work.yearId
          else
            'campaignId': id,
          'templateId': template,
          'classGroupIds': chosen.toList(),
          'academicPeriodId': ?period,
        });
        if (current && rev == _revision) _preview.value = p;
      } catch (_) {
        if (current && rev == _revision) _failed.value = true;
      }
    });
  }

  @override
  void onInit() {
    super.onInit();
    own(
      page.shell.router.guardExit((next) async {
        if (!current || !canLoad) return true;
        if (busy) return false;
        if (!_dirty ||
            next.path == page.uri.path &&
                next.queryParameters['modal'] == page.modal) {
          return true;
        }
        final ctx = page
            .shell
            .router
            .router
            .routerDelegate
            .navigatorKey
            .currentState
            ?.overlay
            ?.context;
        return ctx != null && await confirm(ctx) && current && !busy;
      }),
    );
  }

  @override
  Future<Json> read(LevitTaskContext task) async {
    final response = await work.client.getStaffFeedbackOptions({
      'academicYearId': work.yearId,
    }, abortTrigger: task.cancelled);
    if (!current) return response;
    final templates = rows(response['templates']);
    _template.value ??=
        (templates.where((e) => e['isDefault'] == true).firstOrNull ??
        templates.firstOrNull)?['id'];
    project();
    return response;
  }

  void cancel() {
    if (!busy) page.action();
  }

  void templates() {
    if (!busy) {
      page.shell.router.openRelated(WorkspaceLink.feedbackTemplates.uri());
    }
  }

  Future<void> save() async {
    if (!ready) return;
    _busy.value = true;
    _error.value = null;
    try {
      final body = {
        'requestId': newUuid(),
        'id': id,
        'title': _name.value.trim(),
        'templateId': template,
        'classGroupIds': chosen.toList(),
        if (initial == null) 'academicYearId': work.yearId,
        if (initial != null || period != null) 'academicPeriodId': period,
        for (final key in dates.keys)
          if (initial != null || _date(key) != null) key: _date(key),
      };
      if (initial == null) {
        await work.client.createFamilyFeedbackCampaign(body);
      } else {
        await work.client.updateFamilyFeedbackCampaign(body);
      }
      if (!current || !canLoad) return;
      _dirty = false;
      _busy.value = false;
      if (detail == null) {
        unawaited(page.refresh());
        page.open(id: id);
      } else {
        await detail!.changed();
      }
    } catch (e) {
      if (current) {
        _error.value = e is ApiError && e.status == 403 ? 'denied' : 'save';
      }
    } finally {
      if (current) _busy.value = false;
    }
  }
}

import 'package:edaya_api_client/edaya_api_client.dart';
import 'dart:async';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';
import 'package:edaya_staff/services/settings_controller.dart';
import 'package:edaya_staff/services/csv.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';

const feedbackStates = [
  'all',
  'draft',
  'scheduled',
  'open',
  'closed',
  'cancelled',
  'published',
  'archived',
];
typedef CampaignHistory = ({List<Json> items, int total, String? cursor});
String progress(Json item) =>
    '${item['completedSlotCount']}/${item['eligibleSlotCount']}';

class CampaignsController extends ReadController<CampaignHistory>
    with LevitTimeMixin {
  CampaignsController(this.shell, this.settings)
    : super(shell.session, shell.work);
  final AppShellController shell;
  final SettingsController settings;
  Uri get uri => shell.router.address;
  String? get selected => uri.pathSegments.elementAtOrNull(2);
  String? get modal => uri.queryParameters['modal'];
  bool get manage => work.can('FAMILY_FEEDBACK_CAMPAIGN_MANAGE');
  bool get active =>
      current &&
      canLoad &&
      shell.route.milestone?.link == WorkspaceLink.familyFeedback;
  @override
  bool get canLoad =>
      work.yearId != null && WorkspaceLink.familyFeedback.allows(work.can);
  String get status => feedbackStates.contains(uri.queryParameters['status'])
      ? uri.queryParameters['status']!
      : 'all';
  String get term => (uri.queryParameters['q'] ?? '').trim();
  bool get filtered => term.isNotEmpty || status != 'all';
  Json get params => {
    'academicYearId': work.yearId,
    'lang': settings.language,
    if (term.isNotEmpty) 'q': term,
    if (status != 'all') 'status': status,
  };
  late final search = own(TextEditingController(text: term));
  final _more = LxVar(false), _export = LxVar(false);
  final _issue = LxVar<String?>(null);
  bool get more => _more.value;
  bool get exporting => _export.value;
  String? get issue => _issue.value;
  int _generation = 0;
  @override
  void onInit() {
    super.onInit();
    LxWorker.onChangeDistinct(
      lxComputed(() => (term, status, settings.language), isSensitive: true),
      (_) {
        if (!active) return;
        cancelTimer('search');
        if (search.text != term) {
          search.value = TextEditingValue(
            text: term,
            selection: TextSelection.collapsed(offset: term.length),
          );
        }
        unawaited(refresh());
      },
    );
  }

  void type(String value) =>
      debounce('search', const Duration(milliseconds: 250), () => apply());
  void apply({String? state, bool clear = false}) {
    cancelTimer('search');
    if (!active || selected != null || modal != null) return;
    if (clear) search.clear();
    final query = Map<String, dynamic>.of(uri.queryParametersAll)
      ..remove('q')
      ..remove('status');
    if (search.text.trim().isNotEmpty) query['q'] = search.text.trim();
    if (!clear && (state ?? status) != 'all') query['status'] = state ?? status;
    shell.router.replaceQuery(uri.replace(queryParameters: query));
  }

  void open({String? id, String tab = 'setup', String? action}) {
    if (!active) return;
    cancelTimer('search');
    final q = Map<String, dynamic>.of(uri.queryParametersAll)
      ..remove('modal')
      ..remove('modalTarget');
    if (action != null) q['modal'] = action;
    shell.router.open(
      Uri(
        pathSegments: [
          '',
          'school',
          'family-feedback',
          ?id,
          if (id != null) tab,
        ],
        queryParameters: q.isEmpty ? null : q,
      ),
    );
  }

  void action([String? key]) =>
      open(id: selected, tab: uri.pathSegments.last, action: key);
  Future<CampaignHistory> _page([CampaignHistory? previous]) async {
    final reply = await work.client.getStaffFeedbackHistory({
      ...params,
      if (previous != null) 'cursor': previous.cursor,
    });
    final items = [...?previous?.items, ...rows(reply['items'])];
    return (
      items: items,
      total: reply['total'] as int? ?? items.length,
      cursor: reply['nextCursor'] as String?,
    );
  }

  @override
  Future<CampaignHistory> read(LevitTaskContext task) {
    _generation++;
    _more.value = false;
    _issue.value = null;
    _export.value = false;
    return _page();
  }

  Future<void> next() async {
    final before = data;
    if (!active || more || before == null || before.cursor == null) return;
    final gen = _generation;
    _more.value = true;
    _issue.value = null;
    try {
      final value = await _page(before);
      if (current && gen == _generation) publish(value);
    } catch (_) {
      if (current && gen == _generation) _issue.value = 'more';
    } finally {
      if (current && gen == _generation) _more.value = false;
    }
  }

  Future<void> export() async {
    if (!active || exporting) return;
    _issue.value = null;
    _export.value = true;
    final gen = _generation;
    try {
      final reply = await work.client.getStaffFeedbackHistoryExport(params);
      if (!active || gen != _generation || selected != null) return;
      downloadCsv('family-feedback.csv', [
        ['title', 'template', 'classes', 'progress', 'status', 'closesAt'],
        for (final item in rows(reply['items']))
          [
            item['title'],
            item['templateTitle'],
            item['classCount'],
            progress(item),
            item['status'],
            item['closesAt'],
          ],
      ]);
    } catch (_) {
      if (current && gen == _generation) _issue.value = 'export';
    } finally {
      if (current && gen == _generation) _export.value = false;
    }
  }
}

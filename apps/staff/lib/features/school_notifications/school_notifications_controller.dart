import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/services/csv.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';

import 'school_event.dart';

enum SettingsEdit {
  language('school-language'),
  phone('phone-policy'),
  event('edit');

  const SettingsEdit(this.query);
  final String query;
}

class SchoolNotificationsController extends ReadController<Json>
    with LevitTimeMixin {
  SchoolNotificationsController(this.shell) : super(shell.session, shell.work);
  final AppShellController shell;
  Uri get _uri => shell.router.address;
  String get _query => _uri.queryParameters['q'] ?? '';
  String? get channel => const [
    'in_app',
    'email',
    'push',
    'sms',
  ].where((k) => k == _uri.queryParameters['channel']).firstOrNull;
  SchoolEvent? get selected =>
      SchoolEvent.fromKey(_uri.pathSegments.elementAtOrNull(2));
  SettingsEdit? get editor {
    final mode = SettingsEdit.values
        .where((m) => m.query == _uri.queryParameters['modal'])
        .firstOrNull;
    if (mode == SettingsEdit.event && (selected?.invitation ?? true)) {
      return null;
    }
    return mode;
  }

  @override
  bool get canLoad =>
      work.can('WORKSPACE_ACCESS') &&
      work
          .scopes('SCHOOL_LIFECYCLE_MANAGE')
          .whereType<SchoolGrantScope>()
          .isNotEmpty;
  bool get active =>
      current &&
      canLoad &&
      const {'R041', 'R042'}.contains(shell.route.milestone?.id);
  Json? get settings => data?['settings'];
  List<Json> get adapters =>
      rows(data?['availability']?['adapters'] ?? const []);
  List<Json> get variants =>
      rows(data?['availability']?['whatsappVariants'] ?? const []);
  final _status = LxVar(false);
  final _variants = LxVar(false);
  final _variables = LxVar(false);
  final _exported = LxVar<bool?>(null);
  bool? get exported => _exported.value;
  bool get statusOpen => _status.value;
  bool get variantsOpen => _variants.value;
  bool get variablesOpen => _variables.value;
  void toggleStatus() => _status.value = !statusOpen;
  void toggleVariants() => _variants.value = !variantsOpen;
  void toggleVariables() => _variables.value = !variablesOpen;
  int get healthy => adapters
      .where((a) => a['purpose'] != 'otp' && a['healthy'] == true)
      .length;
  int get providers => adapters.where((a) => a['purpose'] != 'otp').length;
  late final search = own(TextEditingController(text: _query));
  late final _term = own(LxVar(_query, isSensitive: true));
  late final scroll = own(ScrollController());
  late final _returnNodes = {
    for (final event in SchoolEvent.values) event: own(FocusNode()),
  };
  FocusNode node(SchoolEvent event) => _returnNodes[event]!;
  bool get filtered => channel != null || _term.value.trim().isNotEmpty;

  List<SchoolEvent> matches(StaffLabels labels) {
    final query = _term.value.trim().toLowerCase();
    final selectedChannel = channel;
    return SchoolEvent.values
        .where(
          (e) =>
              e.label(labels).toLowerCase().contains(query) &&
              (selectedChannel == null ||
                  e.enabled(settings!).contains(selectedChannel)),
        )
        .toList();
  }

  @override
  Future<Json> read(LevitTaskContext task) async {
    final config = await work.client.getSchoolNotificationConfiguration(
      {},
      abortTrigger: task.cancelled,
    );
    if (config['settings']?['schoolId'] != work.schoolId) {
      throw const FormatException('School settings mismatch');
    }
    return config;
  }

  @override
  void onInit() {
    super.onInit();
    LxWorker.onChangeDistinct(lxComputed(() => _query, isSensitive: true), (
      next,
    ) {
      cancelTimer('q');
      _exported.value = null;
      _term.value = next;
      if (search.text != next) {
        search.value = TextEditingValue(
          text: next,
          selection: TextSelection.collapsed(offset: next.length),
        );
      }
    });
    var last = selected;
    LxWorker.onChangeDistinct(lxComputed(() => selected), (next) {
      final previous = last;
      last = next;
      _variables.value = false;
      if (next == null && previous != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (active && node(previous).context != null) {
            node(previous).requestFocus();
          }
        });
      }
    });
  }

  Uri _url(SchoolEvent? event, String? filter, [SettingsEdit? mode]) {
    final params = Map<String, dynamic>.of(_uri.queryParametersAll)
      ..removeWhere(
        (key, _) => const {
          'modal',
          'modalTarget',
          'modalTab',
          'modalStep',
          'channel',
          'q',
        }.contains(key),
      );
    if (filter != null) params['channel'] = filter;
    if (_term.value.trim().isNotEmpty) params['q'] = _term.value.trim();
    if (mode != null) params['modal'] = mode.query;
    return _uri.replace(
      path:
          '/configuration/notifications${event == null ? '' : '/${event.key}'}',
      queryParameters: params,
    );
  }

  void type(String value) {
    _exported.value = null;
    _term.value = value;
    debounce('q', const Duration(milliseconds: 250), () => submit(value));
  }

  void submit(String value) {
    _term.value = value;
    filter(channel);
  }

  void filter(String? key) {
    cancelTimer('q');
    if (!active || selected != null || _uri.queryParameters['modal'] != null) {
      return;
    }
    _exported.value = null;
    shell.router.replaceQuery(_url(null, key));
  }

  void reset() {
    search.clear();
    _term.value = '';
    filter(null);
  }

  void open(SchoolEvent? event, [SettingsEdit? mode]) {
    if (!active ||
        mode == SettingsEdit.event && (event == null || event.invitation)) {
      return;
    }
    cancelTimer('q');
    shell.router.open(_url(event, channel, mode));
  }

  void closeEditor() {
    if (active && editor != null) {
      shell.router.replaceQuery(_url(selected, channel));
    }
  }

  void apply(Json updated) {
    if (!active || updated['schoolId'] != work.schoolId || settings == null) {
      throw const FormatException('School changed');
    }
    publish({
      ...data!,
      'settings': {...settings!, ...updated},
    });
    closeEditor();
  }

  void export(StaffLabels labels) {
    if (!active || settings == null) return;
    final t = labels.t;
    try {
      downloadCsv('notification-settings.csv', [
        ['category', 'name', 'key', 'channels', 'email', 'push', 'phone'],
        for (final event in matches(labels))
          [
            event.group.label(labels),
            event.label(labels),
            event.key,
            event.supported.map((c) => channelName(c, labels)).join(' · '),
            for (final c in ['email', 'push', 'sms'])
              event.invitation
                  ? ''
                  : event.enabled(settings!).contains(c)
                  ? t('Activé', 'On')
                  : t('Désactivé', 'Off'),
          ],
      ]);
      _exported.value = true;
    } catch (_) {
      _exported.value = false;
    }
  }
}

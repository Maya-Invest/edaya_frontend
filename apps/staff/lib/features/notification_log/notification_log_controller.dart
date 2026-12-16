import 'dart:async';
import 'dart:convert';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/message_text.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/services/table_preferences.dart';
import 'package:edaya_staff/common/controllers/paged_records_controller.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';

import 'log_query.dart';

enum LogTools { filters, columns }

class NotificationLogController extends PagedRecordsController
    with LevitTimeMixin {
  NotificationLogController(this.shell) : super(shell.session, shell.work);
  final AppShellController shell;
  Uri get _uri => shell.router.address;
  String? get selected => _uri.pathSegments.elementAtOrNull(2);
  @override
  bool get active =>
      current &&
      canLoad &&
      const {'R040', 'R040D'}.contains(shell.route.milestone?.id);
  @override
  bool get canLoad =>
      work.can('WORKSPACE_ACCESS') &&
      work
          .scopes('NOTIFICATION_LOG_READ')
          .whereType<SchoolGrantScope>()
          .isNotEmpty;
  LogQuery get query => LogQuery(_uri);
  late final scroll = own(ScrollController());
  late final source = own(TextEditingController(text: query.source));
  late final dates = {
    for (final key in ['from', 'to'])
      key: own(TextEditingController(text: query.values[key])),
  };
  final _invalid = LxVar(<String>{});
  bool invalid(String key) => _invalid.value.contains(key);
  final _panel = LxVar<LogTools?>(null);
  LogTools? get panel => _panel.value;
  void toggle(LogTools value) => _panel.value = value == panel ? null : value;
  static const optional = ['recipient', 'channels'];
  late final _preferences = TablePreferences(
    work,
    'notification-log',
    optional,
  );
  late final _columns = own(LxVar(_preferences.read()));
  bool visible(String key) => _columns.value.contains(key);
  void column(String key) {
    if (!optional.contains(key)) return;
    final next = {..._columns.value};
    if (!next.remove(key)) next.add(key);
    _columns.value = next;
    _preferences.save(next);
  }

  @override
  void onInit() {
    super.onInit();
    if (!canLoad) return;
    LxWorker.onChangeDistinct(
      lxComputed(() => jsonEncode(query.values), isSensitive: true),
      (_) {
        if (!active) return;
        cancelTimer('source');
        _sync(source, query.source);
        for (final field in dates.entries) {
          _sync(field.value, query.values[field.key] ?? '');
        }
        _invalid.value = {};
        unawaited(refresh());
      },
    );
    LxWorker.onChangeDistinct(lxComputed(() => selected, isSensitive: true), (
      _,
    ) {
      cancelTimer('source');
      _sync(source, query.source);
    });
  }

  void _sync(TextEditingController field, String value) {
    if (field.text != value) {
      field.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    }
  }

  void type(String text) =>
      debounce('source', const Duration(milliseconds: 250), () => search(text));
  void search(String text) {
    cancelTimer('source');
    _change({'source': text.trim()});
  }

  void clearSource() {
    source.clear();
    search('');
  }

  void facet(String key, String? value) => _change({key: value});
  void setDates() {
    final values = {
      for (final field in dates.entries) field.key: field.value.text.trim(),
    };
    final bad = {
      for (final f in values.entries)
        if (f.value.isNotEmpty && SchoolDates.civil(f.value) == null) f.key,
    };
    if (bad.isEmpty &&
        values['to']!.isNotEmpty &&
        values['from']!.compareTo(values['to']!) > 0) {
      bad.add('to');
    }
    _invalid.value = bad;
    if (bad.isEmpty) _change(values);
  }

  void reset() {
    for (final d in dates.values) {
      d.clear();
    }
    _invalid.value = {};
    _change({
      for (final key in LogQuery.keys)
        if (key != 'source') key: null,
    });
  }

  void _change(Map<String, String?> change) {
    if (!active ||
        selected != null ||
        _uri.queryParameters.containsKey('modal')) {
      return;
    }
    cancelTimer('source');
    final params = Map<String, dynamic>.of(_uri.queryParametersAll)
      ..removeWhere((k, _) => LogQuery.keys.contains(k));
    final updated = {...query.values, 'source': source.text.trim(), ...change};
    for (final entry in updated.entries) {
      if (entry.value?.isNotEmpty == true) params[entry.key] = entry.value;
    }
    shell.router.replaceQuery(_uri.replace(queryParameters: params));
  }

  void open(String? id) {
    if (!active) return;
    cancelTimer('source');
    shell.router.open(LogQuery.record(_uri, id));
  }

  @override
  Future<RecordPage> fetchPage(int offset, LevitTaskContext task) async {
    final response = await work.client.listNotificationDeliveries(
      query.request(offset),
      abortTrigger: task.cancelled,
    );
    final next = response['nextOffset'] as int?;
    final items = rows(response['items']);
    if ((next != null && next <= offset) ||
        items.any(
          (r) =>
              r['schoolId'] != work.schoolId ||
              r['id'] is! String ||
              (r['id'] as String).isEmpty,
        )) {
      throw const FormatException('Invalid delivery page');
    }
    return (items: items, next: next, total: null);
  }
}

class DeliveryController extends ReadController<Json> {
  DeliveryController(this.log, this.id) : super(log.session, log.work);
  final NotificationLogController log;
  final String id;
  final _collapsedAttempts = LxVar(<int>{});
  bool attemptsOpen(int index) => !_collapsedAttempts.value.contains(index);
  void toggleAttempts(int index) {
    final next = {..._collapsedAttempts.value};
    if (!next.remove(index)) next.add(index);
    _collapsedAttempts.value = next;
  }

  @override
  bool get canLoad => log.active && log.selected == id;
  @override
  Future<Json> read(LevitTaskContext task) async {
    final response = await work.client.getNotificationDeliveryInspection({
      'deliveryId': id,
    }, abortTrigger: task.cancelled);
    final delivery = response['delivery'];
    if (delivery?['id'] != id || delivery?['schoolId'] != work.schoolId) {
      throw const FormatException('Invalid delivery');
    }
    return response;
  }

  /// Keep each unique text once, with the list of snapshot fields it represents.
  Map<String, List<String>> get content {
    final snapshot = data?['snapshot']?['content'];
    final grouped = <String, List<String>>{};
    for (final (channel, key) in const [
      ('email', 'subject'),
      ('push', 'title'),
      ('email', 'body'),
      ('push', 'body'),
      ('sms', 'body'),
    ]) {
      final raw = snapshot?[channel]?[key];
      final text = channel == 'email' && key == 'body' && raw is String
          ? sampleRuns(raw).map((run) => run.text).join().trim()
          : raw;
      if (text is String && text.isNotEmpty) {
        (grouped[text] ??= []).add('$channel.$key');
      }
    }
    return grouped;
  }

  void back() => log.open(null);
}

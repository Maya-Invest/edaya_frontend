import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:edaya_staff/common/models/message_text.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'school_event.dart';
import 'school_notifications_controller.dart';

class EventPreviewController extends LevitController with LevitTasksMixin {
  EventPreviewController(this.parent, this.event);
  final SchoolNotificationsController parent;
  final SchoolEvent event;
  final _state = LxVar<LxStatus<Json>>(LxWaiting(), isSensitive: true);
  late final _channel = own(LxVar(event.previews.first));
  late final _locale = own(LxVar<String>(parent.settings!['defaultLocale']));
  String get channel => _channel.value;
  String get locale => _locale.value;
  LxStatus<Json> get status => _state.value;
  bool get current =>
      !isClosed && !isClosing && parent.active && parent.selected == event;
  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  void chooseChannel(String value) {
    if (!event.previews.contains(value) || value == channel) return;
    _channel.value = value;
    unawaited(load());
  }

  void chooseLocale(String value) {
    if (!['en', 'fr'].contains(value) || value == locale) return;
    _locale.value = value;
    unawaited(load());
  }

  Future<void> load() async {
    if (!current) return;
    _state.value = LxWaiting();
    await runLatestOrNull<void>('sample', (task) async {
      try {
        final data = await parent.work.client.getNotificationTemplatePreview({
          'event': event.key,
          'channel': channel,
          'locale': locale,
        }, abortTrigger: task.cancelled);
        if (!current || task.isCancelled) return;
        if (data['event'] != event.key ||
            data['locale'] != locale ||
            data['channel'] != channel) {
          throw const FormatException();
        }
        final content = data['content'];
        final html = content?['html'];
        _state.value = LxSuccess({
          ...data,
          if (html is String) 'runs': sampleRuns(html),
        });
      } catch (error, trace) {
        if (!task.isCancelled && current) _state.value = LxError(error, trace);
      }
    }, metadata: privateTask);
  }
}

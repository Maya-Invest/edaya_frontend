import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../features/messaging/inbox_delivery.dart';

class MessageDetailController extends LevitController with LevitTasksMixin {
  MessageDetailController({
    required this.messageId,
    required SchoolClientFactory schoolClient,
    this.initialDelivery,
    this.onDeliveryUpdated,
  }) : _schoolClient = schoolClient;

  final String messageId;
  final SchoolClientFactory _schoolClient;
  final InboxDelivery? initialDelivery;
  final void Function(InboxDelivery updated)? onDeliveryUpdated;

  final _read = LxVar<LxStatus<InboxDelivery>>(LxWaiting(), isSensitive: true);
  late final delivery = lxComputed(
    () => _read.value.lastValue,
    isSensitive: true,
  );
  late final loading = lxComputed(() => _read.value.isWaiting);

  /// The message is on screen while the server records that it was read.
  late final isMarkingRead = lxComputed(
    () => _read.value.isWaiting && _read.value.hasLastValue,
  );
  late final errorMessage = lxComputed(
    () => _read.value.failure(
      _read.value.hasLastValue
          ? systemL10n().couldNotMarkMessageRead
          : systemL10n().couldNotLoadInbox,
    ),
  );

  @override
  void onInit() {
    super.onInit();

    if (initialDelivery != null &&
        initialDelivery!.id == messageId &&
        !initialDelivery!.isPreview) {
      _read.value = LxSuccess(initialDelivery!);
    }
    unawaited(loadAndMarkRead());
  }

  Future<void> loadAndMarkRead() async {
    _read.value = delivery.value == null
        ? LxWaiting()
        : LxSuccess(delivery.value!);
    await runLatestOrNull('load-message-detail', (task) async {
      try {
        final client = _schoolClient().cancelledBy(task.cancelled);
        var parsed = delivery.value;
        if (parsed == null) {
          // POST /one keeps `:` / `%3A` in the JSON body. GET /:id decodes
          // `%3A` in the path and 404s for notification delivery ids.
          final row = await client.messageDeliveries.one({'id': messageId});
          task.throwIfCancelled();
          parsed = InboxDelivery.fromJson(row);
        }
        if (parsed.isUnread) {
          _read.value = LxWaiting(parsed);
          final result = await client.markDeliveryRead({
            'deliveryId': parsed.id,
          });
          task.throwIfCancelled();
          parsed = InboxDelivery.fromJson(result);
          onDeliveryUpdated?.call(parsed);
        }
        _read.value = LxSuccess(parsed);
      } on Object catch (error, stack) {
        task.throwIfCancelled();
        _read.value = LxError.fromPrevious(error, stack, _read.value);
      }
    }, metadata: personalTask);
  }
}

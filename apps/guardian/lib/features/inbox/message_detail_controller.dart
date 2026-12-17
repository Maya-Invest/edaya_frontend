import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'models/inbox_delivery.dart';

class MessageDetailController extends LevitController
    with LevitReactiveTasksMixin {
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

  final _delivery = LxVar<InboxDelivery?>(null);
  late final delivery = _delivery.asReadable;
  final _isMarkingRead = LxVar(false);
  late final isMarkingRead = _isMarkingRead.asReadable;
  final _errorMessage = LxVar('');
  late final errorMessage = _errorMessage.asReadable;

  @override
  void onInit() {
    super.onInit();

    if (initialDelivery != null &&
        initialDelivery!.id == messageId &&
        !initialDelivery!.isPreview) {
      _delivery.value = initialDelivery;
    }
    unawaited(loadAndMarkRead());
  }

  Future<void> loadAndMarkRead() async {
    await runLatestOrNull('load-message-detail', (task) async {
      try {
        final client = _schoolClient();
        var parsed = delivery.value;
        if (parsed == null) {
          // POST /one keeps `:` / `%3A` in the JSON body. GET /:id decodes
          // `%3A` in the path and 404s for notification delivery ids.
          final row = await client.messageDeliveries.one({'id': messageId});
          task.throwIfCancelled();
          parsed = InboxDelivery.fromJson(row);
          _delivery.value = parsed;
        }

        if (parsed.isUnread) {
          _isMarkingRead.value = true;
          try {
            final result = await client.markDeliveryRead({
              'deliveryId': parsed.id,
            });
            task.throwIfCancelled();
            parsed = InboxDelivery.fromJson(result);
            _delivery.value = parsed;
            onDeliveryUpdated?.call(parsed);
          } on api.ApiError catch (error) {
            _errorMessage.value = systemL10n().couldNotMarkMessageRead(
              error.toString(),
            );
          } on Object catch (error) {
            _errorMessage.value = systemL10n().couldNotMarkMessageRead(
              error.toString(),
            );
          } finally {
            _isMarkingRead.value = false;
          }
        }
      } on api.ApiError catch (error) {
        _errorMessage.value = systemL10n().couldNotLoadInbox(error.toString());
        if (delivery.value == null) _delivery.value = null;
      } on Object catch (error) {
        _errorMessage.value = systemL10n().couldNotLoadInbox(error.toString());
        if (delivery.value == null) _delivery.value = null;
      }
    });
  }
}

import 'package:flutter/material.dart';
import 'package:edaya_shared/design.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';

Widget result<T extends Object>(
  BuildContext context,
  ReadController<T> controller,
  Widget Function(T) ready, {
  Widget? waiting,
}) => LStatusBuilder<T>(
  controller.state,
  onWaiting: (_) =>
      waiting ??
      const DataState(status: DataStatus.loading, child: SizedBox.shrink()),
  onError: (_) => DataState(
    status: DataStatus.error,
    errorMessage: controller.denied
        ? context.t('Accès refusé', 'Access denied')
        : controller.missing
        ? context.t('Fiche introuvable', 'Record not found')
        : context.t(
            'Impossible de charger les données.',
            'Could not load the data.',
          ),
    onRetry: controller.retry,
    child: const SizedBox.shrink(),
  ),
  // The success builder runs after the parent view's auto-watch has returned.
  // Also observe any editor state or permission projections read by ready().
  onSuccess: (value) => LWatch(() => ready(value)),
);

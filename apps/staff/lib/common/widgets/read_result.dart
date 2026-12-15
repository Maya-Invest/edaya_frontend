import 'package:flutter/material.dart';
import 'package:edaya_shared/design.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';

Widget result<T>(
  BuildContext context,
  ReadController<T> controller,
  Widget Function(T) ready,
) {
  final state = controller.state.value;
  if (state is LxSuccess<T>) return ready(state.value);
  if (state is LxError<T>) {
    return DataState(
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
    );
  }
  return const DataState(status: DataStatus.loading, child: SizedBox.shrink());
}

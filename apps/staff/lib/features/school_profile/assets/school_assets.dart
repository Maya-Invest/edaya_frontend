import 'package:edaya_staff/common/widgets/scoped_dialog.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'school_asset_service.dart';
import 'school_assets_controller.dart';

class SchoolAssets extends LScopedView<SchoolAssetsController> {
  const SchoolAssets({
    required this.work,
    required this.school,
    required this.editing,
    required this.save,
    required this.refresh,
    required this.onBusy,
    super.key,
  });
  final Workspace work;
  final Json school;
  final bool editing;
  final Future<bool> Function(Json) save;
  final Future<void> Function() refresh;
  final void Function(bool) onBusy;
  @override
  List<Object?> get args => [work, editing];
  @override
  void onConfigureScope(LevitScope scope) => scope.put<SchoolAssetsController>(
    () => SchoolAssetsController(
      work,
      scope.find<StaffSession>(),
      editing,
      save,
      refresh,
      onBusy,
    ),
  );
  @override
  Widget buildView(BuildContext context, SchoolAssetsController controller) {
    final c = controller;
    final t = context.t;
    final labels = {
      SchoolAsset.logo: t('Logo', 'Logo'),
      SchoolAsset.crest: t('Blason', 'Crest'),
      SchoolAsset.stamp: t('Cachet', 'Stamp'),
      SchoolAsset.signature: t('Signature', 'Signature'),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        if (c.editable)
          Text(
            t(
              'Les modifications sont immédiates. PNG, JPEG ou WebP, 1 Mo maximum.',
              'Changes take effect immediately. PNG, JPEG or WebP, up to 1 MB.',
            ),
            style: context.type.bodySmall,
          ),
        for (final item in c.details(school)) ...[
          if (item.kind != SchoolAsset.logo) const Divider(height: 1),
          _row(context, c, item, labels[item.kind]!),
          if (c.issueFor(item.kind) case final AssetIssue issue)
            Semantics(
              liveRegion: true,
              child: Text(switch (issue) {
                AssetIssue.size => t(
                  'Choisissez une image de 1 Mo maximum.',
                  'Choose an image no larger than 1 MB.',
                ),
                AssetIssue.format => t(
                  'Choisissez une image PNG, JPEG ou WebP valide.',
                  'Choose a valid PNG, JPEG or WebP image.',
                ),
                AssetIssue.refresh => t(
                  'Modification enregistrée. Actualisez la page.',
                  'Saved. Refresh the page to see your change.',
                ),
                AssetIssue.unavailable => t(
                  'Impossible de confirmer la modification. Actualisez la page avant de réessayer.',
                  'Could not confirm the change. Refresh before trying again.',
                ),
              }, style: TextStyle(color: context.colors.error)),
            ),
        ],
      ],
    );
  }

  Widget _row(
    BuildContext context,
    SchoolAssetsController c,
    AssetDetails item,
    String label,
  ) {
    final t = context.t;
    final kind = item.kind;
    final preview = item.preview;
    final saved = c.saved == kind;
    final status = !item.present
        ? t('Aucune image', 'No image')
        : item.published
        ? t('Public', 'Public')
        : t('Privé', 'Private');
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: Desk.group,
      spacing: Desk.group,
      children: [
        SizedBox(
          width: Desk.search,
          child: Row(
            children: [
              SizedBox.square(
                dimension: 56,
                child: preview != null
                    ? _AssetPreview(preview)
                    : Icon(
                        item.present
                            ? Icons.lock_outline
                            : Icons.image_outlined,
                        color: context.colors.onSurfaceVariant,
                      ),
              ),
              const SizedBox(width: Desk.inset),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: context.type.titleSmall),
                    Semantics(
                      liveRegion: saved,
                      child: Text(
                        saved
                            ? '$status · ${t('Enregistré', 'Saved')}'
                            : status,
                        style: context.type.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
              if (c.active == kind)
                const SizedBox.square(
                  dimension: Desk.icon,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
        ),
        if (c.editable)
          DeskGroup([
            OutlinedButton(
              onPressed: c.busy ? null : () => c.upload(school, kind),
              child: Text(
                item.present
                    ? t('Remplacer', 'Replace')
                    : t('Choisir une image', 'Choose image'),
              ),
            ),
            if (item.present)
              TextButton(
                onPressed: c.busy
                    ? null
                    : () => c.remove(
                        school,
                        kind,
                        () => _confirm(context, label),
                      ),
                style: TextButton.styleFrom(
                  foregroundColor: context.colors.error,
                ),
                child: Text(t('Retirer', 'Remove')),
              ),
            if (kind.publishable && item.present)
              TextButton(
                onPressed: c.busy
                    ? null
                    : () => c.publish(school, kind, !item.published),
                child: Text(
                  item.published
                      ? t('Rendre privé', 'Make private')
                      : t('Rendre public', 'Make public'),
                ),
              ),
          ]),
      ],
    );
  }

  Future<bool> _confirm(BuildContext context, String label) async {
    final t = context.t;
    return await showStaffDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            scrollable: true,
            title: Text(
              t(
                'Retirer cette image ($label) ?',
                'Remove this image ($label)?',
              ),
            ),
            content: Text(
              t(
                'Elle ne figurera plus sur les prochains documents.',
                'It will no longer appear on newly issued documents.',
              ),
            ),
            actions: [
              TextButton(
                autofocus: true,
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(t('Annuler', 'Cancel')),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: context.colors.error,
                  foregroundColor: context.colors.onError,
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(t('Retirer', 'Remove')),
              ),
            ],
          ),
        ) ??
        false;
  }
}

class _AssetPreview extends LScopedView<AssetPreviewController> {
  const _AssetPreview(this.id);
  final String id;
  @override
  List<Object?> get args => [id];
  @override
  void onConfigureScope(LevitScope scope) => scope.put<AssetPreviewController>(
    () => AssetPreviewController(
      id,
      scope.find<SchoolAssetsController>().service,
    ),
  );
  @override
  Widget buildView(BuildContext context, AssetPreviewController controller) {
    final image = controller.image;
    if (controller.loading) {
      return const Center(
        child: SizedBox.square(
          dimension: Desk.icon,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    final retry = IconButton(
      tooltip: context.t('Recharger l’aperçu', 'Retry preview'),
      onPressed: controller.load,
      icon: const Icon(Icons.refresh),
    );
    if (image == null) return retry;
    return Image.memory(
      image,
      fit: BoxFit.contain,
      cacheWidth: 144,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => retry,
    );
  }
}

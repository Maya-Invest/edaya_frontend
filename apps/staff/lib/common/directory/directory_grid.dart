import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/widgets/status_badge.dart';
import 'package:edaya_staff/services/settings_controller.dart';
import 'package:edaya_staff/common/directory/directory_controller.dart';
import 'package:edaya_staff/common/directory/grid_fields.dart';
import 'package:edaya_staff/common/directory/grid_controller.dart';

class DirectoryGrid extends LScopedView<GridController> {
  const DirectoryGrid({super.key, this.actions});
  final Widget Function(Json)? actions;
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<GridController>(
      () => GridController(
        scope.find<DirectoryController>(),
        scope.find<SettingsController>(),
        actions: actions,
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, GridController controller) {
    final t = context.t;
    final fields = controller.fields;
    final records = controller.records;
    final total = controller.total;
    final list = controller.directory.showingList;
    final selection = controller.directory.selection;
    final sort = controller.directory.query.fields['sort'];
    final direction = controller.directory.query.fields['sortDir'];
    final loaded = records.length;
    final count = loaded == total
        ? loaded == 1
              ? t('1 fiche', '1 record')
              : t('$loaded fiches', '$loaded records')
        : t('$loaded sur $total', '$loaded of $total');
    final requestedColumns = controller.directory.cardColumns;
    return LayoutBuilder(
      builder: (context, box) {
        final layout = DeskGridLayout(
          [for (final f in fields) (f.name, f.role)],
          box.maxWidth,
          MediaQuery.textScalerOf(context),
        );
        final compact = list || !layout.fits || selection != null;
        final columns = list
            ? (box.maxWidth / (Desk.search + Desk.inset)).floor().clamp(
                1,
                requestedColumns,
              )
            : 1;
        final widths = layout.widths;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (compact)
              Wrap(
                spacing: Desk.inset,
                children: [
                  for (final record in records)
                    SizedBox(
                      width:
                          (box.maxWidth - (columns - 1) * Desk.inset) / columns,
                      child: Column(
                        children: [
                          const Divider(height: 1),
                          InkWell(
                            key: ValueKey(record['id']),
                            onTap: () => selection == null
                                ? controller.directory.open(record)
                                : controller.directory.toggleRow(record),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: Desk.inset,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                spacing: Desk.related,
                                children: [
                                  Row(
                                    children: [
                                      if (selection != null)
                                        Checkbox(
                                          value: selection.contains(
                                            record['id'],
                                          ),
                                          onChanged: (_) => controller.directory
                                              .toggleRow(record),
                                        ),
                                      Expanded(
                                        child: Text(
                                          name(record),
                                          style: context.type.titleMedium,
                                        ),
                                      ),
                                      if (record['academicBadge'] != null)
                                        academicBadge(context, record),
                                      if (selection == null)
                                        actions?.call(record) ??
                                            const Icon(
                                              Icons.chevron_right,
                                              size: Desk.icon,
                                            ),
                                    ],
                                  ),
                                  Wrap(
                                    spacing: Desk.group,
                                    runSpacing: Desk.micro,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      for (final f
                                          in fields
                                              .skip(1)
                                              .take(fields.length - 2))
                                        if (f.role == DeskField.status)
                                          statusBadge(context, record)
                                        else if (f.text(record) != '—')
                                          Text.rich(
                                            TextSpan(
                                              children: [
                                                TextSpan(
                                                  text: '${f.name}  ',
                                                  style: context.type.bodySmall!
                                                      .copyWith(
                                                        color: context
                                                            .colors
                                                            .onSurfaceVariant,
                                                      ),
                                                ),
                                                TextSpan(text: f.text(record)),
                                              ],
                                            ),
                                            style: context.type.bodyMedium,
                                          ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              )
            else
              DeskDataGrid(
                detailed: layout.detailed,
                source: controller.source,
                sortable: false,
                columns: [
                  for (final (i, f) in fields.indexed)
                    GridColumn(
                      columnName: '$i',
                      width: widths[i],
                      label: header(
                        context,
                        f,
                        controller.directory,
                        sort,
                        direction,
                      ),
                    ),
                ],
              ),
            Semantics(
              liveRegion: true,
              child: DeskGridSummary(count, compact: compact),
            ),
          ],
        );
      },
    );
  }

  // Sorting belongs to the Rust query, including records not yet loaded.
  Widget header(
    BuildContext context,
    Field field,
    DirectoryController directory,
    String? sort,
    String? direction,
  ) {
    final key = field.sort;
    final active = key != null && sort == key;
    final desc = active && direction == 'desc';
    final label = Text(
      field.name,
      style: context.type.bodySmall!.copyWith(fontWeight: FontWeight.w500),
    );
    final numeric = field.role == DeskField.number;
    final child = Container(
      alignment: numeric ? Alignment.centerRight : Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: Desk.inset),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.start,
        textDirection: numeric ? TextDirection.rtl : TextDirection.ltr,
        children: [
          Flexible(child: label),
          if (key != null) ...[
            const SizedBox(width: Desk.micro),
            Icon(
              !active
                  ? Icons.unfold_more
                  : desc
                  ? Icons.arrow_downward
                  : Icons.arrow_upward,
              size: 16,
              color: active
                  ? context.colors.primary
                  : context.colors.onSurfaceVariant,
            ),
          ],
        ],
      ),
    );
    if (key == null) return child;
    return Semantics(
      button: true,
      value: active
          ? desc
                ? context.t('Décroissant', 'Descending')
                : context.t('Croissant', 'Ascending')
          : null,
      child: InkWell(onTap: () => directory.sort(key), child: child),
    );
  }
}

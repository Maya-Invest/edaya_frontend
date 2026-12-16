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
    final fields = controller.fields;
    final records = controller.records;
    final directory = controller.directory;
    final selecting = directory.selecting;
    return LBuilder(directory.queryState, (query) {
      final list = directory.showingList;
      final sort = query.fields['sort'];
      final direction = query.fields['sortDir'];
      final requestedColumns = directory.cardColumns;
      return LayoutBuilder(
        builder: (context, box) {
          final layout = DeskGridLayout(
            [for (final f in fields) (f.name, f.role)],
            box.maxWidth,
            MediaQuery.textScalerOf(context),
          );
          final compact = list || !layout.fits;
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
                            (box.maxWidth - (columns - 1) * Desk.inset) /
                            columns,
                        child: Column(
                          children: [
                            const Divider(height: 1),
                            LSelectorBuilder(
                              () => directory.highlighted == record['id'],
                              (selected) => Material(
                                color: selected
                                    ? context.colors.selectionFill
                                    : Colors.transparent,
                                child: InkWell(
                                  key: ValueKey(record['id']),
                                  onTap: () => !selecting
                                      ? controller.directory.open(record)
                                      : controller.directory.toggleRow(record),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: Desk.inset,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      spacing: Desk.related,
                                      children: [
                                        Row(
                                          children: [
                                            if (selecting)
                                              LSelectorBuilder(
                                                () => directory.checked(
                                                  record['id'],
                                                ),
                                                (checked) => Checkbox(
                                                  value: checked,
                                                  onChanged: (_) => directory
                                                      .toggleRow(record),
                                                ),
                                              ),
                                            Expanded(
                                              child: Text(
                                                name(record),
                                                style: context.type.titleMedium,
                                              ),
                                            ),
                                            if (record['academicBadge'] != null)
                                              academicBadge(context, record),
                                            if (!selecting)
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
                                                        style: context
                                                            .type
                                                            .bodySmall!
                                                            .copyWith(
                                                              color: context
                                                                  .colors
                                                                  .onSurfaceVariant,
                                                            ),
                                                      ),
                                                      TextSpan(
                                                        text: f.text(record),
                                                      ),
                                                    ],
                                                  ),
                                                  style:
                                                      context.type.bodyMedium,
                                                ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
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
            ],
          );
        },
      );
    });
  }

  // Sorting belongs to the Rust query, including records not yet loaded.
  Widget header(
    BuildContext context,
    Field field,
    DirectoryController directory,
    String? sort,
    String? direction,
  ) {
    if (field.role == DeskField.actions && directory.selecting) {
      return LSelectorBuilder(
        () {
          final records = directory.data?.records ?? const <Json>[];
          final count = records.where((r) => directory.checked(r['id'])).length;
          return (
            empty: records.isEmpty,
            value: count == 0
                ? false
                : count == records.length
                ? true
                : null,
          );
        },
        (state) => Checkbox(
          semanticLabel: context.t('Sélectionner la page', 'Select visible'),
          tristate: true,
          value: state.value,
          onChanged: state.empty ? null : (_) => directory.toggleVisible(),
        ),
      );
    }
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

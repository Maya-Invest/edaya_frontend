import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';

import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/features/dashboard/dashboard_controller.dart';

class DashboardPage extends LScopedView<DashboardController> {
  const DashboardPage({super.key});

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<DashboardController>(
      () => DashboardController(scope.find<AppShellController>()),
    );
  }

  @override
  Widget buildView(BuildContext context, DashboardController controller) {
    if (!controller.canLoad) {
      return Center(
        child: Text(
          context.t(
            'Sélectionnez une année scolaire.',
            'Choose an academic year.',
          ),
        ),
      );
    }
    final periods = controller.periods;
    return DeskWorkspace(
      child: SingleChildScrollView(
        child: DeskPage(
          refresh: IconButton(
            tooltip: context.t('Actualiser', 'Refresh'),
            onPressed: controller.refresh,
            icon: const Icon(Icons.refresh),
          ),
          primary: periods.isEmpty
              ? null
              : SizedBox(
                  width: Desk.search,
                  child: DropdownButtonFormField<String>(
                    key: ValueKey(controller.period),
                    decoration: InputDecoration(
                      labelText: context.t('Période', 'Period'),
                    ),
                    isExpanded: true,
                    isDense: false,
                    selectedItemBuilder: (_) => [
                      for (final p in periods)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(p.label, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    itemHeight: null,
                    initialValue: controller.period,
                    items: [
                      for (final p in periods)
                        DropdownMenuItem<String>(
                          value: p.id,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: Desk.related,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(p.label),
                                Text(p.dates, style: context.type.bodySmall),
                              ],
                            ),
                          ),
                        ),
                    ],
                    onChanged: controller.select,
                  ),
                ),
          body: result(
            context,
            controller,
            (data) => body(
              context,
              controller,
              controller.summarize(data, context.labels),
            ),
          ),
        ),
      ),
    );
  }

  Widget body(
    BuildContext context,
    DashboardController controller,
    DashboardSummary summary,
  ) {
    final t = context.t;
    Widget fact(String label, Object? value) => Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 8,
      children: [
        Text(label),
        Text('${value ?? '—'}', style: context.type.titleSmall),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.section,
      children: [
        DeskPanel(
          variant: DeskPanelVariant.summary,
          children: [
            Text(
              summary.updated,
              style: context.type.bodySmall!.copyWith(
                color: context.colors.onSurfaceVariant,
              ),
            ),
            if (summary.missingPeriod)
              Text(
                t(
                  'Aucune période configurée. Les résultats par période sont indisponibles.',
                  'No period configured. Period results are unavailable.',
                ),
              ),
            LayoutBuilder(
              builder: (_, box) {
                final count =
                    (box.maxWidth /
                            (MediaQuery.textScalerOf(context).scale(14) > 18
                                ? 320
                                : 152))
                        .floor()
                        .clamp(1, 5);
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final item in summary.metrics)
                      SizedBox(
                        width: (box.maxWidth + 12) / count - 12,
                        child: InkWell(
                          onTap: item.uri == null
                              ? null
                              : () => controller.open(item.uri!),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: Desk.related,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: Desk.micro,
                              children: [
                                Text(
                                  item.value,
                                  style: context.type.displaySmall,
                                ),
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        item.label,
                                        style: context.type.bodyMedium!
                                            .copyWith(
                                              color: item.uri == null
                                                  ? context
                                                        .colors
                                                        .onSurfaceVariant
                                                  : context.colors.primary,
                                            ),
                                      ),
                                    ),
                                    if (item.uri != null)
                                      Icon(
                                        Icons.chevron_right,
                                        size: Desk.icon,
                                        color: context.colors.primary,
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
        LayoutBuilder(
          builder: (_, box) {
            final dual =
                box.maxWidth >= Desk.split &&
                MediaQuery.textScalerOf(context).scale(14) < 20;
            return Wrap(
              spacing: Desk.generous,
              runSpacing: Desk.section,
              children: [
                for (final part in [
                  if (summary.actions.isNotEmpty)
                    DeskSection(
                      title: t('À traiter', 'Needs attention'),
                      variant: DeskPanelVariant.emphasis,
                      children: [
                        for (final item in summary.actions)
                          InkWell(
                            onTap: () => controller.open(item.uri!),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: Desk.related,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.label,
                                      style: context.type.titleSmall,
                                    ),
                                  ),
                                  const SizedBox(width: Desk.related),
                                  if (item.value.isNotEmpty) Text(item.value),
                                  const Icon(
                                    Icons.chevron_right,
                                    size: Desk.icon,
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  for (final (title, metrics, uri) in summary.groups)
                    DeskSection(
                      title: title,
                      onOpen: uri == null ? null : () => controller.open(uri),
                      children: [
                        if (metrics.isEmpty)
                          Text(
                            t('Aucun élément.', 'No items.'),
                            style: context.type.bodySmall,
                          ),
                        for (final (label, value) in metrics)
                          fact(label, value),
                      ],
                    ),
                ])
                  SizedBox(
                    width: dual
                        ? (box.maxWidth - Desk.generous) / 2
                        : box.maxWidth,
                    child: part,
                  ),
              ],
            );
          },
        ),
        DeskSection(
          title: t('Suivi des classes', 'Class overview'),
          children: [
            if (summary.classes.isEmpty)
              Text(
                t('Aucun élément.', 'No items.'),
                style: context.type.bodySmall,
              ),
            for (final item in summary.classes)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(item.name),
                subtitle: Text(item.description),
                onTap: item.classId == null
                    ? null
                    : () => controller.openClass(item.classId!),
              ),
          ],
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_shared/design.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/app_shell/widgets/school_picker.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';

class Navigation extends LView<AppShellController> {
  const Navigation(this.rail, this.desktop, {super.key});
  final bool rail, desktop;
  @override
  Widget buildView(BuildContext context, AppShellController controller) {
    final work = controller.work;
    final current = controller.activeLink;

    final data = context.levit.find<ShellDataController>();
    final year = data.yearLabel ?? context.t('Sans année', 'No year');
    final pin = rail
        ? context.t('Épingler', 'Pin navigation')
        : context.t('Réduire', 'Collapse navigation');
    final entries = controller.entries;
    final label = data.labelFor(work.member);
    return Material(
      color: context.colors.surfaceContainerLow,
      child: Column(
        children: [
          Tooltip(
            message: '$label · $year',
            excludeFromSemantics: !rail,
            child: InkWell(
              onTap: () => controller.switchSchool(
                () => SchoolPicker.show(context),
                closeDrawer: desktop
                    ? null
                    : () {
                        if (context.mounted) Navigator.of(context).pop();
                      },
              ),
              child: Container(
                constraints: const BoxConstraints(minHeight: 56),
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    EdayaBrandLogo(
                      variant: EdayaLogoVariant.symbol,
                      width: rail ? 26 : 32,
                      white: Theme.of(context).brightness == Brightness.dark,
                    ),
                    if (!rail) ...[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.type.titleSmall,
                            ),
                            Text(
                              year,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.type.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.expand_more, size: 18),
                    ],
                  ],
                ),
              ),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              padding: EdgeInsets.symmetric(
                horizontal: rail ? Desk.related : Desk.inset,
                vertical: 16,
              ),
              children: [
                for (final (index, entry) in entries.indexed) ...[
                  if (!rail &&
                      index > 0 &&
                      entries[index - 1].module != entry.module)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 24, 12, 8),
                      child: Text(
                        entry.module.title(context),
                        style: context.type.labelMedium!.copyWith(
                          fontWeight: FontWeight.w600,
                          color: context.colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  if (entry.module == WorkspaceModule.classes &&
                      (index == 0 || entries[index - 1].module != entry.module))
                    PopupMenuButton<String>(
                      tooltip: context.t('Changer de classe', 'Change class'),
                      initialValue: controller.selectedClass,
                      onSelected: (value) {
                        if (!desktop) Navigator.of(context).pop();
                        controller.chooseClass(value);
                      },
                      itemBuilder: (_) => [
                        for (final item in data.classNames.entries)
                          PopupMenuItem(
                            value: item.key,
                            child: Text(item.value),
                          ),
                      ],
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: Desk.related,
                        ),
                        child: rail
                            ? const Icon(Icons.swap_horiz, size: Desk.icon)
                            : Row(
                                children: [
                                  const SizedBox(width: Desk.related),
                                  Expanded(
                                    child: Text(
                                      data.classNames[controller
                                              .selectedClass] ??
                                          '',
                                      style: context.type.titleSmall,
                                    ),
                                  ),
                                  const Icon(
                                    Icons.expand_more,
                                    size: Desk.icon,
                                  ),
                                  const SizedBox(width: Desk.related),
                                ],
                              ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Tooltip(
                      message: rail ? entry.title(context) : '',
                      excludeFromSemantics: true,
                      child: Semantics(
                        selected: current == entry,
                        button: true,
                        label: entry.title(context),
                        value: data.badge(entry)?.toString(),
                        excludeSemantics: true,
                        onTap: () {
                          if (!desktop) Navigator.of(context).pop();
                          controller.navigate(entry);
                        },
                        child: Material(
                          borderRadius: BorderRadius.circular(
                            Desk.controlRadius,
                          ),
                          color: current == entry
                              ? context.colors.selectionFill
                              : Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(
                              Desk.controlRadius,
                            ),
                            focusColor: context.colors.onSurface.withValues(
                              alpha: .18,
                            ),
                            hoverColor: context.colors.onSurface.withValues(
                              alpha: .08,
                            ),
                            onTap: () {
                              if (!desktop) Navigator.of(context).pop();
                              controller.navigate(entry);
                            },
                            child: Container(
                              constraints: BoxConstraints(
                                minHeight: rail || !desktop ? Desk.target : 40,
                              ),
                              padding: EdgeInsets.symmetric(
                                horizontal: rail ? 0 : 12,
                                vertical: 8,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                spacing: Desk.related,
                                children: [
                                  Icon(
                                    entry.icon,
                                    size: Desk.icon,
                                    color: current == entry
                                        ? context.colors.primary
                                        : context.colors.onSurfaceVariant,
                                    semanticLabel: rail
                                        ? entry.title(context)
                                        : null,
                                  ),
                                  if (!rail)
                                    Expanded(
                                      child: Text(
                                        entry.title(context),
                                        style: context.type.bodyMedium!
                                            .copyWith(
                                              color: current == entry
                                                  ? context.colors.selectionInk
                                                  : context.colors.onSurface,
                                              height: 1.35,
                                              fontWeight: current == entry
                                                  ? FontWeight.w600
                                                  : FontWeight.w500,
                                            ),
                                      ),
                                    ),
                                  if (!rail && data.badge(entry) != null)
                                    Text(
                                      data.badge(entry).toString(),
                                      style: context.type.labelMedium,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Divider(height: 1),
          if (Desk.navigation(MediaQuery.sizeOf(context)) ==
              DeskNavigation.sidebar)
            IconButton(
              tooltip: pin,
              onPressed: controller.pin,
              icon: Icon(
                rail
                    ? Icons.keyboard_double_arrow_right
                    : Icons.keyboard_double_arrow_left,
              ),
            )
          else if (!desktop)
            const CloseButton(),
        ],
      ),
    );
  }
}

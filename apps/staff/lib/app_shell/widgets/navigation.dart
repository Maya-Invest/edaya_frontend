import 'package:flutter/material.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_shared/design.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/app_shell/staff_menu_controller.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/app_shell/widgets/school_picker.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';

class Navigation extends LView<StaffMenuController> {
  const Navigation(this.rail, this.desktop, {super.key});
  final bool rail, desktop;
  @override
  Widget buildView(BuildContext context, StaffMenuController controller) {
    final shell = controller.shell;
    final work = shell.work;

    final data = context.levit.find<ShellDataController>();
    final year = data.yearLabel ?? context.t('Sans année', 'No year');
    final pin = rail
        ? context.t('Épingler', 'Pin navigation')
        : context.t('Réduire', 'Collapse navigation');
    final hint = context.t('Filtrer le menu', 'Search menu');
    final shortcut = switch (Theme.of(context).platform) {
      TargetPlatform.macOS => '⌘ K',
      TargetPlatform.android || TargetPlatform.iOS => null,
      _ => 'Ctrl K',
    };
    final label = data.labelFor(work.member);
    final identity = Tooltip(
      message: '$label · $year',
      excludeFromSemantics: !rail,
      child: InkWell(
        onTap: () => shell.switchSchool(
          () => SchoolPicker.show(context),
          closeDrawer: desktop
              ? null
              : () {
                  if (context.mounted) Scaffold.of(context).closeDrawer();
                },
        ),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(
            horizontal: Desk.related,
            vertical: Desk.micro,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              EdayaBrandLogo(
                variant: EdayaLogoVariant.symbol,
                width: rail ? 26 : 32,
                white: Theme.of(context).brightness == Brightness.dark,
              ),
              if (!rail) ...[
                const SizedBox(width: Desk.related),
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
    );
    final search = Padding(
      padding: EdgeInsets.fromLTRB(
        rail ? Desk.related : Desk.inset,
        Desk.inset,
        rail ? Desk.related : Desk.inset,
        Desk.related,
      ),
      child: rail
          ? IconButton(
              tooltip: hint,
              onPressed: controller.startSearch,
              icon: const Icon(Icons.search, size: Desk.icon),
            )
          : DeskMenuSearch(
              controller: controller.input,
              focusNode: controller.focus,
              hint: hint,
              shortcut: desktop ? shortcut : null,
              clearLabel: context.t(
                'Effacer la recherche du menu',
                'Clear menu search',
              ),
              onClear: controller.hasText ? controller.clear : null,
              onChanged: controller.filter,
              onSubmitted: controller.submit,
            ),
    );
    final links = LBuilder(
      controller.visibleLinks,
      (entries) => LWatch(() {
        final groups = controller.groupLinks(entries, rail: rail);
        final searching = !rail && controller.searching;
        return Padding(
          padding: EdgeInsets.symmetric(
            horizontal: rail ? Desk.related : Desk.inset,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!rail && groups.isEmpty)
                Semantics(
                  liveRegion: true,
                  child: Padding(
                    padding: const EdgeInsets.all(Desk.inset),
                    child: Text(
                      context.t('Aucun lien trouvé', 'No matching links'),
                      style: context.type.bodyMedium!.copyWith(
                        color: context.colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              for (final group in groups.entries) ...[
                if (!rail && group.key != WorkspaceModule.dashboard)
                  Padding(
                    key: ValueKey(group.key),
                    padding: const EdgeInsets.only(top: Desk.micro),
                    child: LSelectorBuilder(
                      () => group.value.contains(shell.activeLink)
                          ? shell.activeLink
                          : null,
                      (current) => DeskMenuHeading(
                        title: group.key.title(context),
                        expanded: controller.expanded(group.key),
                        activeLabel: current?.title(context),
                        compact: desktop,
                        onToggle: searching
                            ? null
                            : () => controller.toggle(group.key),
                      ),
                    ),
                  ),
                if (rail || controller.expanded(group.key)) ...[
                  if (group.key == WorkspaceModule.classes)
                    LWatch(() => _classPicker(context, controller, data)),
                  for (final entry in group.value)
                    LSelectorBuilder(
                      key: ValueKey(entry),
                      () => (
                        selected: shell.activeLink == entry,
                        badge: data.badge(entry),
                      ),
                      (item) => _link(
                        context,
                        entry,
                        item.selected,
                        item.badge,
                        () => controller.open(entry),
                      ),
                    ),
                ],
              ],
              const SizedBox(height: Desk.related),
            ],
          ),
        );
      }),
    );
    final footer = !desktop
        ? const CloseButton()
        : Desk.navigation(MediaQuery.sizeOf(context)) == DeskNavigation.sidebar
        ? IconButton(
            tooltip: pin,
            onPressed: () {
              controller.reset();
              shell.pin();
            },
            icon: Icon(
              rail
                  ? Icons.keyboard_double_arrow_right
                  : Icons.keyboard_double_arrow_left,
            ),
          )
        : null;
    return Material(
      color: context.colors.surfaceContainerLow,
      child: LayoutBuilder(
        builder: (context, box) {
          // Let the header scroll as well when the keyboard leaves very little height.
          final short = box.maxHeight < 280;
          final items = [identity, const Divider(height: 1), search];
          final actions = [
            if (footer != null) ...[const Divider(height: 1), footer],
          ];
          return Column(
            children: [
              if (!short) ...items,
              Expanded(
                child: SingleChildScrollView(
                  primary: false,
                  controller: rail ? null : controller.scroll,
                  child: short
                      ? Column(children: [...items, links, ...actions])
                      : links,
                ),
              ),
              if (!short) ...actions,
            ],
          );
        },
      ),
    );
  }

  Widget _classPicker(
    BuildContext context,
    StaffMenuController menu,
    ShellDataController data,
  ) {
    final names = data.classNames;
    final selected = menu.shell.selectedClass;
    return PopupMenuButton<String>(
      tooltip: context.t('Changer de classe', 'Change class'),
      initialValue: selected,
      onSelected: (value) {
        if (!desktop) Scaffold.of(context).closeDrawer();
        menu.shell.chooseClass(value);
      },
      itemBuilder: (_) => [
        for (final item in names.entries)
          PopupMenuItem(value: item.key, child: Text(item.value)),
      ],
      child: Container(
        constraints: BoxConstraints(
          minHeight: rail || !desktop ? Desk.target : 40,
        ),
        alignment: Alignment.center,
        child: rail
            ? const Icon(Icons.swap_horiz, size: Desk.icon)
            : Padding(
                padding: const EdgeInsets.symmetric(horizontal: Desk.inset),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        names[selected] ?? '',
                        style: context.type.titleSmall,
                      ),
                    ),
                    const Icon(Icons.expand_more, size: Desk.icon),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _link(
    BuildContext context,
    WorkspaceLink entry,
    bool selected,
    int? badge,
    VoidCallback open,
  ) {
    final title = entry.title(context);
    final radius = BorderRadius.circular(Desk.controlRadius);
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: Desk.micro),
      child: Tooltip(
        message: rail ? title : '',
        excludeFromSemantics: true,
        child: Semantics(
          selected: selected,
          button: true,
          label: title,
          value: badge?.toString(),
          excludeSemantics: true,
          onTap: open,
          child: Material(
            borderRadius: radius,
            color: selected ? colors.selectionFill : Colors.transparent,
            child: InkWell(
              borderRadius: radius,
              focusColor: colors.onSurface.withValues(alpha: .18),
              hoverColor: colors.onSurface.withValues(alpha: .08),
              onTap: open,
              child: Container(
                constraints: BoxConstraints(
                  minHeight: rail || !desktop ? Desk.target : 40,
                ),
                padding: EdgeInsets.symmetric(
                  horizontal: rail ? 0 : Desk.inset,
                  vertical: Desk.related,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: Desk.related,
                  children: [
                    Icon(
                      entry.icon,
                      size: Desk.icon,
                      color: selected
                          ? colors.primary
                          : colors.onSurfaceVariant,
                    ),
                    if (!rail)
                      Expanded(
                        child: Text(
                          title,
                          style: context.type.bodyMedium!.copyWith(
                            color: selected
                                ? colors.selectionInk
                                : colors.onSurface,
                            height: 1.35,
                            fontWeight: selected
                                ? FontWeight.w600
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                    if (!rail && badge != null)
                      Text(badge.toString(), style: context.type.labelMedium),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

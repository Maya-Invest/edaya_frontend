import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'academic_calendar_controller.dart';
import 'academic_catalog.dart';
import 'calendar_copy.dart';
import 'calendar_editor.dart';

class AcademicCalendarPage extends LScopedView<AcademicCalendarController> {
  const AcademicCalendarPage(this.work, {super.key});
  final Workspace work;
  @override
  List<Object?> get args => [work];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => AcademicCalendarController(
        work,
        scope.find<ShellDataController>(),
        scope.find<StaffRouter>(),
      ),
    );
  }

  @override
  Widget buildView(
    BuildContext context,
    AcademicCalendarController controller,
  ) {
    final c = controller;
    final t = context.t;
    if (!c.current) return Text(t('Accès refusé', 'Access denied'));
    if (c.target case final target?) {
      return CalendarEditor(target, key: ValueKey(target));
    }
    final years = c.years;
    final failed = c.retryNeeded;
    return SingleChildScrollView(
      child: DeskPage(
        reading: true,
        title: t('Calendrier académique', 'Academic calendar'),
        primary: c.can(CalendarAction.create)
            ? FilledButton.icon(
                focusNode: c.createFocus,
                icon: const Icon(Icons.add, size: Desk.icon),
                label: Text(actionTitle(context, CalendarAction.create)),
                onPressed: c.busy || failed
                    ? null
                    : () => c.open(CalendarAction.create),
              )
            : null,
        body: Column(
          spacing: Desk.inset,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (c.catalog != null) const _Filters(),
            if (c.notice != null || failed) const _Notice(),
            if (c.catalog != null && years.isEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: Desk.related,
                children: [
                  Text(
                    c.filtered
                        ? t(
                            'Aucune année ne correspond aux filtres.',
                            'No years match the filters.',
                          )
                        : t('Aucune année scolaire.', 'No school years yet.'),
                  ),
                  if (c.filtered)
                    TextButton(
                      onPressed: c.reset,
                      child: Text(t('Effacer les filtres', 'Clear filters')),
                    ),
                ],
              ),
            for (final year in years) _Year(year, key: ValueKey(year.id)),
          ],
        ),
      ),
    );
  }
}

class _Filters extends LView<AcademicCalendarController> {
  const _Filters();
  @override
  Widget buildView(
    BuildContext context,
    AcademicCalendarController controller,
  ) {
    final c = controller;
    final t = context.t;
    String label(String value) => value == 'all'
        ? t('Tous les statuts', 'All statuses')
        : _status(context, value);
    final search = DeskSearchField(
      field: c.searchField,
      label: t('Rechercher une année', 'Search years'),
      caption: MediaQuery.textScalerOf(context).scale(14) > 16
          ? t('Rechercher', 'Search')
          : null,
      submit: c.submitSearch,
      onChanged: c.searchChanged,
    );
    final tools = DeskGroup([
      MenuAnchor(
        childFocusNode: c.filterFocus,
        menuChildren: [
          for (final value in AcademicCalendarController.statuses)
            MenuItemButton(
              autofocus: value == c.status,
              onPressed: () => c.filter(value),
              leadingIcon: Icon(
                value == c.status ? Icons.check : null,
                size: Desk.icon,
              ),
              child: Semantics(
                selected: value == c.status,
                child: Text(label(value)),
              ),
            ),
        ],
        builder: (_, menu, _) => TextButton(
          focusNode: c.filterFocus,
          onPressed: () => c.toggleMenu(menu),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Desk.related,
            children: [
              const Icon(Icons.filter_list, size: Desk.icon),
              Text(
                label(c.status),
                semanticsLabel: t(
                  'Filtrer par statut ${label(c.status)}',
                  'Filter by status ${label(c.status)}',
                ),
              ),
              const Icon(Icons.arrow_drop_down, size: Desk.icon),
            ],
          ),
        ),
      ),
      IconButton(
        tooltip: t('Exporter en CSV', 'Export CSV'),
        onPressed: c.export,
        icon: const Icon(Icons.file_download_outlined, size: Desk.icon),
      ),
    ]);
    return LayoutBuilder(
      builder: (context, box) =>
          Desk.stackFilters(box.maxWidth, MediaQuery.textScalerOf(context))
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [search, tools],
            )
          : Row(
              spacing: Desk.inset,
              children: [
                Expanded(child: search),
                tools,
              ],
            ),
    );
  }
}

class _Notice extends LView<AcademicCalendarController> {
  const _Notice();
  @override
  Widget buildView(
    BuildContext context,
    AcademicCalendarController controller,
  ) {
    final c = controller;
    final t = context.t;
    return Semantics(
      liveRegion: true,
      child: DeskGroup([
        if (c.notice == CalendarNotice.incomplete)
          Text(
            t(
              'Année créée. Ajoutez les périodes manquantes dans son menu.',
              'Year created. Add the missing periods from its menu.',
            ),
          ),
        if (c.retryNeeded) ...[
          Text(
            c.notice == CalendarNotice.saved
                ? t(
                    'Enregistré. Actualisez le calendrier.',
                    'Saved. Refresh the calendar.',
                  )
                : t('Calendrier indisponible.', 'Calendar unavailable.'),
          ),
          TextButton(
            onPressed: c.busy ? null : c.retry,
            child: Text(t('Réessayer', 'Retry')),
          ),
        ] else if (c.notice == CalendarNotice.saved)
          Text(t('Calendrier mis à jour.', 'Calendar updated.'))
        else if (c.notice == CalendarNotice.exportFailed)
          Text(t('Échec de l’export.', 'Export failed.')),
      ]),
    );
  }
}

class _Year extends LView<AcademicCalendarController> {
  const _Year(this.year, {super.key});
  final CalendarRecord year;
  @override
  Widget buildView(
    BuildContext context,
    AcademicCalendarController controller,
  ) {
    final c = controller;
    final open = year.id == c.expanded;
    final periods = c.catalog!.forYear(year.id);
    final lang = Localizations.localeOf(context).languageCode;
    final date = DateFormat.yMMMd(lang);
    String day(String value) {
      final d = SchoolDates.civil(value);
      return d == null ? value : date.format(d);
    }

    Widget row(CalendarRecord item) {
      final year = item.yearId == null;
      final details = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Desk.micro,
        children: [
          Text(
            item.name,
            style: year ? context.type.titleMedium : context.type.titleSmall,
          ),
          Text(
            '${day(item.start)} – ${day(item.end)}',
            style: context.type.bodySmall?.copyWith(
              color: context.colors.onSurfaceVariant,
            ),
          ),
        ],
      );
      final status = DeskStatus(
        _status(context, item.status),
        tone: item.status == 'published' ? DeskTone.success : DeskTone.neutral,
      );
      final content = LayoutBuilder(
        builder: (ctx, box) =>
            box.maxWidth < Desk.search ||
                MediaQuery.textScalerOf(ctx).scale(14) > 16
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: Desk.related,
                children: [details, status],
              )
            : Row(
                spacing: Desk.inset,
                children: [
                  Expanded(child: details),
                  status,
                ],
              ),
      );
      final menu = _menu(context, c, item);
      return Row(
        children: [
          if (year)
            Expanded(
              child: Semantics(
                expanded: open,
                button: true,
                child: InkWell(
                  onTap: () => c.toggle(item.id),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: Desk.inset),
                    child: Row(
                      children: [
                        Icon(
                          open ? Icons.expand_more : Icons.chevron_right,
                          size: Desk.icon,
                        ),
                        const SizedBox(width: Desk.related),
                        Expanded(child: content),
                      ],
                    ),
                  ),
                ),
              ),
            )
          else
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: Desk.inset),
                child: content,
              ),
            ),
          ?menu,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 1),
        row(year),
        if (open)
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: Desk.icon + Desk.related,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (periods.isEmpty)
                  Text(context.t('Aucune période.', 'No periods yet.')),
                for (final period in periods) ...[
                  const Divider(height: 1),
                  row(period),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget? _menu(
    BuildContext context,
    AcademicCalendarController c,
    CalendarRecord row,
  ) {
    final options = c.actions(row);
    if (options.isEmpty) return null;
    final items = <Widget>[];
    var firstEnabled = true;
    for (final action in options) {
      final issue = c.catalog!.locked((action: action, id: row.id));
      if (issue == CalendarIssue.archived) {
        return Tooltip(
          message: issueText(context, CalendarIssue.archived),
          child: SizedBox.square(
            dimension: Desk.target,
            child: Icon(
              Icons.lock_outline,
              size: Desk.icon,
              color: context.colors.onSurfaceVariant,
            ),
          ),
        );
      }
      items.add(
        MenuItemButton(
          autofocus: firstEnabled && issue == null,
          onPressed: issue != null ? null : () => c.open(action, row.id),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: Desk.sidebar),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  actionTitle(context, action),
                  style: issue == null && action.destructive
                      ? TextStyle(color: context.colors.error)
                      : null,
                ),
                if (issue != null)
                  Text(
                    issueText(context, issue),
                    style: context.type.bodySmall?.copyWith(
                      color: context.colors.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      if (issue == null) firstEnabled = false;
    }
    final disabled = c.busy || c.retryNeeded;
    final label = context.t(
      'Actions pour ${row.name}',
      'Actions for ${row.name}',
    );
    return MenuAnchor(
      onOpen: Tooltip.dismissAllToolTips,
      childFocusNode: c.anchor(row.id),
      menuChildren: items,
      builder: (_, menu, _) => IconButton(
        focusNode: c.anchor(row.id),
        tooltip: menu.isOpen ? null : label,
        icon: Icon(
          Icons.more_horiz,
          size: Desk.icon,
          semanticLabel: menu.isOpen ? label : null,
        ),
        onPressed: disabled ? null : () => c.toggleMenu(menu),
      ),
    );
  }
}

String _status(BuildContext context, String value) => value == 'archived'
    ? context.t('Archivée', 'Archived')
    : context.status(value);

import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/models/school_today.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'attendance_writer.dart';
import 'daily_attendance_controller.dart';
import 'register.dart';

class DailyAttendancePage extends LScopedView<DailyAttendanceController> {
  const DailyAttendancePage({super.key});
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<DailyAttendanceController>(
        () => DailyAttendanceController(scope.find<AppShellController>()),
      );
  @override
  Widget buildView(BuildContext context, DailyAttendanceController controller) {
    final c = controller, t = context.t, language = context.labels.language;
    String date(String day) => SchoolDates.displayDate(day, language);
    final row = c.selected;
    final detail = c.id != null || c.creating;
    final title = c.creating
        ? t('Nouvel appel', 'New roll call')
        : row != null
        ? date(row['date'])
        : t('Appel quotidien', 'Daily attendance');
    final page = StaffScrollPage(
      key: ValueKey((c.id, c.creating)),
      child: DeskPage(
        title: detail ? title : null,
        primary: detail
            ? IconButton(
                onPressed: c.close,
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                icon: const Icon(Icons.close),
              )
            : null,
        body: result(context, c, (data) {
          if (c.creating || row != null) {
            return AttendanceRegister(
              Occurrence.daily(c.group, row?['date'] ?? schoolToday(c.work)),
              key: ValueKey((c.group, c.id, c.creating)),
              creating: c.creating,
              writable: c.daily,
              writer: c.writer,
              onSaved: c.saved,
            );
          }
          if (c.id != null) {
            return DeskEmpty(t('Journée introuvable', 'Day not found'));
          }
          return const _Days();
        }),
      ),
    );
    return detail
        ? StaffReveal(
            kind: StaffPresentation.task,
            onDismiss: c.close,
            child: page,
          )
        : page;
  }
}

class _Days extends LView<DailyAttendanceController> {
  const _Days();
  @override
  Widget buildView(BuildContext context, DailyAttendanceController c) {
    final t = context.t, language = context.labels.language;
    final labels = {
      'all': t('Tous', 'All'),
      'marked': t('Complet', 'Complete'),
      'partial': t('En cours', 'Partial'),
      'unmarked': t('Non pointé', 'Unmarked'),
    };
    final days = c.matching;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        DeskCollectionToolbar(
          resetLabel: t('Réinitialiser les filtres', 'Reset filters'),
          reset: (c.completion == 'all' ? 0 : 1) > 0
              ? () => c.filter('all')
              : null,
          filter: DeskFilterMenu(
            label: t('Filtrer', 'Filter'),
            active: c.completion == 'all' ? 0 : 1,
            children: [
              for (final key in completions)
                MenuItemButton(
                  onPressed: () => c.filter(key),
                  leadingIcon: Icon(c.completion == key ? Icons.check : null),
                  child: Text(labels[key]!),
                ),
            ],
          ),
          summary: context.labels.resultCount(days.length),
          primary: c.canCreate
              ? FilledButton.icon(
                  onPressed: c.create,
                  icon: const Icon(Icons.add, size: Desk.icon),
                  label: Text(t('Faire l’appel', 'Take attendance')),
                )
              : null,
        ),
        if (c.busy) const LinearProgressIndicator(),
        if (c.failed)
          Text(
            t(
              'Impossible de produire la feuille. Réessayez.',
              'Could not issue the sheet. Try again.',
            ),
          ),
        if (days.isEmpty)
          DeskEmpty(t('Aucune journée trouvée', 'No matching days')),
        for (final day in days) ...[
          const Divider(height: 1),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => c.open(day),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: Desk.related),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: Desk.related,
                      children: [
                        Text(
                          SchoolDates.displayDate(day['date'], language),
                          style: context.type.titleMedium,
                        ),
                        Text(
                          "${labels[c.progress(day)]} · ${day['recordedCount']} / ${c.total}",
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: t('Feuille de présence PDF', 'Attendance sheet PDF'),
                onPressed: c.busy ? null : () => c.export(day, language),
                icon: Icon(
                  c.issued == day['id']
                      ? Icons.check
                      : Icons.picture_as_pdf_outlined,
                  size: Desk.icon,
                ),
              ),
              IconButton(
                tooltip: t('Ouvrir la journée', 'Open day'),
                onPressed: () => c.open(day),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/class_context.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/features/period_grid/period_definition.dart';
import 'package:edaya_staff/features/school_profile/timetable/school_timetable_controller.dart'
    show ScheduleRule, Span;
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'generation_controller.dart';

part 'planner_subjects.dart';
part 'planner_options.dart';
part 'planner_review.dart';

class SchoolTimetablePlanner extends LScopedView<GenerationController> {
  const SchoolTimetablePlanner({
    super.key,
    required this.work,
    required this.close,
  });
  final Workspace work;
  final VoidCallback close;
  @override
  List<Object?> get args => [work];
  @override
  void onConfigureScope(LevitScope scope) => scope.put<GenerationController>(
    () => GenerationController(scope.find<AppShellController>(), work, close),
  );
  @override
  Widget buildView(BuildContext context, GenerationController controller) {
    final c = controller, t = context.t;
    if (!c.canLoad) {
      return DeskEmpty(
        t('Année scolaire indisponible.', 'Academic year unavailable.'),
        action: TextButton(onPressed: close, child: Text(t('Retour', 'Back'))),
      );
    }
    return StaffScrollPage(
      key: ValueKey((c.review, c.setup, c.stale)),
      child: DeskPage(
        title: t('Générer les emplois du temps', 'Generate timetables'),
        primary: TextButton.icon(
          icon: const Icon(Icons.arrow_back),
          onPressed: c.busy ? null : close,
          label: Text(t('Outils', 'Tools')),
        ),
        body: result(context, c, (data) {
          if (c.stale || !c.setup || c.review) return const _Review();
          if (data.classes.isEmpty) {
            return DeskEmpty(
              t(
                'Aucune classe disponible cette année.',
                'No classes available for this year.',
              ),
            );
          }
          final invalid = c.invalidSubject;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.inset,
            children: [
              if (!c.defaults) ...[
                const _Range(),
                DeskGroup([
                  FilledButton.icon(
                    icon: const Icon(Icons.arrow_forward),
                    onPressed: c.ready ? () => c.preview(true) : null,
                    label: Text(t('Vérifier la sélection', 'Review selection')),
                  ),
                  Text(
                    t(
                      'Classes · ${c.selected.length} sur ${data.classes.length}',
                      'Classes · ${c.selected.length} of ${data.classes.length}',
                    ),
                  ),
                ]),
                if (c.selected.isEmpty)
                  Text(
                    t(
                      'Sélectionnez au moins une classe.',
                      'Select at least one class.',
                    ),
                    style: TextStyle(color: context.colors.error),
                  ),
                if (!c.validRange)
                  Text(
                    t(
                      'Choisissez des dates dans l’année scolaire, dans l’ordre.',
                      'Choose dates in order within the academic year.',
                    ),
                    style: TextStyle(color: context.colors.error),
                  ),
                if (!c.rulesValid)
                  Text(
                    t(
                      'Vérifiez l’écart minimal dans les règles.',
                      'Check the minimum gap in Rules.',
                    ),
                    style: TextStyle(color: context.colors.error),
                  ),
                if (invalid != null)
                  Text(
                    t(
                      'Vérifiez les valeurs de ${invalid['name']} · ${c.label(invalid['classGroupId'])}.',
                      'Check ${catalogLabel(invalid['name'], 'en')} · ${c.label(invalid['classGroupId'])}.',
                    ),
                    style: TextStyle(color: context.colors.error),
                  ),
                DeskTabs(
                  values: {
                    'subjects': t(
                      'Classes et matières',
                      'Classes and subjects',
                    ),
                    'periods': t('Créneaux préférés', 'Preferred slots'),
                    'advanced': t('Règles', 'Rules'),
                  },
                  selected: c.panel,
                  onSelected: c.selectPanel,
                ),
              ],
              switch (c.panel) {
                'advanced' => const _Rules(),
                'periods' => const _Slots(),
                _ => const _Classes(),
              },
            ],
          );
        }),
      ),
    );
  }
}

class _Range extends LView<GenerationController> {
  const _Range();
  @override
  Widget buildView(BuildContext context, GenerationController controller) {
    final c = controller, t = context.t;
    Widget pick(String name, String label) => OutlinedButton.icon(
      icon: const Icon(Icons.calendar_today_outlined, size: Desk.icon),
      label: Text(
        '$label · ${SchoolDates.displayDate(c.value(name), context.labels.language)}',
      ),
      onPressed: () async => c.date(
        name,
        await showDatePicker(
          context: context,
          initialDate: SchoolDates.parse(c.value(name)),
          firstDate: SchoolDates.parse(c.yearStart)!,
          lastDate: SchoolDates.parse(c.yearEnd)!,
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Desk.related,
      children: [
        DeskGroup([
          pick('start', t('Du', 'From')),
          pick('end', t('Au', 'To')),
          PopupMenuButton<Json>(
            onSelected: (v) => c.range(v.isEmpty ? null : v),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: const {},
                child: Text(t('Année entière', 'Full year')),
              ),
              for (final term in c.periods)
                PopupMenuItem(
                  value: term,
                  child: Text(term['name'] ?? term['label'] ?? ''),
                ),
            ],
            child: Padding(
              padding: const EdgeInsets.all(Desk.related),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      t('Choisir une période', 'Choose term'),
                      style: TextStyle(color: context.colors.primary),
                    ),
                  ),
                  Icon(Icons.expand_more, color: context.colors.primary),
                ],
              ),
            ),
          ),
          if (c.data!.school['timeZone'] case final String zone)
            Text(zone, style: context.type.bodySmall),
        ]),
        DeskGroup([
          ChoiceChip(
            label: Text(t('Hebdomadaire', 'Weekly')),
            selected: c.mode == 'weekly',
            onSelected: (_) => c.change('mode', 'weekly'),
          ),
          ChoiceChip(
            label: Text(t('Flexible', 'Flexible')),
            selected: c.mode == 'free',
            onSelected: (_) => c.change('mode', 'free'),
          ),
          Text(
            c.mode == 'weekly'
                ? t('Même grille chaque semaine.', 'Repeat a weekly pattern.')
                : t(
                    'Les horaires peuvent varier chaque semaine.',
                    'Times may change between weeks.',
                  ),
            style: context.type.bodyMedium,
          ),
        ]),
      ],
    );
  }
}

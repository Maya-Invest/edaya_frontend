import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'period_copy.dart';
import 'period_definition.dart';
import 'period_editor.dart';
import 'period_grid_controller.dart';
import 'period_timeline.dart';

class PeriodGridPage extends LScopedView<PeriodGridController> {
  const PeriodGridPage(this.work, {super.key});
  final Workspace work;
  @override
  List<Object?> get args => [work];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<PeriodGridController>(
      () => PeriodGridController(
        work,
        scope.find<StaffSession>(),
        scope.find<StaffRouter>(),
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, PeriodGridController controller) {
    final c = controller;
    final t = context.t;
    if (!c.current) return Text(t('Accès refusé', 'Access denied'));
    final target = c.target;
    final year = c.year;
    final busy = c.saving;
    final edit = c.editable && year != null && c.ready;
    final issue = c.issue;
    return StaffLayers(
      dialog: target == null
          ? null
          : PeriodEditor(target, key: ValueKey(target)),
      onCancel: c.close,
      assistant:
          c.router.address.queryParameters['modal'] == 'period-def-wizard',
      child: SingleChildScrollView(
        child: DeskPage(
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.inset,
            children: [
              if (c.failed)
                DeskGroup([
                  Text(
                    t(
                      'Impossible de charger les créneaux.',
                      'Could not load slots.',
                    ),
                  ),
                  TextButton(
                    onPressed: c.load,
                    child: Text(t('Réessayer', 'Retry')),
                  ),
                ])
              else if (!c.ready)
                const LinearProgressIndicator()
              else if (year == null)
                Text(t('Aucune année scolaire.', 'No school year yet.'))
              else ...[
                DeskCollectionToolbar(
                  search: MenuAnchor(
                    childFocusNode: c.selectFocus,
                    menuChildren: [
                      for (final item in c.years)
                        MenuItemButton(
                          autofocus: item['id'] == c.yearId,
                          onPressed: () => c.selectYear(item['id']),
                          leadingIcon: Icon(
                            item['id'] == c.yearId ? Icons.check : null,
                            size: Desk.icon,
                          ),
                          child: Text(
                            "${item['name']} · ${context.status(item['status'])}",
                          ),
                        ),
                    ],
                    builder: (_, menu, _) => OutlinedButton(
                      focusNode: c.selectFocus,
                      onPressed: busy ? null : () => c.toggleMenu(menu),
                      child: Wrap(
                        spacing: Desk.related,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            "${year['name']} · ${context.status(year['status'])}",
                          ),
                          const Icon(
                            Icons.keyboard_arrow_down,
                            size: Desk.icon,
                          ),
                        ],
                      ),
                    ),
                  ),
                  filter: c.canShowWeekends
                      ? DeskQuickFilter(
                          label: t('Week-ends vides', 'Empty weekends'),
                          selected: c.weekends,
                          onPressed: busy
                              ? null
                              : () => c.showWeekends(!c.weekends),
                        )
                      : null,
                  summary: context.labels.resultCount(c.visible.length),
                  primary: edit
                      ? FilledButton.icon(
                          focusNode: c.addFocus,
                          icon: const Icon(Icons.add, size: Desk.icon),
                          onPressed: busy
                              ? null
                              : () => c.open(GridAction.slot),
                          label: Text(t('Ajouter un créneau', 'Add slot')),
                        )
                      : null,
                  menu: DeskCollectionMenu(
                    focusNode: c.setupFocus,
                    label: t('Actions du tableau', 'Table actions'),
                    commands: {
                      t('Actualiser', 'Refresh'): busy ? null : c.load,
                      if (edit)
                        t('Configuration rapide', 'Quick setup'): busy
                            ? null
                            : () => c.open(GridAction.wizard),
                    },
                  ),
                  resetLabel: t('Réinitialiser les filtres', 'Reset filters'),
                  reset: !busy && c.weekends
                      ? () => c.showWeekends(false)
                      : null,
                ),
                DeskGroup([
                  if (edit)
                    Tooltip(
                      triggerMode: TooltipTriggerMode.tap,
                      message: t(
                        'Tracez un créneau dans une zone libre. Faites glisser le créneau pour le déplacer, ou son bord inférieur pour le redimensionner. Sur écran tactile, maintenez avant de glisser. Au clavier, ↑ et ↓ ajustent la fin par pas de 5 min. Maj déplace le créneau. Entrée ouvre la fiche, Suppr propose la suppression.',
                        'Drag in a gap to create a slot. Drag a slot to move it or its lower edge to resize. On touchscreens, hold before dragging. ↑ and ↓ adjust the end by 5 minutes. Hold Shift to move. Enter opens a slot and Delete asks for confirmation.',
                      ),
                      child: const Icon(Icons.help_outline, size: Desk.icon),
                    ),
                ]),
                if (edit || issue != null)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      busy
                          ? t('Enregistrement…', 'Saving…')
                          : issue != null
                          ? issueLabel(
                              context,
                              issue,
                              conflict: c.conflict == null
                                  ? null
                                  : displaySlot(context, c.conflict!),
                              done: c.done,
                            )
                          : c.done > 0
                          ? t('Grille mise à jour.', 'Grid updated.')
                          : t(
                              'Sélectionnez un créneau pour le modifier.',
                              'Select a slot to edit it.',
                            ),
                      style: context.type.bodyMedium?.copyWith(
                        color: issue == null
                            ? context.colors.onSurfaceVariant
                            : context.colors.error,
                      ),
                    ),
                  ),
                if (c.visible.isEmpty)
                  Text(
                    t(
                      'Aucun créneau pour cette année.',
                      'No slots for this year.',
                    ),
                  ),
                PeriodTimeline(year['id']),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

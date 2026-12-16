import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'school_timetable_controller.dart';

class SchoolTimetableSettings extends LScopedView<SchoolTimetableController> {
  const SchoolTimetableSettings({
    required this.work,
    required this.school,
    required this.editing,
    required this.save,
    required this.cancel,
    super.key,
  });
  final Workspace work;
  final Json school;
  final bool editing;
  final Future<bool> Function(Json) save;
  final VoidCallback cancel;

  @override
  List<Object?> get args => [work, editing, editing ? school['id'] : school];

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => SchoolTimetableController(
        work,
        school,
        editing,
        scope.find<StaffSession>(),
        scope.find<StaffRouter>(),
        confirmDiscard,
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, SchoolTimetableController controller) {
    final c = controller;
    final t = context.t;
    if (!c.current) return const SizedBox.shrink();
    if (!c.editable) {
      return _columns([
        _fact(
          context,
          t('Mode de génération', 'Generation mode'),
          _mode(context, c.mode),
        ),
        _fact(context, _periodLabel(context), c.selected.length.toString()),
        for (final rule in ScheduleRule.values)
          _fact(
            context,
            _rule(context, rule),
            c.rule(rule) ? t('Oui', 'Yes') : t('Non', 'No'),
          ),
        for (final span in Span.values)
          _fact(context, _span(context, span), c.number(span).toString()),
      ]);
    }
    return CallbackShortcuts(
      bindings: {
        if (!c.saving) const SingleActivator(LogicalKeyboardKey.escape): cancel,
      },
      child: Focus(
        autofocus: true,
        skipTraversal: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Desk.inset,
          children: [
            Text(
              t('Mode de génération', 'Generation mode'),
              style: context.type.titleSmall,
            ),
            DeskGroup([
              for (final mode in ['weekly', 'free'])
                ChoiceChip(
                  label: Text(_mode(context, mode)),
                  selected: c.mode == mode,
                  onSelected: c.saving ? null : (_) => c.setMode(mode),
                ),
            ]),
            _columns([
              for (final rule in ScheduleRule.values)
                _check(
                  context,
                  _rule(context, rule),
                  c.rule(rule),
                  c.saving ? null : () => c.setRule(rule, !c.rule(rule)),
                ),
            ], gap: 0),
            _columns([
              for (final span in Span.values) _input(context, c, span),
            ], count: 3),
            const Divider(height: 1),
            const _PreferredPeriods(),
            if (c.failed)
              Semantics(
                liveRegion: true,
                child: Text(
                  t(
                    'Échec de l’enregistrement. Réessayez.',
                    'Could not save. Try again.',
                  ),
                  style: TextStyle(color: context.colors.error),
                ),
              ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: DeskGroup([
                TextButton(
                  onPressed: c.saving ? null : cancel,
                  child: Text(t('Annuler', 'Cancel')),
                ),
                FilledButton(
                  onPressed: c.canSave ? () => c.submit(save) : null,
                  child: Text(
                    c.saving
                        ? t('Enregistrement…', 'Saving…')
                        : t('Enregistrer', 'Save'),
                  ),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _columns(
  List<Widget> children, {
  int count = 2,
  double gap = Desk.inset,
}) => LayoutBuilder(
  builder: (context, box) {
    final columns =
        Desk.showGrid(box.maxWidth, count * 2, MediaQuery.textScalerOf(context))
        ? count
        : 1;
    final width = (box.maxWidth - (columns - 1) * Desk.inset) / columns;
    return Wrap(
      spacing: Desk.inset,
      runSpacing: gap,
      children: [
        for (final child in children) SizedBox(width: width, child: child),
      ],
    );
  },
);

Widget _fact(BuildContext context, String label, String value) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  spacing: Desk.micro,
  children: [
    Text(
      label,
      style: context.type.bodySmall?.copyWith(
        color: context.colors.onSurfaceVariant,
      ),
    ),
    Text(value, style: context.type.titleSmall),
  ],
);

Widget _check(
  BuildContext context,
  String label,
  bool selected,
  VoidCallback? change,
) => CheckboxListTile(
  contentPadding: EdgeInsets.zero,
  controlAffinity: ListTileControlAffinity.leading,
  title: Text(label, style: context.type.bodyMedium),
  value: selected,
  onChanged: change == null ? null : (_) => change(),
);

Widget _input(BuildContext context, SchoolTimetableController c, Span span) {
  final t = context.t;
  final label = _span(context, span);
  final error = c.number(span) == null
      ? c.tooLarge(span)
            ? t('Maximum de 4 294 967 295', 'Maximum of 4,294,967,295')
            : span == Span.gap
            ? t('Entier égal ou supérieur à 0', 'Whole number of 0 or more')
            : t('Entier égal ou supérieur à 1', 'Whole number of 1 or more')
      : span == Span.maximum && c.inverted
      ? t(
          'Le maximum doit être au moins égal au minimum.',
          'Maximum must be at least the minimum.',
        )
      : null;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Desk.related,
    children: [
      ExcludeSemantics(child: Text(label, style: context.type.bodyMedium)),
      Semantics(
        label: label,
        child: TextField(
          key: ValueKey(span.key),
          controller: c.inputs[span],
          enabled: !c.saving,
          keyboardType: TextInputType.number,
          onChanged: (text) => c.setNumber(span, text),
          decoration: InputDecoration(errorText: error, errorMaxLines: 5),
        ),
      ),
    ],
  );
}

class _PreferredPeriods extends LView<SchoolTimetableController> {
  const _PreferredPeriods();
  @override
  Widget buildView(BuildContext context, SchoolTimetableController controller) {
    final c = controller;
    final t = context.t;
    final state = c.periods;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.related,
      children: [
        DeskGroup([
          Text(_periodLabel(context), style: context.type.titleSmall),
          Visibility(
            visible: c.selected.isNotEmpty && state is LxSuccess<Choices>,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            child: TextButton(
              onPressed: c.saving ? null : c.clearPeriods,
              child: Text(t('Tout effacer', 'Clear all')),
            ),
          ),
        ]),
        if (state is LxError<Choices>)
          DeskGroup([
            Semantics(
              liveRegion: true,
              child: Text(
                t(
                  'Impossible de charger les créneaux. Vos choix sont conservés.',
                  'Could not load periods. Your selections are preserved.',
                ),
              ),
            ),
            TextButton(
              onPressed: c.saving ? null : c.load,
              child: Text(t('Réessayer', 'Retry')),
            ),
          ])
        else if (state is LxSuccess<Choices>) ...[
          if (c.unavailable > 0)
            Text(
              t(
                'Créneaux indisponibles conservés (${c.unavailable}). « Tout effacer » les retirera aussi.',
                'Unavailable periods kept (${c.unavailable}). Clear all removes these too.',
              ),
              style: context.type.bodySmall,
            ),
          if (state.value.isEmpty)
            Text(t('Aucun créneau défini.', 'No periods defined.')),
          for (final entry in state.value.entries) ...[
            _day(context, c, entry.key, entry.value),
            if (c.expanded == entry.key)
              _columns([
                for (final period in entry.value)
                  _check(
                    context,
                    period.label,
                    c.selected.contains(period.id),
                    c.saving ? null : () => c.togglePeriod(period.id),
                  ),
              ], gap: 0),
          ],
        ] else
          const LinearProgressIndicator(),
      ],
    );
  }

  Widget _day(
    BuildContext context,
    SchoolTimetableController c,
    Day day,
    List<Period> periods,
  ) {
    final open = c.expanded == day;
    final year = c.years[day.year];
    return Semantics(
      expanded: open,
      child: TextButton(
        onPressed: () => c.toggleDay(day),
        child: Row(
          children: [
            Icon(open ? Icons.expand_less : Icons.expand_more, size: Desk.icon),
            const SizedBox(width: Desk.related),
            Expanded(
              child: Text(
                [
                  _weekday(context, day.weekday),
                  if (year != null && c.years.length > 1) year,
                ].join(' · '),
              ),
            ),
            Text(
              '${c.count(periods)} / ${periods.length}',
              style: context.type.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

String _weekday(BuildContext context, String key) => switch (key) {
  'monday' => context.t('Lundi', 'Monday'),
  'tuesday' => context.t('Mardi', 'Tuesday'),
  'wednesday' => context.t('Mercredi', 'Wednesday'),
  'thursday' => context.t('Jeudi', 'Thursday'),
  'friday' => context.t('Vendredi', 'Friday'),
  'saturday' => context.t('Samedi', 'Saturday'),
  'sunday' => context.t('Dimanche', 'Sunday'),
  _ => key,
};

String _mode(BuildContext context, String mode) => mode == 'free'
    ? context.t('Flexible', 'Flexible')
    : context.t('Hebdomadaire', 'Weekly');
String _periodLabel(BuildContext context) =>
    context.t('Créneaux préférés', 'Preferred periods');
String _rule(BuildContext context, ScheduleRule rule) => switch (rule) {
  ScheduleRule.conflicts => context.t(
    'Refuser les conflits d’horaires',
    'Reject schedule conflicts',
  ),
  ScheduleRule.workload => context.t(
    'Exiger la totalité du volume horaire',
    'Require the full subject workload',
  ),
  ScheduleRule.breaks => context.t(
    'Exclure les récréations',
    'Exclude break periods',
  ),
  ScheduleRule.unassigned => context.t(
    'Autoriser les créneaux sans enseignant affecté',
    'Allow periods without an assigned teacher',
  ),
  ScheduleRule.homeroom => context.t(
    'Utiliser le professeur principal si nécessaire',
    'Use the homeroom teacher when needed',
  ),
};
String _span(BuildContext context, Span field) => switch (field) {
  Span.gap => context.t(
    'Écart min. en jours · même matière',
    'Min. days apart for the same subject',
  ),
  Span.minimum => context.t(
    'Minimum de créneaux consécutifs',
    'Minimum consecutive periods',
  ),
  Span.maximum => context.t(
    'Maximum de créneaux consécutifs',
    'Maximum consecutive periods',
  ),
};

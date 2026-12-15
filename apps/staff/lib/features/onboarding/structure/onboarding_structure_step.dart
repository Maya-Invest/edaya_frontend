import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/features/onboarding/data/dataset_catalog.dart';
import 'package:edaya_staff/features/onboarding/data/provision_inputs.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'onboarding_structure_controller.dart';

class OnboardingStructureStep
    extends LScopedView<OnboardingStructureController> {
  const OnboardingStructureStep({
    super.key,
    required this.catalog,
    required this.templates,
    required this.levels,
    required this.onChanged,
    required this.onContinue,
    required this.onBack,
  });

  final DatasetCatalog catalog;
  final List<String> templates;
  final List<LevelInput> levels;
  final void Function(List<String>, List<LevelInput>) onChanged;
  final VoidCallback onContinue, onBack;

  @override
  List<Object?> get args => [catalog];

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<OnboardingStructureController>(
      () => OnboardingStructureController(
        catalog,
        templates,
        levels,
        onChanged,
        onContinue,
        onBack,
      ),
    );
  }

  @override
  Widget buildView(
    BuildContext context,
    OnboardingStructureController controller,
  ) {
    final t = context.t;
    final c = controller;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        Text(
          t(
            'Sélectionnez les cycles proposés par votre école, puis ajoutez les classes par niveau.',
            'Select the programs your school offers, then add classes to each grade.',
          ),
        ),
        for (final template in c.catalog.templates) ...[
          const Divider(height: 1),
          CheckboxListTile(
            key: ValueKey('template-${template.id}'),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(template.label, style: context.type.titleMedium),
            value: c.selected(template),
            onChanged: template.gradeLevels.isEmpty
                ? null
                : (enabled) => c.toggle(template, enabled),
          ),
          if (c.selected(template))
            for (final grade in template.gradeLevels)
              _GradeRow(grade, key: ValueKey('level-${grade.id}')),
        ],
        const Divider(height: Desk.group),
        Semantics(
          liveRegion: true,
          child: Wrap(
            spacing: Desk.group,
            children: [
              Text(
                t(
                  '${c.levelCount} niveau${c.levelCount == 1 ? '' : 'x'}',
                  '${c.levelCount} grade${c.levelCount == 1 ? '' : 's'}',
                ),
                style: context.type.titleSmall,
              ),
              Text(
                '${c.classCount} ${c.classCount == 1 ? t('classe', 'class') : 'classes'}',
                style: context.type.titleSmall,
              ),
            ],
          ),
        ),
        if (c.classCount == 0)
          Text(
            t(
              'Ajoutez au moins une classe pour continuer.',
              'Add at least one class to continue.',
            ),
            style: context.type.bodySmall,
          ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: Desk.related,
          runSpacing: Desk.related,
          children: [
            OutlinedButton(
              onPressed: c.onBack,
              child: Text(t('Retour', 'Back')),
            ),
            FilledButton(
              key: const ValueKey('structure-continue'),
              onPressed: c.ready ? c.next : null,
              child: Text(t('Continuer', 'Continue')),
            ),
          ],
        ),
      ],
    );
  }
}

class _GradeRow extends LView<OnboardingStructureController> {
  const _GradeRow(this.grade, {super.key});
  final DatasetLevel grade;
  @override
  Widget buildView(
    BuildContext context,
    OnboardingStructureController controller,
  ) {
    final c = controller;
    final t = context.t;
    final level = c.level(grade);
    final active = level.classCount > 0;
    final label = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Desk.micro,
      children: [
        Text(grade.name, style: context.type.titleSmall),
        if (active) Text(c.preview(grade), style: context.type.bodySmall),
      ],
    );
    final count = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          key: ValueKey('remove-${grade.id}'),
          tooltip: t(
            'Retirer une classe · ${grade.name}',
            'Remove a class · ${grade.name}',
          ),
          onPressed: active ? () => c.adjust(grade, -1) : null,
          icon: const Icon(Icons.remove),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: Desk.section),
          child: Text(
            '${level.classCount}',
            textAlign: TextAlign.center,
            semanticsLabel: t(
              '${level.classCount} classes · ${grade.name}',
              '${level.classCount} classes · ${grade.name}',
            ),
          ),
        ),
        IconButton(
          key: ValueKey('add-${grade.id}'),
          tooltip: t(
            'Ajouter une classe · ${grade.name}',
            'Add a class · ${grade.name}',
          ),
          onPressed: level.classCount < OnboardingStructureController.maxClasses
              ? () => c.adjust(grade, 1)
              : null,
          icon: const Icon(Icons.add),
        ),
      ],
    );
    final scaled = MediaQuery.textScalerOf(context).scale(14) > 16;
    final modeControls = DeskGroup([
      if (active)
        for (final mode in OnboardingStructureController.modes)
          ChoiceChip(
            key: ValueKey('$mode-${grade.id}'),
            tooltip: mode == 'numerical'
                ? t('Numérotation · ${grade.name}', 'Numbers · ${grade.name}')
                : t('Lettres · ${grade.name}', 'Letters · ${grade.name}'),
            label: Text(mode == 'numerical' ? '1, 2…' : 'A, B…'),
            selected: level.classNamingMode == mode,
            onSelected: (_) => c.setMode(grade, mode),
          ),
    ]);
    final capacity = SizedBox(
      width: scaled ? 260 : 164,
      child: TextFormField(
        key: ValueKey('capacity-${grade.id}'),
        initialValue: '${level.capacity}',
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onChanged: (value) => c.setCapacity(grade, value),
        decoration: InputDecoration(
          labelText: t('Places par classe', 'Seats per class'),
          errorText: !active || level.capacity > 0
              ? null
              : t('Minimum 1', 'At least 1'),
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, box) {
        if (!scaled && box.maxWidth >= 740) {
          return Row(
            spacing: Desk.group,
            children: [
              Expanded(child: label),
              count,
              SizedBox(width: 184, child: modeControls),
              capacity,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Desk.related,
          children: [
            if (scaled || box.maxWidth < 360) ...[
              label,
              count,
            ] else
              Row(
                spacing: Desk.related,
                children: [
                  Expanded(child: label),
                  count,
                ],
              ),
            Wrap(
              spacing: Desk.inset,
              runSpacing: Desk.group,
              children: [if (active) modeControls, capacity],
            ),
          ],
        );
      },
    );
  }
}

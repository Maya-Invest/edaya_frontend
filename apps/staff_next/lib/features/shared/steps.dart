import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import 'stages.dart';

/// One step of a piece of work. It can be opened again when [onTap] is given.
typedef FlowStep = ({String label, VoidCallback? onTap});

/// A whole page that takes one step at a time: the steps stay in sight above,
/// the way forward and the way back stay in sight below.
class StepPage extends StatelessWidget {
  const StepPage({
    super.key,
    required this.title,
    required this.steps,
    required this.at,
    required this.child,
    this.question,
    this.help,
    this.description,
    this.actions = const [],
    this.above,
    this.back,
    this.next = const [],
    this.why,
    this.panel,
    this.onClosePanel,
  });

  final String title;
  final String? description;
  final List<Widget> actions;
  final List<FlowStep> steps;
  final int at;

  /// What this step asks, and what to know before answering.
  final String? question, help;
  final Widget child;
  final Widget? above, panel;
  final VoidCallback? back, onClosePanel;
  final List<Widget> next;

  /// Why the way forward is closed, or what it leads to.
  final String? why;

  @override
  Widget build(BuildContext context) => Workbench(
    title: title,
    description: description,
    actions: actions,
    above: above,
    panel: panel,
    onClosePanel: onClosePanel,
    panelWidth: 520,
    maxWidth: 960,
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Rail(steps, at),
        const SizedBox(height: Gap.lg),
        Expanded(
          child: SingleChildScrollView(
            key: ValueKey(at),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (question != null)
                  Semantics(header: true, child: Text(question!, style: context.type.titleLarge)),
                if (help != null)
                  Padding(
                    padding: const EdgeInsets.only(top: Gap.xs),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: Text(help!, style: context.type.bodySmall),
                    ),
                  ),
                if (question != null) const SizedBox(height: Gap.lg),
                child,
                const SizedBox(height: Gap.xl),
              ],
            ),
          ),
        ),
        if (back != null || next.isNotEmpty)
          Container(
            padding: const EdgeInsets.only(top: Gap.md),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: context.ed.line)),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: Gap.lg,
              runSpacing: Gap.sm,
              children: [
                if (back == null)
                  const SizedBox.shrink()
                else
                  OutlinedButton(onPressed: back, child: Text(context.t('Previous', 'Précédent'))),
                Wrap(
                  spacing: Gap.md,
                  runSpacing: Gap.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (why != null) Text(why!, style: context.type.bodySmall),
                    ...next,
                  ],
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

/// The numbered steps. On a narrow page only the current one is named.
class _Rail extends StatelessWidget {
  const _Rail(this.steps, this.at);
  final List<FlowStep> steps;
  final int at;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (box.maxWidth < 150 * steps.length || largeText(context)) {
        return Stages([for (final step in steps) step.label], at);
      }
      final c = context.ed;
      return Row(
        children: [
          for (final (i, step) in steps.indexed) ...[
            if (i > 0)
              Expanded(
                child: Container(
                  height: 2,
                  margin: const EdgeInsets.symmetric(horizontal: Gap.sm),
                  color: i <= at ? c.primary : c.line,
                ),
              ),
            Semantics(
              button: step.onTap != null && i != at,
              selected: i == at,
              label: context.t(
                'Step ${i + 1} of ${steps.length}: ${step.label}',
                'Étape ${i + 1} sur ${steps.length} : ${step.label}',
              ),
              excludeSemantics: true,
              onTap: i == at ? null : step.onTap,
              child: InkWell(
                borderRadius: BorderRadius.circular(99),
                onTap: i == at ? null : step.onTap,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(4, 4, 10, 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i == at ? c.primary : c.surface,
                          border: Border.all(color: i <= at ? c.primary : c.outline),
                        ),
                        child: i < at
                            ? Icon(Icons.check, size: 16, color: c.primary)
                            : Text(
                                '${i + 1}',
                                style: context.type.labelMedium!.copyWith(
                                  color: i == at
                                      ? Theme.of(context).colorScheme.onPrimary
                                      : c.muted,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                      const SizedBox(width: Gap.sm),
                      Text(
                        step.label,
                        style: context.type.labelLarge!.copyWith(
                          color: i == at ? c.ink : c.muted,
                          fontWeight: i == at ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      );
    },
  );
}

/// One answer among a few, each with what it means.
class ChoiceRows<T> extends StatelessWidget {
  const ChoiceRows({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
  });
  final T value;
  final Map<T, (String label, String? detail)> options;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final MapEntry(:key, value: (label, detail)) in options.entries)
          Semantics(
            inMutuallyExclusiveGroup: true,
            checked: key == value,
            enabled: onChanged != null,
            child: InkWell(
              borderRadius: BorderRadius.circular(Corner.control),
              onTap: onChanged == null || key == value ? null : () => onChanged!(key),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: Gap.sm),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      key == value ? Icons.radio_button_checked : Icons.radio_button_off,
                      size: 20,
                      color: key == value ? c.primary : c.outline,
                    ),
                    const SizedBox(width: Gap.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(label, style: context.type.titleSmall),
                          if (detail != null) Text(detail, style: context.type.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The main work of a step, with what helps beside it when there is room.
class WithAside extends StatelessWidget {
  const WithAside({super.key, required this.child, required this.aside});
  final Widget child;
  final List<Widget> aside;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final help = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Gap.lg,
        children: aside,
      );
      return box.maxWidth < 820
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Gap.lg,
              children: [child, help],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: child),
                const SizedBox(width: Gap.lg),
                SizedBox(width: 364, child: help),
              ],
            );
    },
  );
}

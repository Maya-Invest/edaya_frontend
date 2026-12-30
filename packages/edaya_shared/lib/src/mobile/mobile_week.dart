import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../app/edaya_tokens.g.dart';
import '../l10n/l10n_extension.dart';
import 'mobile_theme.dart';

/// What a day of the week holds.
enum MobileDayMark { none, lessons, assessment, closed }

/// The week on the navy frame. A mark under each date shows where the week is
/// busy, so an empty day is not opened for nothing.
class MobileWeekStrip extends StatelessWidget {
  const MobileWeekStrip({
    super.key,
    required this.days,
    required this.selected,
    required this.today,
    required this.markOf,
    required this.onSelected,
    required this.onPreviousWeek,
    required this.onNextWeek,
    required this.onPickDate,
    required this.pickDateLabel,
    required this.markLabel,
  });

  final List<DateTime> days;
  final DateTime selected, today;
  final MobileDayMark Function(DateTime) markOf;
  final String? Function(MobileDayMark) markLabel;
  final ValueChanged<DateTime> onSelected;
  final VoidCallback onPreviousWeek, onNextWeek, onPickDate;
  final String pickDateLabel;

  @override
  Widget build(BuildContext context) {
    final colors = MobileColors.of(context);
    final text = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).languageCode;
    final first = days.first, last = days.last;
    final range = first.month == last.month
        ? DateFormat.yMMMM(locale).format(first)
        : '${DateFormat.MMM(locale).format(first)} – ${DateFormat.yMMM(locale).format(last)}';
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Tooltip(
                  message: pickDateLabel,
                  child: Semantics(
                    button: true,
                    child: InkWell(
                      onTap: onPickDate,
                      borderRadius: BorderRadius.circular(MobileCorner.control),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                toBeginningOfSentenceCase(range),
                                style: text.titleLarge?.copyWith(
                                  fontSize: MobileText.section,
                                  color: colors.onFrame,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              Icons.expand_more,
                              size: 20,
                              color: colors.onFrameMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: context.tr.tooltipPreviousWeek,
              color: colors.onFrame,
              onPressed: onPreviousWeek,
              icon: const Icon(Icons.chevron_left),
            ),
            IconButton(
              tooltip: context.tr.tooltipNextWeek,
              color: colors.onFrame,
              onPressed: onNextWeek,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        LayoutBuilder(
          builder: (context, box) {
            // Dates never shrink: large text scrolls the week instead.
            final width = math.max(
              44.0 * math.max(1, MediaQuery.textScalerOf(context).scale(1)),
              box.maxWidth / days.length,
            );
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final day in days)
                    SizedBox(
                      width: width,
                      child: _Day(
                        day: day,
                        selected: DateUtils.isSameDay(day, selected),
                        today: DateUtils.isSameDay(day, today),
                        mark: markOf(day),
                        markLabel: markLabel(markOf(day)),
                        onTap: () => onSelected(day),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({
    required this.day,
    required this.selected,
    required this.today,
    required this.mark,
    required this.markLabel,
    required this.onTap,
  });

  final DateTime day;
  final bool selected, today;
  final MobileDayMark mark;
  final String? markLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = MobileColors.of(context);
    final text = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).languageCode;
    final ink = selected ? EdayaTokens.darkBackground : colors.onFrame;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: [
        MaterialLocalizations.of(context).formatFullDate(day),
        ?markLabel,
      ].join(', '),
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(MobileCorner.surface),
          child: Ink(
            decoration: BoxDecoration(
              color: selected ? colors.onFrame : null,
              borderRadius: BorderRadius.circular(MobileCorner.surface),
              border: today && !selected
                  ? Border.all(color: colors.frameAccent)
                  : null,
            ),
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  DateFormat.E(locale).format(day).replaceAll('.', ''),
                  style: text.labelMedium?.copyWith(
                    color: selected ? ink : colors.onFrameMuted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${day.day}',
                  style: text.titleMedium?.copyWith(color: ink),
                ),
                const SizedBox(height: 5),
                Container(
                  width: mark == MobileDayMark.assessment ? 14 : 5,
                  height: 5,
                  decoration: BoxDecoration(
                    color: switch (mark) {
                      MobileDayMark.none => null,
                      MobileDayMark.lessons =>
                        selected
                            ? EdayaTokens.lightPrimary
                            : colors.frameAccent,
                      MobileDayMark.assessment =>
                        selected
                            ? EdayaTokens.lightHighlight
                            : MobileFrameTone.warn,
                      MobileDayMark.closed =>
                        selected
                            ? EdayaTokens.lightDestructive
                            : MobileFrameTone.danger,
                    },
                    borderRadius: BorderRadius.circular(MobileCorner.bar),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

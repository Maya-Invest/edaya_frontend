import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_datepicker/datepicker.dart';

import '../../routing/routes.dart';
import '../../session.dart';

String dateKey(DateTime day) => day.toIso8601String().substring(0, 10);

// Picker values are local civil dates. Never convert local midnight to UTC.
class DateRangeDialog extends StatefulWidget {
  const DateRangeDialog(this.session, this.from, this.to, {super.key});
  final AdminSession session;
  final DateTime? from;
  final DateTime? to;

  @override
  State<DateRangeDialog> createState() => _DateRangeDialogState();
}

class _DateRangeDialogState extends State<DateRangeDialog> {
  late final today = DateUtils.dateOnly(DateTime.now().toUtc());
  late final initial =
      widget.from == null ||
          widget.to == null ||
          widget.from!.isAfter(widget.to!)
      ? null
      : PickerDateRange(
          DateUtils.dateOnly(widget.from!),
          DateUtils.dateOnly(widget.to!),
        );
  late PickerDateRange? selection = initial;
  late bool typing =
      initial == null && (widget.from != null || widget.to != null);
  late String from = widget.from == null ? '' : dateKey(widget.from!);
  late String to = widget.to == null ? '' : dateKey(widget.to!);
  String? error;

  void submitDates() {
    final t = widget.session.t;
    if ((from.isNotEmpty && filterDate(from) == null) ||
        (to.isNotEmpty && filterDate(to) == null)) {
      setState(
        () => error = t(
          'Enter a valid date (YYYY-MM-DD).',
          'Saisissez une date valide (AAAA-MM-JJ).',
        ),
      );
    } else if (to.isNotEmpty && from.compareTo(to) > 0) {
      setState(
        () => error = t(
          'The end date must be on or after the start date.',
          'La date de fin doit suivre ou égaler la date de début.',
        ),
      );
    } else {
      Navigator.pop(context, (from, to));
    }
  }

  void choose(PickerDateRange range) {
    final start = range.startDate!;
    final end = range.endDate ?? start;
    Navigator.pop(context, (dateKey(start), dateKey(end)));
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.session.t;
    final c = Theme.of(context).colorScheme;
    final start = selection?.startDate;
    final end = selection?.endDate ?? start;
    return AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
      title: Row(
        children: [
          Expanded(child: Text(t('Date range (UTC)', 'Période (UTC)'))),
          IconButton(
            tooltip: typing
                ? t('Show calendar', 'Afficher le calendrier')
                : t('Type dates', 'Saisir les dates'),
            icon: Icon(
              typing ? Icons.calendar_month_outlined : Icons.keyboard_outlined,
            ),
            onPressed: () => setState(() {
              if (!typing && start != null && end != null) {
                from = dateKey(start);
                to = dateKey(end);
              }
              if (typing) {
                final first = filterDate(from), last = filterDate(to);
                selection = first == null || last == null || first.isAfter(last)
                    ? null
                    : PickerDateRange(
                        DateUtils.dateOnly(first),
                        DateUtils.dateOnly(last),
                      );
              }
              typing = !typing;
              error = null;
            }),
          ),
        ],
      ),
      content: SizedBox(
        width: 416,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final (title, first, last) in [
                  (t('Today', 'Aujourd’hui'), 0, 0),
                  (t('Yesterday', 'Hier'), 1, 1),
                  (t('Last 7 days', '7 derniers jours'), 6, 0),
                  (t('Last 30 days', '30 derniers jours'), 29, 0),
                ])
                  ActionChip(
                    label: Text(title),
                    onPressed: () => choose(
                      PickerDateRange(
                        DateUtils.addDaysToDate(today, -first),
                        DateUtils.addDaysToDate(today, -last),
                      ),
                    ),
                  ),
              ],
            ),
            if (typing) ...[
              for (final first in [true, false])
                TextFormField(
                  initialValue: first ? from : to,
                  decoration: InputDecoration(
                    isDense: false,
                    floatingLabelBehavior: FloatingLabelBehavior.always,
                    labelText: first
                        ? t('From (UTC)', 'Du (UTC)')
                        : t('To (UTC)', 'Au (UTC)'),
                    hintText: t('YYYY-MM-DD', 'AAAA-MM-JJ'),
                  ),
                  onChanged: (value) {
                    if (first) {
                      from = value.trim();
                    } else {
                      to = value.trim();
                    }
                  },
                ),
              if (error != null) Text(error!, style: TextStyle(color: c.error)),
            ] else ...[
              SizedBox(
                height: 388,
                child: _Calendar(
                  initial: selection,
                  today: today,
                  onChanged: (value) => setState(() => selection = value),
                ),
              ),
              if (start != null && end != null)
                Text('${dateKey(start)} – ${dateKey(end)} UTC'),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t('Cancel', 'Annuler')),
        ),
        FilledButton(
          onPressed: typing
              ? submitDates
              : start == null
              ? null
              : () => choose(selection!),
          child: Text(t('Use dates', 'Choisir ces dates')),
        ),
      ],
    );
  }
}

/// Syncfusion 35.2.12 hardcodes English semantics on its navigation arrows.
/// Use localized Material buttons and leave the calendar header tappable.
class _Calendar extends StatefulWidget {
  const _Calendar({
    required this.initial,
    required this.today,
    required this.onChanged,
  });
  final PickerDateRange? initial;
  final DateTime today;
  final ValueChanged<PickerDateRange?> onChanged;

  @override
  State<_Calendar> createState() => _CalendarState();
}

class _CalendarState extends State<_Calendar> {
  final controller = DateRangePickerController();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final labels = MaterialLocalizations.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        SfDateRangePicker(
          controller: controller,
          backgroundColor: c.surface,
          selectionMode: DateRangePickerSelectionMode.range,
          monthViewSettings: const DateRangePickerMonthViewSettings(
            enableSwipeSelection: false,
          ),
          headerHeight: 48,
          headerStyle: DateRangePickerHeaderStyle(
            backgroundColor: c.primaryContainer,
            textStyle: theme.textTheme.titleSmall?.copyWith(
              color: c.onPrimaryContainer,
            ),
          ),
          initialDisplayDate: widget.initial?.startDate ?? widget.today,
          initialSelectedRange: widget.initial,
          startRangeSelectionColor: c.primary,
          endRangeSelectionColor: c.primary,
          rangeSelectionColor: c.primaryContainer,
          rangeTextStyle: TextStyle(color: c.onPrimaryContainer),
          selectionTextStyle: TextStyle(color: c.onPrimary),
          onSelectionChanged: (args) => widget.onChanged(args.value),
        ),
        PositionedDirectional(
          top: 0,
          end: 0,
          child: Row(
            children: [
              IconButton(
                tooltip: labels.previousPageTooltip,
                color: c.onPrimaryContainer,
                icon: const Icon(Icons.chevron_left),
                onPressed: () => controller.backward?.call(),
              ),
              IconButton(
                tooltip: labels.nextPageTooltip,
                color: c.onPrimaryContainer,
                icon: const Icon(Icons.chevron_right),
                onPressed: () => controller.forward?.call(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

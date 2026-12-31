import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/json.dart';
import '../../core/week.dart';
import 'school_events.dart';

/// The mark and colours of a kind of event: its soft ground, then its ink.
(IconData, Color, Color) kindLook(BuildContext context, EventKind kind) => switch (kind) {
  EventKind.holiday => (Icons.flag_outlined, context.ed.warnSoft, context.ed.warn),
  EventKind.vacation => (Icons.beach_access_outlined, context.ed.infoSoft, context.ed.info),
  EventKind.ceremony => (Icons.celebration_outlined, context.ed.tint, context.ed.onTint),
  EventKind.closure => (Icons.block_outlined, context.ed.dangerSoft, context.ed.danger),
};

/// The school year as an agenda: month after month, each event with its days
/// written large. It opens on the month people are in.
class Agenda extends StatefulWidget {
  const Agenda({
    super.key,
    required this.events,
    required this.today,
    required this.selectedId,
    required this.audienceOf,
    required this.onOpen,
    this.showToday = true,
  });

  final List<SchoolEvents> events;
  final String today;
  final String? selectedId;
  final String Function(SchoolEvents event) audienceOf;
  final ValueChanged<SchoolEvents> onOpen;

  /// Names the current month even when nothing happens in it.
  final bool showToday;

  @override
  State<Agenda> createState() => _AgendaState();
}

class _AgendaState extends State<Agenda> {
  final _here = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final at = _here.currentContext;
      if (at != null) Scrollable.ensureVisible(at);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final now = widget.today.substring(0, 7);
    final months = <String, List<SchoolEvents>>{};
    for (final e in widget.events) {
      (months[e.from.substring(0, 7)] ??= []).add(e);
    }
    if (widget.showToday) months.putIfAbsent(now, () => []);
    final keys = months.keys.toList()..sort();
    // Where the agenda opens: this month, or the next one with something in it.
    final here = keys.where((m) => m.compareTo(now) >= 0).firstOrNull;
    final names = DateFormat.yMMMM(context.lang.code);
    return SingleChildScrollView(
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final month in keys) ...[
                Padding(
                  key: month == here ? _here : null,
                  padding: EdgeInsets.only(top: month == keys.first ? 0 : Gap.xl, bottom: Gap.md),
                  child: _MonthRule(
                    toBeginningOfSentenceCase(names.format(dayOf('$month-01')!)),
                    note: month == now ? t('This month', 'Ce mois-ci') : null,
                  ),
                ),
                if (months[month]!.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: Gap.sm),
                    child: Text(
                      t('Nothing planned this month.', 'Rien de prévu ce mois-ci.'),
                      textAlign: TextAlign.center,
                      style: context.type.bodySmall,
                    ),
                  ),
                for (final e in months[month]!)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _EventCard(
                      e,
                      audience: widget.audienceOf(e),
                      selected: e.records.any((r) => r.id == widget.selectedId),
                      past: e.to.compareTo(widget.today) < 0,
                      now: e.covers(widget.today),
                      onTap: () => widget.onOpen(e),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A month's name set into a line across the page.
class _MonthRule extends StatelessWidget {
  const _MonthRule(this.name, {this.note});
  final String name;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final line = Expanded(child: Divider(height: 1, color: context.ed.line));
    return Row(
      children: [
        line,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.md),
          child: Semantics(
            header: true,
            child: Text.rich(
              TextSpan(
                text: name,
                style: context.type.titleMedium!.copyWith(fontFamily: 'Poppins'),
                children: [
                  if (note != null)
                    TextSpan(
                      text: '  $note',
                      style: context.type.labelSmall!.copyWith(color: context.ed.primary),
                    ),
                ],
              ),
            ),
          ),
        ),
        line,
      ],
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard(
    this.event, {
    required this.audience,
    required this.selected,
    required this.past,
    required this.now,
    required this.onTap,
  });
  final SchoolEvents event;
  final String audience;
  final bool selected, past, now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final c = context.ed;
    final several = event.from != event.to;
    final days = dayOf(event.to)!.difference(dayOf(event.from)!).inDays + 1;
    final (icon, soft, ink) = kindLook(context, event.kind);
    final kind = t(event.kind.label.$1, event.kind.label.$2);
    final place = event.first.opt('location');
    final notes = event.first.opt('description');
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? c.wash : c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Corner.surface),
          side: BorderSide(color: selected ? c.primary : c.line, width: selected ? 1.5 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: LayoutBuilder(
              builder: (context, box) {
                // The last day moves into the words when there is no room.
                final ends = several && box.maxWidth >= 460 && !largeText(context);
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _DayTile(
                      event.from,
                      label: ends ? t('Start', 'Début') : null,
                      faded: past,
                      now: now && !several,
                    ),
                    const SizedBox(width: Gap.lg),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: Gap.sm,
                            runSpacing: Gap.xs,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: soft,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(icon, size: 14, color: ink),
                                    const SizedBox(width: Gap.xs),
                                    Flexible(
                                      child: Text(
                                        kind,
                                        style: context.type.labelSmall!.copyWith(color: ink),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Text(audience, style: context.type.labelSmall),
                              if (now)
                                Text(
                                  t('Now', 'En ce moment'),
                                  style: context.type.labelSmall!.copyWith(
                                    color: c.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            event.title,
                            style: context.type.titleMedium!.copyWith(color: past ? c.muted : null),
                          ),
                          if (several || event.hours.isNotEmpty || place != null || !event.closed)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                [
                                  if (several && !ends)
                                    '${context.lang.day(event.from)} – ${context.lang.day(event.to)}',
                                  if (several) t('$days days', '$days jours'),
                                  if (event.hours.isNotEmpty) event.hours,
                                  ?place,
                                  if (!event.closed) t('Classes as usual', 'Cours maintenus'),
                                ].join(' · '),
                                style: context.type.bodySmall,
                              ),
                            ),
                          if (notes != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                notes,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: context.type.bodySmall,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (ends) ...[
                      const SizedBox(width: Gap.lg),
                      _DayTile(event.to, label: t('End', 'Fin'), faded: past),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// One day, written the way a wall calendar does.
class _DayTile extends StatelessWidget {
  const _DayTile(this.day, {this.label, this.faded = false, this.now = false});
  final String day;
  final String? label;
  final bool faded, now;

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    final date = dayOf(day)!;
    final code = context.lang.code;
    final small = context.type.labelSmall!.copyWith(color: now ? c.onPrimary : c.muted);
    return Semantics(
      label: context.lang.longDay(day),
      excludeSemantics: true,
      child: Container(
        width: 76 * MediaQuery.textScalerOf(context).scale(1).clamp(1, 1.6),
        constraints: const BoxConstraints(minHeight: 72),
        padding: const EdgeInsets.symmetric(vertical: Gap.sm),
        decoration: BoxDecoration(
          color: now ? c.primary : c.fill,
          borderRadius: BorderRadius.circular(Corner.control),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(label ?? DateFormat.E(code).format(date), style: small),
            Text(
              '${date.day}',
              style: context.type.headlineMedium!.copyWith(
                height: 1.15,
                fontFeatures: tabular,
                color: now
                    ? c.onPrimary
                    : faded
                    ? c.muted
                    : null,
              ),
            ),
            Text(DateFormat.MMM(code).format(date), style: small),
          ],
        ),
      ),
    );
  }
}

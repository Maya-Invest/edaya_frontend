import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';

import '../../app/guardian_words.dart';
import '../../app/when.dart';
import '../../features/calendar/models/calendar_session.dart';

/// A whole school day in order. Lessons already over stay, quieter; free time
/// between two lessons is named.
class LessonTimeline extends StatelessWidget {
  const LessonTimeline({
    super.key,
    required this.sessions,
    required this.now,
    required this.onOpen,
  });

  final List<CalendarSession> sessions;
  final DateTime now;
  final ValueChanged<CalendarSession> onOpen;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (index, session) in sessions.indexed) ...[
        if (index > 0)
          _Gap(session.startsAt.difference(sessions[index - 1].endsAt)),
        _Lesson(session: session, now: now, onOpen: onOpen),
      ],
    ],
  );
}

class _Gap extends StatelessWidget {
  const _Gap(this.length);

  final Duration length;

  @override
  Widget build(BuildContext context) {
    final minutes = length.inMinutes;
    if (minutes < 30) return const SizedBox(height: 8);
    final hours = minutes ~/ 60, rest = minutes % 60;
    final text = [
      if (hours > 0) '$hours h',
      if (rest > 0) '$rest min',
    ].join(' ');
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          SizedBox(width: _gutter(context)),
          Expanded(
            child: Text(
              words(context, '$text de pause', '$text break'),
              style: theme.textTheme.bodyMedium?.copyWith(
                fontSize: MobileText.detail,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Room for the hours, wider on a 12-hour clock.
double _gutter(BuildContext context) =>
    clockText(context, DateTime(2000, 1, 1, 22)).length > 5 ? 80 : 58;

class _Lesson extends StatelessWidget {
  const _Lesson({
    required this.session,
    required this.now,
    required this.onOpen,
  });

  final CalendarSession session;
  final DateTime now;
  final ValueChanged<CalendarSession> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = MobileColors.of(context);
    final large = mobileLargeText(context);
    final over = !session.endsAt.isAfter(now);
    final current = !over && !session.startsAt.isAfter(now);
    final accent = session.cancelled
        ? colors.neutral
        : session.assessment
        ? colors.warn
        : scheme.primary;
    final quiet = over || session.cancelled;
    final startStyle = theme.textTheme.titleMedium?.copyWith(
      fontSize: MobileText.row,
      color: quiet
          ? scheme.onSurfaceVariant
          : current
          ? scheme.primary
          : null,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final detail = theme.textTheme.bodyMedium?.copyWith(
      fontSize: MobileText.detail,
      height: 1.4,
      color: scheme.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final span = session.endsAt.difference(session.startsAt).inMinutes;
    final teacher = session.teacherName ?? '';
    final extra = [
      if (session.assessment && session.title != session.subject) session.title,
      if (teacher.isNotEmpty) teacher,
    ].join(' · ');
    final card = MobileCard(
      padding: EdgeInsets.zero,
      onTap: () => onOpen(session),
      color: quiet ? scheme.surface.withValues(alpha: .55) : null,
      borderColor: current ? scheme.primary : null,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 4,
              child: ColoredBox(
                color: quiet ? accent.withValues(alpha: .35) : accent,
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (large)
                      Text(
                        hoursText(context, session.startsAt, session.endsAt),
                        style: startStyle,
                      ),
                    Text(
                      session.subject,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontSize: MobileText.row,
                        color: quiet ? scheme.onSurfaceVariant : null,
                        decoration: session.cancelled
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    if (extra.isNotEmpty) Text(extra, style: detail),
                    if (session.assessment || session.cancelled || current) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (session.cancelled)
                            MobileStatus(
                              icon: Icons.event_busy_outlined,
                              label: words(context, 'Annulé', 'Cancelled'),
                            ),
                          if (current && !session.cancelled)
                            MobileStatus(
                              icon: Icons.play_circle_outline,
                              tone: MobileTone.info,
                              label: words(context, 'En cours', 'In progress'),
                            ),
                          if (session.assessment)
                            MobileStatus(
                              icon: Icons.fact_check_outlined,
                              tone: MobileTone.warning,
                              label: context.tr.timetableSessionKindAssessment,
                            ),
                        ],
                      ),
                    ],
                    if (current && !session.cancelled && span > 0) ...[
                      const SizedBox(height: 10),
                      MobileBar(
                        value:
                            now.difference(session.startsAt).inMinutes / span,
                        height: 4,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (over)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 12),
                child: Icon(
                  Icons.check,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                  semanticLabel: words(context, 'Terminé', 'Finished'),
                ),
              ),
          ],
        ),
      ),
    );
    if (large) return card;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: _gutter(context),
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    clockText(context, session.startsAt),
                    style: startStyle,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    clockText(context, session.endsAt),
                    style: detail,
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(child: card),
      ],
    );
  }
}

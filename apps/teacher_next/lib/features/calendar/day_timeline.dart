import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';

import '../../app/when.dart';
import '../../app/words.dart';
import 'lesson_work.dart';
import 'teacher_session.dart';

/// The teacher's whole day in order, class by class. Lessons already over
/// stay, with what is left to finish; free time between two is named.
class DayTimeline extends StatelessWidget {
  const DayTimeline({
    super.key,
    required this.sessions,
    required this.now,
    required this.schoolTime,
    required this.work,
    required this.onOpen,
  });

  final List<TeacherSession> sessions;
  final DateTime now;
  final DateTime Function(DateTime) schoolTime;
  final Map<String, LessonWork> work;
  final ValueChanged<TeacherSession> onOpen;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (index, session) in sessions.indexed) ...[
        if (index > 0)
          _Gap(session.startsAt.difference(sessions[index - 1].endsAt)),
        _Lesson(
          key: ValueKey('agenda-lesson-${session.id}'),
          session: session,
          now: now,
          schoolTime: schoolTime,
          work: work[session.id],
          onOpen: onOpen,
        ),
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
              words(context, '$text libres', '$text free'),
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
    super.key,
    required this.session,
    required this.now,
    required this.schoolTime,
    required this.work,
    required this.onOpen,
  });

  final TeacherSession session;
  final DateTime now;
  final DateTime Function(DateTime) schoolTime;
  final LessonWork? work;
  final ValueChanged<TeacherSession> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = MobileColors.of(context);
    final large = mobileLargeText(context);
    final over = !session.endsAt.isAfter(now);
    final current = !over && !session.startsAt.isAfter(now);
    final cancelled = {'canceled', 'cancelled'}.contains(session.status);
    final assessment = session.kind != 'lesson';
    final from = schoolTime(session.startsAt), to = schoolTime(session.endsAt);
    final accent = cancelled
        ? colors.neutral
        : assessment
        ? colors.warn
        : scheme.primary;
    final quiet = (over && !(work?.unfinished ?? false)) || cancelled;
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
    final extra = [
      session.subjectLabel,
      if (session.title.isNotEmpty && session.title != session.subjectLabel)
        session.title,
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
                      Text(hoursText(context, from, to), style: startStyle),
                    Text(
                      session.classLabel,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontSize: MobileText.row,
                        color: quiet ? scheme.onSurfaceVariant : null,
                        decoration: cancelled
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    if (extra.isNotEmpty) Text(extra, style: detail),
                    if (assessment ||
                        cancelled ||
                        current ||
                        (work?.unfinished ?? false)) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (cancelled)
                            MobileStatus(
                              icon: Icons.event_busy_outlined,
                              label: words(context, 'Annulé', 'Cancelled'),
                            ),
                          if (current && !cancelled)
                            MobileStatus(
                              icon: Icons.play_circle_outline,
                              tone: MobileTone.info,
                              label: words(context, 'En cours', 'In progress'),
                            ),
                          ...unfinishedWork(context, work),
                          if (assessment)
                            MobileStatus(
                              icon: Icons.fact_check_outlined,
                              tone: MobileTone.warning,
                              label: context.tr.timetableSessionKindAssessment,
                            ),
                        ],
                      ),
                    ],
                    if (current && !cancelled && span > 0) ...[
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
            if (over && (work == null || !work!.unfinished))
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
                  child: Text(clockText(context, from), style: startStyle),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(clockText(context, to), style: detail),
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

/// What a lesson still owes, in the same words everywhere.
List<Widget> unfinishedWork(BuildContext context, LessonWork? work) => [
  if (work?.roll == false)
    MobileStatus(
      icon: Icons.how_to_reg_outlined,
      tone: MobileTone.error,
      label: words(context, 'Appel à terminer', 'Roll to finish'),
    ),
  if (work?.logbook == false)
    MobileStatus(
      icon: Icons.menu_book_outlined,
      tone: MobileTone.warning,
      label: words(context, 'Cahier à remplir', 'Logbook to fill in'),
    ),
];

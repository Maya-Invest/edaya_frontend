import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/guardian_words.dart';
import '../../app/when.dart';
import '../../design/components/frame_status.dart';
import '../calendar/models/calendar_session.dart';

/// Where the child is now, on the navy frame: the lesson in progress or the
/// next one, then the whole day drawn to scale.
class TodayPanel extends StatelessWidget {
  const TodayPanel({
    super.key,
    required this.sessions,
    required this.attendance,
    required this.attendanceFailed,
    required this.failed,
    required this.now,
    required this.next,
    required this.onRetry,
  });

  /// Null until the day has been read.
  final List<CalendarSession>? sessions;
  final Map<String, String> attendance;
  final bool attendanceFailed, failed;
  final DateTime now;

  /// The first lesson after today.
  final CalendarSession? next;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final day =
        [...?sessions].where((s) => !s.cancelled && s.occursOn(now)).toList()
          ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    final Widget body;
    if (failed) {
      body = _Headline(
        over: words(context, 'Aujourd’hui', 'Today'),
        title: words(
          context,
          'Emploi du temps indisponible',
          'Timetable unavailable',
        ),
        below: Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: Text(words(context, 'Actualiser', 'Refresh')),
          ),
        ),
      );
    } else if (sessions == null) {
      body = _Headline(
        over: words(context, 'Aujourd’hui', 'Today'),
        title: words(context, 'Chargement…', 'Loading…'),
        below: const MobileBar(value: 0, onFrame: true),
      );
    } else if (day.isEmpty) {
      body = _Headline(
        over: words(context, 'Aujourd’hui', 'Today'),
        title: words(context, 'Pas de cours', 'No lessons'),
        detail: _resumes(context),
        onTap: () => context.push('/calendar'),
      );
    } else {
      final current = day
          .where((s) => !s.startsAt.isAfter(now) && s.endsAt.isAfter(now))
          .firstOrNull;
      final focus =
          current ?? day.where((s) => s.startsAt.isAfter(now)).firstOrNull;
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (focus == null)
            _Headline(
              over: words(context, 'Aujourd’hui', 'Today'),
              title: words(context, 'Journée terminée', 'School day over'),
              detail: _resumes(context),
              onTap: () => context.push('/calendar'),
            )
          else
            _Headline(
              over: current != null
                  ? words(context, 'En ce moment', 'Right now')
                  : words(context, 'Prochain cours', 'Next lesson'),
              title: focus.subject,
              detail: [
                hoursText(context, focus.startsAt, focus.endsAt),
                if (focus.teacherName?.isNotEmpty ?? false) focus.teacherName!,
              ].join(' · '),
              below: _chips(context, focus, started: current != null),
              onTap: () => context.push(
                '/session/${Uri.encodeComponent(focus.id)}',
                extra: focus.kind,
              ),
            ),
          const SizedBox(height: 14),
          DayRibbon(sessions: day, attendance: attendance, now: now),
        ],
      );
    }
    return MobileOnFrame(child: body);
  }

  String? _resumes(BuildContext context) {
    final session = next;
    if (session == null) return null;
    final when =
        '${distanceText(context, session.startsAt, now)} ${words(context, 'à', 'at')} ${clockText(context, session.startsAt)}';
    return words(
      context,
      'Reprise $when · ${session.subject}',
      'Back $when · ${session.subject}',
    );
  }

  Widget? _chips(
    BuildContext context,
    CalendarSession session, {
    required bool started,
  }) {
    final chips = [
      if (session.assessment)
        FrameStatus(
          icon: Icons.fact_check_outlined,
          color: MobileFrameTone.warn,
          label: context.tr.timetableSessionKindAssessment,
        ),
      if (started)
        attendanceFailed
            ? FrameStatus(
                icon: Icons.cloud_off_outlined,
                label: words(
                  context,
                  'Présence indisponible',
                  'Attendance unavailable',
                ),
              )
            : FrameAttendance(
                attendance[session.id],
                missing: words(
                  context,
                  'Appel pas encore fait',
                  'Roll call not done yet',
                ),
              ),
    ];
    return chips.isEmpty
        ? null
        : Wrap(spacing: 8, runSpacing: 8, children: chips);
  }
}

class _Headline extends StatelessWidget {
  const _Headline({
    required this.over,
    required this.title,
    this.detail,
    this.below,
    this.onTap,
  });

  final String over, title;
  final String? detail;
  final Widget? below;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = MobileColors.of(context);
    final text = Theme.of(context).textTheme;
    final content = Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                over,
                style: text.labelLarge?.copyWith(color: colors.frameAccent),
              ),
              const SizedBox(height: 2),
              MobileDisplay(
                child: Text(
                  title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleLarge?.copyWith(
                    fontSize: MobileText.title,
                    height: 1.2,
                    color: colors.onFrame,
                  ),
                ),
              ),
              if (detail != null) ...[
                const SizedBox(height: 4),
                Text(
                  detail!,
                  style: text.bodyMedium?.copyWith(color: colors.onFrameMuted),
                ),
              ],
              if (below != null) ...[const SizedBox(height: 10), below!],
            ],
          ),
        ),
        if (onTap != null)
          Icon(Icons.chevron_right, color: colors.onFrameMuted),
      ],
    );
    if (onTap == null) return content;
    return Semantics(
      container: true,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(MobileCorner.surface),
        onTap: onTap,
        child: content,
      ),
    );
  }
}

/// The school day to scale: one block per lesson, gaps where there are gaps,
/// and a line for now. It opens the calendar.
class DayRibbon extends StatelessWidget {
  const DayRibbon({
    super.key,
    required this.sessions,
    required this.attendance,
    required this.now,
  });

  /// In order, never empty.
  final List<CalendarSession> sessions;
  final Map<String, String> attendance;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final colors = MobileColors.of(context);
    final text = Theme.of(context).textTheme;
    final start = sessions.first.startsAt;
    final end = sessions
        .map((s) => s.endsAt)
        .reduce((a, b) => a.isAfter(b) ? a : b);
    final span = end.difference(start).inMinutes;
    double at(DateTime time) =>
        span <= 0 ? 0 : time.difference(start).inMinutes / span;
    final count = words(
      context,
      '${sessions.length} cours aujourd’hui',
      '${sessions.length} ${sessions.length == 1 ? 'lesson' : 'lessons'} today',
    );
    final small = text.labelMedium?.copyWith(
      color: colors.onFrameMuted,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final running = now.isAfter(start) && now.isBefore(end);
    return Semantics(
      container: true,
      button: true,
      label:
          '$count, ${hoursText(context, start, end)}. ${words(context, 'Voir l’agenda', 'Open calendar')}',
      child: ExcludeSemantics(
        child: InkWell(
          borderRadius: BorderRadius.circular(MobileCorner.control),
          onTap: () => context.push('/calendar'),
          child: Column(
            children: [
              LayoutBuilder(
                builder: (context, box) => SizedBox(
                  height: 40,
                  width: box.maxWidth,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (final s in sessions)
                        Positioned(
                          left: at(s.startsAt) * box.maxWidth + 1,
                          width:
                              ((at(s.endsAt) - at(s.startsAt)) * box.maxWidth -
                                      2)
                                  .clamp(4, box.maxWidth),
                          top: 6,
                          bottom: 6,
                          child: _Block(
                            session: s,
                            status: attendance[s.id],
                            now: now,
                          ),
                        ),
                      if (running)
                        Positioned(
                          left: (at(now) * box.maxWidth - 1).clamp(
                            0,
                            box.maxWidth - 2,
                          ),
                          width: 2,
                          top: 0,
                          bottom: 0,
                          child: ColoredBox(color: colors.onFrame),
                        ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 4),
                child: Row(
                  children: [
                    Text(clockText(context, start), style: small),
                    Expanded(
                      child: Text(
                        count,
                        textAlign: TextAlign.center,
                        style: small,
                      ),
                    ),
                    Text(clockText(context, end), style: small),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({
    required this.session,
    required this.status,
    required this.now,
  });

  final CalendarSession session;
  final String? status;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final colors = MobileColors.of(context);
    final ended = !session.endsAt.isAfter(now);
    final current = !session.startsAt.isAfter(now) && !ended;
    final (Color? tone, IconData? icon) = switch (status) {
      'present' => (MobileFrameTone.ok, Icons.check),
      'absent' => (MobileFrameTone.danger, Icons.close),
      'late' => (MobileFrameTone.warn, Icons.schedule),
      _ => (null, session.assessment ? Icons.fact_check_outlined : null),
    };
    final fill = tone != null
        ? tone.withValues(alpha: .28)
        : current
        ? colors.frameAccent.withValues(alpha: .4)
        : colors.frameFill;
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(MobileCorner.tag),
        border: current ? Border.all(color: colors.frameAccent) : null,
      ),
      child: icon == null
          ? null
          : FittedBox(
              fit: BoxFit.scaleDown,
              child: Icon(icon, size: 16, color: tone ?? colors.onFrame),
            ),
    );
  }
}

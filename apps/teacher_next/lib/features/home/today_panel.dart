import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/teacher_page.dart';
import '../../app/when.dart';
import '../../app/words.dart';
import '../../design/components/frame_status.dart';
import '../calendar/lesson_work.dart';
import '../calendar/teacher_session.dart';
import '../context/teacher_context_controller.dart';

/// Where the teacher is expected now, with the one thing to do there, then
/// the whole day drawn to scale, class by class.
class TodayPanel extends StatelessWidget {
  const TodayPanel({
    super.key,
    required this.sessions,
    required this.failed,
    required this.now,
    required this.past,
    required this.rolls,
    required this.next,
    required this.schoolTime,
    required this.assignments,
    required this.daily,
    required this.onRetry,
  });

  /// Null until the day has been read.
  final List<TeacherSession>? sessions;
  final bool failed;
  final DateTime now;

  /// Lessons already over, by id.
  final Map<String, LessonWork> past;

  /// Whether the roll of a lesson in progress is finished.
  final Map<String, bool> rolls;

  /// The first lesson after today.
  final TeacherSession? next;
  final DateTime Function(DateTime) schoolTime;
  final List<TeacherAssignmentOption> assignments;

  /// Classes that take one register a day instead of a roll per lesson.
  final Set<String> daily;
  final VoidCallback onRetry;

  String? _assignment(TeacherSession session) =>
      (assignments
                  .where((a) => a.classSubjectId == session.classSubjectId)
                  .firstOrNull ??
              assignments
                  .where((a) => a.classGroupId == session.classGroupId)
                  .firstOrNull)
          ?.id;

  @override
  Widget build(BuildContext context) {
    final day =
        [...?sessions]
            .where(
              (s) =>
                  !{'canceled', 'cancelled'}.contains(s.status) &&
                  isSameCalendarDay(schoolTime(s.startsAt), now),
            )
            .toList()
          ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    final today = toBeginningOfSentence(dayText(context, now));
    final Widget body;
    if (failed) {
      body = _Headline(
        over: today,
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
        over: today,
        title: words(context, 'Chargement…', 'Loading…'),
        below: const MobileBar(value: 0, onFrame: true),
      );
    } else if (day.isEmpty) {
      body = _Headline(
        over: today,
        title: words(context, 'Pas de cours', 'No lessons'),
        detail: _resumes(context),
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
              over: today,
              title: words(context, 'Cours terminés', 'Lessons over'),
              detail: _resumes(context),
            )
          else
            _focus(context, focus, started: current != null),
          const SizedBox(height: 16),
          _DayLine(
            sessions: day,
            now: now,
            schoolTime: schoolTime,
            stateOf: _state,
          ),
        ],
      );
    }
    return MobileOnFrame(child: body);
  }

  Widget _focus(
    BuildContext context,
    TeacherSession session, {
    required bool started,
  }) {
    final from = schoolTime(session.startsAt), to = schoolTime(session.endsAt);
    final left = session.endsAt.difference(now).inMinutes;
    final before = session.startsAt.difference(now).inMinutes;
    final assignment = _assignment(session);
    final path = '/session/${Uri.encodeComponent(session.id)}';
    final lesson = session.kind == 'lesson';
    final callsRoll = lesson && !daily.contains(session.classGroupId);
    final rollDone = rolls[session.id] == true;
    void open([String query = '']) =>
        openForClass(context, assignment, '$path$query');
    final over = started
        ? words(
            context,
            'En ce moment · encore $left min',
            'Right now · $left min left',
          )
        : before < 60
        ? words(context, 'Dans $before min', 'In $before min')
        : words(context, 'Prochain cours', 'Next lesson');
    return _Headline(
      over: over,
      title: '${session.classLabel} · ${session.subjectLabel}',
      detail: [
        hoursText(context, from, to),
        if (session.title.isNotEmpty && session.title != session.subjectLabel)
          session.title,
      ].join(' · '),
      onTap: open,
      below: !lesson
          ? FrameStatus(
              icon: Icons.fact_check_outlined,
              color: MobileFrameTone.warn,
              label: context.tr.timetableSessionKindAssessment,
            )
          : !started
          ? null
          : Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (callsRoll && !rollDone)
                  FilledButton.icon(
                    key: const ValueKey('home-roll'),
                    onPressed: open,
                    icon: const Icon(Icons.how_to_reg_outlined),
                    label: Text(words(context, 'Faire l’appel', 'Call roll')),
                  ),
                if (callsRoll && rollDone)
                  FrameStatus(
                    icon: Icons.check_circle_outline,
                    color: MobileFrameTone.ok,
                    label: words(context, 'Appel terminé', 'Roll finished'),
                  ),
                if (callsRoll && !rollDone)
                  OutlinedButton(
                    onPressed: () => open('?tab=logbook'),
                    child: Text(words(context, 'Cahier', 'Logbook')),
                  )
                else
                  FilledButton.icon(
                    key: const ValueKey('home-logbook'),
                    onPressed: () => open('?tab=logbook'),
                    icon: const Icon(Icons.menu_book_outlined),
                    label: Text(words(context, 'Cahier de texte', 'Logbook')),
                  ),
              ],
            ),
    );
  }

  _LessonState _state(TeacherSession session) {
    if (session.startsAt.isAfter(now)) return _LessonState.later;
    if (session.endsAt.isAfter(now)) return _LessonState.now;
    final work = past[session.id];
    return work == null
        ? _LessonState.over
        : work.unfinished
        ? _LessonState.unfinished
        : _LessonState.done;
  }

  String? _resumes(BuildContext context) {
    final session = next;
    if (session == null) return null;
    final start = schoolTime(session.startsAt);
    return words(
      context,
      'Reprise ${distanceText(context, start, now)} à ${clockText(context, start)} · ${session.classLabel}',
      'Back ${distanceText(context, start, now)} at ${clockText(context, start)} · ${session.classLabel}',
    );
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
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(over, style: text.labelLarge?.copyWith(color: colors.frameAccent)),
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
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (onTap == null)
          words
        else
          Semantics(
            container: true,
            button: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(MobileCorner.surface),
              onTap: onTap,
              child: Row(
                children: [
                  Expanded(child: words),
                  Icon(Icons.chevron_right, color: colors.onFrameMuted),
                ],
              ),
            ),
          ),
        if (below != null) ...[
          const SizedBox(height: 12),
          Align(alignment: AlignmentDirectional.centerStart, child: below),
        ],
      ],
    );
  }
}

enum _LessonState { later, now, over, unfinished, done }

/// The day to scale: one block per lesson with its class, gaps where there
/// are gaps, a line for now. It opens the calendar.
class _DayLine extends StatelessWidget {
  const _DayLine({
    required this.sessions,
    required this.now,
    required this.schoolTime,
    required this.stateOf,
  });

  /// In order, never empty.
  final List<TeacherSession> sessions;
  final DateTime now;
  final DateTime Function(DateTime) schoolTime;
  final _LessonState Function(TeacherSession) stateOf;

  @override
  Widget build(BuildContext context) {
    final colors = MobileColors.of(context);
    final start = sessions.first.startsAt;
    final end = sessions
        .map((s) => s.endsAt)
        .reduce((a, b) => a.isAfter(b) ? a : b);
    final span = end.difference(start).inMinutes;
    double at(DateTime time) =>
        span <= 0 ? 0 : time.difference(start).inMinutes / span;
    final small = Theme.of(context).textTheme.labelMedium?.copyWith(
      color: colors.onFrameMuted,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final from = schoolTime(start), to = schoolTime(end);
    final count = words(
      context,
      '${sessions.length} cours aujourd’hui',
      '${sessions.length} ${sessions.length == 1 ? 'lesson' : 'lessons'} today',
    );
    return Semantics(
      container: true,
      button: true,
      label:
          '$count, ${hoursText(context, from, to)}. ${words(context, 'Voir l’agenda', 'Open calendar')}',
      child: ExcludeSemantics(
        child: InkWell(
          borderRadius: BorderRadius.circular(MobileCorner.control),
          onTap: () => context.push('/calendar'),
          child: Column(
            children: [
              LayoutBuilder(
                builder: (context, box) => SizedBox(
                  height: 48,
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
                          child: _Block(s.classLabel, stateOf(s)),
                        ),
                      if (now.isAfter(start) && now.isBefore(end))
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
                    Text(clockText(context, from), style: small),
                    Expanded(
                      child: Text(
                        count,
                        textAlign: TextAlign.center,
                        style: small,
                      ),
                    ),
                    Text(clockText(context, to), style: small),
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
  const _Block(this.label, this.state);

  final String label;
  final _LessonState state;

  @override
  Widget build(BuildContext context) {
    final colors = MobileColors.of(context);
    final (fill, tone, icon) = switch (state) {
      _LessonState.done => (
        MobileFrameTone.ok.withValues(alpha: .24),
        MobileFrameTone.ok,
        Icons.check,
      ),
      _LessonState.unfinished => (
        MobileFrameTone.warn.withValues(alpha: .24),
        MobileFrameTone.warn,
        Icons.edit_outlined,
      ),
      _LessonState.now => (
        colors.frameAccent.withValues(alpha: .4),
        null,
        null,
      ),
      _ => (colors.frameFill, null, null),
    };
    return Container(
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(MobileCorner.tag),
        border: state == _LessonState.now
            ? Border.all(color: colors.frameAccent)
            : null,
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 3,
          children: [
            if (icon != null) Icon(icon, size: 14, color: tone),
            Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: colors.onFrame,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

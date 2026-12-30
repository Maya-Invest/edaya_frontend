import 'dart:async';

import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/teacher_page.dart';
import '../../app/when.dart';
import '../../app/words.dart';
import '../../app/workspace_navigation.dart';
import '../../design/components/class_badge.dart';
import '../../di/prototype_module.dart';
import '../account/teacher_portrait.dart';
import '../calendar/teacher_session.dart';
import '../context/academic_year_controller.dart';
import '../context/teacher_context_controller.dart';
import '../inbox/live_inbox_controller.dart';
import 'home_task_row.dart';
import 'home_tasks.dart';
import 'home_timetable_controller.dart';
import 'home_work_controller.dart';
import 'today_panel.dart';

/// The teacher's day in every class: what is on now, what is left to finish,
/// then each class.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) => TeacherPage(
    header: const _HomeHeader(),
    child: LWatch(() {
      final teacher = context.levit.find<TeacherContextController>();
      final years = context.levit.find<AcademicYearController>();
      final session = context.levit.find<AppSessionController>();
      final yearId = years.selectedYearId.value;
      final teacherId = teacher.teacherId.value;
      final assignments = teacher.assignments.value;
      final failure = teacher.loadFailed.value
          ? teacher.errorMessage.value
          : years.errorMessage.value;
      if (yearId == null || teacherId == null || assignments.isEmpty) {
        final waiting =
            failure.isEmpty &&
            (teacher.isLoading.value || !teacher.confirmedNoAssignments);
        return MobilePage(
          children: [
            if (waiting)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator(),
                ),
              )
            else
              MobileNote(
                icon: failure.isEmpty
                    ? Icons.groups_outlined
                    : Icons.cloud_off_outlined,
                text: failure.isEmpty
                    ? words(
                        context,
                        'Aucune classe ne vous est affectée cette année. Votre établissement peut vous en attribuer.',
                        'You have no class this year. Your school can assign you one.',
                      )
                    : failure,
                action: context.tr.retry,
                onAction: () => unawaited(
                  initializeTeacherAuthenticatedContext(
                    LScope.of(context)!,
                    findEligibleSchool: false,
                  ),
                ),
              ),
          ],
        );
      }
      return _Day(
        key: ValueKey((
          session.user.value?.id,
          session.schoolIdHeader,
          teacherId,
          yearId,
          teacher.schoolTimeZone.value,
          [for (final a in assignments) a.id].join(','),
        )),
        teacher: teacher,
        teacherId: teacherId,
        yearId: yearId,
      );
    }),
  );
}

/// Who is teaching, and where. A teacher may work in several schools.
class _HomeHeader extends StatelessWidget {
  const _HomeHeader();

  @override
  Widget build(BuildContext context) => LWatch(() {
    final teacher = context.levit.find<TeacherContextController>();
    final colors = MobileColors.of(context);
    final text = Theme.of(context).textTheme;
    final first = teacher.teacherName.value?.trim().split(' ').firstOrNull;
    final school = [
      ?teacher.schoolName.value,
      ?context.levit.find<AcademicYearController>().selectedYearLabel,
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              button: true,
              hint: context.tr.classAndSubject,
              child: InkWell(
                key: const ValueKey('home-school'),
                borderRadius: BorderRadius.circular(MobileCorner.control),
                onTap: () => chooseContext(context),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        first == null || first.isEmpty
                            ? words(context, 'Bonjour', 'Hello')
                            : words(context, 'Bonjour $first', 'Hello $first'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleLarge?.copyWith(color: colors.onFrame),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              school.isEmpty
                                  ? context.tr.classAndSubject
                                  : school,
                              maxLines: mobileLargeText(context) ? 3 : 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodyMedium?.copyWith(
                                fontSize: MobileText.detail,
                                color: colors.onFrameMuted,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.expand_more,
                            size: 18,
                            color: colors.onFrameMuted,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Semantics(
            button: true,
            label: context.tr.myProfile,
            child: InkWell(
              key: const ValueKey('home-profile'),
              customBorder: const CircleBorder(),
              onTap: () => context.push('/account'),
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: IconTheme.merge(
                  data: IconThemeData(color: colors.onFrame),
                  child: const ExcludeSemantics(
                    child: TeacherPortrait(radius: 20),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  });
}

class _Day extends LScopedView<HomeTimetableController> {
  const _Day({
    super.key,
    required this.teacher,
    required this.teacherId,
    required this.yearId,
  });

  final TeacherContextController teacher;
  final String teacherId, yearId;

  @override
  void onConfigureScope(LevitScope scope) {
    final client = scope.find<SchoolClientFactory>();
    final clock = SchoolClock.of(scope);
    scope.put<HomeTimetableController>(
      () => HomeTimetableController(
        schoolNow: () => teacher.schoolTime(clock.read()),
        read: (range) async {
          final labels = {
            for (final c in teacher.assignedClasses.value) c.id: c.label,
          };
          return [
            for (final event in await fetchTeacherTimetableOccurrences(
              client(),
              teacherId,
              range: range,
            ))
              TeacherSession.fromOccurrence(
                event,
                classLabel: labels[event.classGroupId] ?? event.classGroupId,
              ),
          ];
        },
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, HomeTimetableController controller) =>
      _DayView(
        timetable: controller,
        work: context.levit.find<HomeWorkController>(),
        teacher: teacher,
      );
}

class _DayView extends StatefulWidget {
  const _DayView({
    required this.timetable,
    required this.work,
    required this.teacher,
  });

  final HomeTimetableController timetable;
  final HomeWorkController work;
  final TeacherContextController teacher;

  @override
  State<_DayView> createState() => _DayViewState();
}

class _DayViewState extends State<_DayView> with WidgetsBindingObserver {
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visibility();
  }

  void _visibility() {
    final state = WidgetsBinding.instance.lifecycleState;
    final visible =
        ModalRoute.isCurrentOf(context) != false &&
        TickerMode.valuesOf(context).enabled &&
        (state == null || state == AppLifecycleState.resumed);
    widget.timetable.setVisible(visible);
    // Coming back from a lesson may have finished something.
    if (visible && !_visible) unawaited(widget.work.load());
    _visible = visible;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _visibility();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.timetable.setVisible(false);
    super.dispose();
  }

  Future<void> _refresh() =>
      Future.wait([widget.timetable.refresh(), widget.work.load()]);

  @override
  Widget build(BuildContext context) => LWatch(() {
    final work = widget.work, teacher = widget.teacher;
    final failed = work.failed.value;
    final now = widget.timetable.clock.value;
    final tasks = work.tasks;
    return MobilePage(
      storageKey: const PageStorageKey('home'),
      onRefresh: _refresh,
      top: TodayPanel(
        sessions: widget.timetable.entries.value,
        failed:
            widget.timetable.failed.value &&
            widget.timetable.entries.value == null,
        now: now,
        past: {
          for (final lesson in work.past.value) lesson.session.id: lesson.work,
        },
        rolls: work.rolls.value,
        next: work.ahead.value
            .where(
              (s) => !isSameCalendarDay(teacher.schoolTime(s.startsAt), now),
            )
            .firstOrNull,
        schoolTime: teacher.schoolTime,
        assignments: teacher.assignments.value,
        daily: {
          for (final c in teacher.assignedClasses.value)
            if (c.dailyAttendance) c.id,
        },
        onRetry: _refresh,
      ),
      children: [
        if (teacher.errorMessage.value.isNotEmpty) ...[
          MobileNote(
            icon: Icons.info_outline,
            text: teacher.errorMessage.value,
          ),
          const SizedBox(height: 12),
        ],
        if (failed.isNotEmpty ||
            (widget.timetable.failed.value &&
                widget.timetable.entries.value != null)) ...[
          MobileNote(
            icon: Icons.cloud_off_outlined,
            text: words(
              context,
              'Certaines informations sont indisponibles.',
              'Some information is unavailable.',
            ),
            action: words(context, 'Actualiser', 'Refresh'),
            onAction: _refresh,
          ),
          const SizedBox(height: 12),
        ],
        _Tasks(
          tasks: tasks,
          read: work.read.value,
          complete: !failed.any(
            {'lessons', 'register', 'marks', 'reports'}.contains,
          ),
          now: now,
          schoolTime: teacher.schoolTime,
        ),
        const SizedBox(height: 20),
        _Classes(work: work, teacher: teacher, tasks: tasks, now: now),
        const SizedBox(height: 20),
        const _Everywhere(),
      ],
    );
  });
}

/// What is left to finish. Nothing left is an answer too.
class _Tasks extends StatefulWidget {
  const _Tasks({
    required this.tasks,
    required this.read,
    required this.complete,
    required this.now,
    required this.schoolTime,
  });

  final List<HomeTask> tasks;
  final bool read, complete;
  final DateTime now;
  final DateTime Function(DateTime) schoolTime;

  @override
  State<_Tasks> createState() => _TasksState();
}

class _TasksState extends State<_Tasks> {
  static const _shown = 4;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final tasks = widget.tasks;
    final title = words(context, 'À terminer', 'To finish');
    if (tasks.isEmpty) {
      if (widget.read && !widget.complete) return const SizedBox.shrink();
      return MobileSection(
        title: title,
        child: MobileNote(
          icon: widget.read ? Icons.task_alt : Icons.hourglass_empty,
          tone: widget.read ? MobileTone.success : MobileTone.neutral,
          text: widget.read
              ? words(
                  context,
                  'Tout est à jour : appels, cahiers et notes.',
                  'All up to date: rolls, logbooks and marks.',
                )
              : words(context, 'Chargement…', 'Loading…'),
        ),
      );
    }
    final hidden = tasks.length - _shown;
    return MobileSection(
      title: title,
      action: hidden <= 0
          ? null
          : _all
          ? words(context, 'Réduire', 'Show less')
          : words(context, '$hidden de plus', '$hidden more'),
      onAction: hidden <= 0 ? null : () => setState(() => _all = !_all),
      child: MobileRows(
        children: [
          for (final task in _all ? tasks : tasks.take(_shown))
            HomeTaskRow(
              task: task,
              now: widget.now,
              schoolTime: widget.schoolTime,
            ),
        ],
      ),
    );
  }
}

/// Each class with how far its programme is and its next lesson.
class _Classes extends StatelessWidget {
  const _Classes({
    required this.work,
    required this.teacher,
    required this.tasks,
    required this.now,
  });

  final HomeWorkController work;
  final TeacherContextController teacher;
  final List<HomeTask> tasks;
  final DateTime now;

  @override
  Widget build(BuildContext context) => MobileSection(
    title: words(context, 'Mes classes', 'My classes'),
    child: MobileRows(
      children: [
        for (final option in teacher.assignments.value) _class(context, option),
      ],
    ),
  );

  Widget _class(BuildContext context, TeacherAssignmentOption option) {
    final progress = work.progress.value[option.classSubjectId];
    final next = work.ahead.value
        .where(
          (s) =>
              s.classGroupId == option.classGroupId &&
              (option.classSubjectId == null ||
                  s.classSubjectId == option.classSubjectId),
        )
        .firstOrNull;
    final start = next == null ? null : teacher.schoolTime(next.startsAt);
    final percent = progress?.percent;
    return MobileRow(
      key: ValueKey('class-${option.id}'),
      leading: ClassBadge(
        option.classLabel,
        spoken: option.classSubjectId != null,
      ),
      title: option.classSubjectId == null
          ? option.classLabel
          : option.subjectLabel,
      subtitle: start == null
          ? work.read.value
                ? words(
                    context,
                    'Aucun cours cette semaine',
                    'No lesson this week',
                  )
                : null
          : words(
              context,
              'Prochain cours ${distanceText(context, start, now)} à ${clockText(context, start)}',
              'Next lesson ${distanceText(context, start, now)} at ${clockText(context, start)}',
            ),
      trailing: option.isHomeroom
          ? MobileStatus(
              tone: MobileTone.info,
              icon: Icons.star_outline,
              label: words(context, 'Titulaire', 'Homeroom'),
            )
          : null,
      below: percent == null || progress!.chapters == 0
          ? null
          : _Covered(percent: percent),
      onTap: () => openForClass(
        context,
        option.id,
        '/classes/${Uri.encodeComponent(option.classGroupId)}',
      ),
    );
  }
}

/// How much of the programme the class has been through.
class _Covered extends StatelessWidget {
  const _Covered({required this.percent});

  final int percent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bar = MobileBar(value: percent / 100, height: 4);
    final label = Text(
      words(context, '$percent % du programme', '$percent% covered'),
      style: theme.textTheme.bodyMedium?.copyWith(
        fontSize: MobileText.detail,
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
    return LayoutBuilder(
      builder: (context, room) =>
          mobileLargeText(context) || room.maxWidth < 190
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 6,
              children: [label, bar],
            )
          : Row(
              spacing: 10,
              children: [
                Expanded(child: bar),
                label,
              ],
            ),
    );
  }
}

/// The two places that hold every class together.
class _Everywhere extends LView<LiveInboxController> {
  const _Everywhere();

  @override
  Widget buildView(BuildContext context, LiveInboxController controller) {
    controller.deliveries.value;
    controller.conversationUnread.value;
    final unread = controller.unreadCount;
    return MobileTiles(
      children: [
        MobileTile(
          key: const ValueKey('home-calendar'),
          icon: Icons.calendar_today_outlined,
          label: context.tr.navAgenda,
          caption: words(
            context,
            'La semaine et les cours passés',
            'The week and past lessons',
          ),
          onTap: () => context.push('/calendar'),
        ),
        MobileTile(
          key: const ValueKey('home-messages'),
          icon: Icons.forum_outlined,
          label: context.tr.navMessages,
          attention: unread > 0,
          figure: unread > 0 ? '$unread' : null,
          caption: unread > 0
              ? words(
                  context,
                  unread == 1 ? 'message non lu' : 'messages non lus',
                  unread == 1 ? 'unread message' : 'unread messages',
                )
              : words(context, 'Tout est lu', 'All read'),
          onTap: () => context.push('/inbox'),
        ),
      ],
    );
  }
}

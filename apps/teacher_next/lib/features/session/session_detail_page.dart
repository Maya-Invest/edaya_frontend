import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/teacher_page.dart';
import '../../app/when.dart';
import '../../app/words.dart';
import '../context/teacher_context_controller.dart';
import 'attendance_page.dart';
import 'live_session_controller.dart';
import 'logbook_view.dart';

/// One lesson: its roll, then its logbook.
class SessionDetailPage extends LScopedView<LiveSessionController> {
  const SessionDetailPage({
    super.key,
    required this.sessionId,
    this.logbook = false,
  });
  final String sessionId;
  final bool logbook;

  @override
  void onConfigureScope(LevitScope scope) =>
      putLiveSessionController(scope, sessionId);

  @override
  Widget buildView(BuildContext context, LiveSessionController controller) {
    final s = controller.session.value;
    if (s == null || controller.errorMessage.value.isNotEmpty) {
      return TeacherPage(
        title: context.tr.session,
        parent: '/calendar',
        child: MobilePage(
          children: [
            if (controller.isBusy.value)
              const Center(child: CircularProgressIndicator())
            else
              MobileNote(
                icon: Icons.event_busy_outlined,
                text: controller.errorMessage.value.isEmpty
                    ? context.tr.sessionNotFound
                    : controller.errorMessage.value,
                action: context.tr.retry,
                onAction: controller.load,
              ),
          ],
        ),
      );
    }
    final start = controller.schoolTime(s.startsAt),
        end = controller.schoolTime(s.endsAt);
    final time =
        '${dayText(context, start)} · ${hoursText(context, start, end)}';
    final subject = controller.subjectFor(s);
    final title = [s.classLabel, if (subject.isNotEmpty) subject].join(' · ');
    if (s.kind != 'lesson') {
      return TeacherPage(
        title: title,
        subtitle: time,
        parent: '/calendar',
        child: MobilePage(
          children: [
            MobileNote(
              icon: Icons.fact_check_outlined,
              text: s.title.isEmpty
                  ? context.tr.timetableSessionKindAssessment
                  : s.title,
            ),
          ],
        ),
      );
    }
    // A class with one register a day has no roll per lesson.
    final daily = controller.takesDailyAttendanceOnly;
    final book = daily || logbook;
    void show(bool wanted) {
      if (wanted == logbook) return;
      final uri = GoRouterState.of(context).uri;
      Router.neglect(
        context,
        () => context.replace(
          uri
              .replace(queryParameters: {if (wanted) 'tab': 'logbook'})
              .toString(),
        ),
      );
    }

    return TeacherPage(
      title: title,
      subtitle: time,
      parent: '/calendar',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MobileWidth(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: MobileOnFrame(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: [
                    // With large text the roll keeps this room for pupils.
                    if (s.title.isNotEmpty &&
                        s.title != subject &&
                        (book || !mobileLargeText(context)))
                      Text(
                        s.title,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(color: MobileColors.of(context).onFrame),
                      ),
                    if (!daily)
                      _Steps(
                        controller: controller,
                        logbook: logbook,
                        onSelected: show,
                      ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: MobileSheet(
              child: IndexedStack(
                index: book ? 1 : 0,
                children: [
                  AttendancePage(onLogbook: () => show(true)),
                  Column(
                    children: [
                      if (daily) _DailyNote(classId: s.classGroupId),
                      Expanded(child: _report(context, controller)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _report(BuildContext context, LiveSessionController controller) {
    if (controller.isBusy.value &&
        controller.officialLogbook.value == null &&
        controller.subjectMatters.value.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (controller.logbookError.value.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Align(
          alignment: Alignment.topCenter,
          child: MobileNote(
            icon: Icons.cloud_off_outlined,
            text: controller.logbookError.value,
            action: context.tr.retry,
            onAction: controller.load,
          ),
        ),
      );
    }
    return LogbookView(controller: controller);
  }
}

/// The two things a lesson asks for, each with where it stands.
class _Steps extends StatelessWidget {
  const _Steps({
    required this.controller,
    required this.logbook,
    required this.onSelected,
  });

  final LiveSessionController controller;
  final bool logbook;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final c = controller;
    final pupils = c.students.value;
    final marked = pupils.where((p) => p.status != null).length;
    final loading = c.isBusy.value && pupils.isEmpty;
    final written = !c.logbookEmpty;
    final roll = _Step(
      key: const ValueKey('lesson-roll'),
      label: context.tr.rollAttendance,
      done: c.attendanceSubmitted.value,
      state: c.attendanceSubmitted.value
          ? words(context, 'Terminé', 'Finished')
          : loading || pupils.isEmpty
          ? '…'
          : marked == 0
          ? words(context, 'À faire', 'To do')
          : words(
              context,
              '$marked sur ${pupils.length}',
              '$marked of ${pupils.length}',
            ),
      selected: !logbook,
      onTap: () => onSelected(false),
    );
    final book = _Step(
      key: const ValueKey('lesson-logbook'),
      label: context.tr.logbook,
      done: written,
      state: written
          ? words(context, 'Rempli', 'Filled in')
          : loading
          ? '…'
          : words(context, 'À remplir', 'To fill in'),
      selected: logbook,
      onTap: () => onSelected(true),
    );
    if (mobileLargeText(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [roll, book],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Expanded(child: roll),
          Expanded(child: book),
        ],
      ),
    );
  });
}

class _Step extends StatelessWidget {
  const _Step({
    super.key,
    required this.label,
    required this.state,
    required this.done,
    required this.selected,
    required this.onTap,
  });

  final String label, state;
  final bool done, selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = MobileColors.of(context);
    final text = Theme.of(context).textTheme;
    final radius = BorderRadius.circular(MobileCorner.control);
    final large = mobileLargeText(context);
    final words = [
      Text(
        label,
        style: text.titleMedium?.copyWith(
          color: selected ? colors.frame : colors.onFrame,
        ),
      ),
      Text(
        state,
        style: text.bodyMedium?.copyWith(
          fontSize: MobileText.detail,
          color: selected ? colors.frame : colors.onFrameMuted,
        ),
      ),
    ];
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      child: Material(
        color: selected ? colors.onFrame : colors.frameFill,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              spacing: 10,
              children: [
                Icon(
                  done ? Icons.check_circle : Icons.radio_button_unchecked,
                  size: 20,
                  color: selected
                      ? colors.frame
                      : done
                      ? MobileFrameTone.ok
                      : colors.onFrameMuted,
                ),
                Expanded(
                  child: large
                      ? Wrap(
                          spacing: 10,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: words,
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: words,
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

class _DailyNote extends StatelessWidget {
  const _DailyNote({required this.classId});

  final String classId;

  @override
  Widget build(BuildContext context) {
    final homeroom = context.levit
        .find<TeacherContextController>()
        .assignments
        .value
        .any((a) => a.classGroupId == classId && a.isHomeroom);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: MobileWidth(
        child: MobileNote(
          icon: Icons.fact_check_outlined,
          text: context.tr.attendanceDailyClassOnly,
          action: homeroom ? context.tr.dailyAttendance : null,
          onAction: () => context.push(
            '/classes/${Uri.encodeComponent(classId)}/attendance',
          ),
        ),
      ),
    );
  }
}

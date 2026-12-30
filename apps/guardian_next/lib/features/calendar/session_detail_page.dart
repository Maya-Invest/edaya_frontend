import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/grades.dart';
import '../../app/guardian_words.dart';
import '../../app/school_time.dart';
import '../../app/when.dart';
import '../../design/components/components.dart';
import '../../live/runtime.dart';
import '../../mock/mock_mappers.dart';
import '../../mock/mock_store.dart';
import '../context/store_bound_controller.dart';
import '../context/student_context_controller.dart';
import '../context/academic_year_controller.dart';
import 'models/calendar_session.dart';
import 'models/logbook_entry.dart';
import 'session_detail_controller.dart';

class SessionDetailPage extends StatelessWidget {
  const SessionDetailPage({super.key, required this.sessionId, this.kindHint});

  final String? kindHint;

  final String sessionId;

  @override
  Widget build(BuildContext context) {
    if (prototypeIsLive(context)) {
      return _LiveSessionDetailPage(sessionId: sessionId, kindHint: kindHint);
    }
    return _MockSessionDetailPage(sessionId: sessionId);
  }
}

class _MockSessionDetailPage extends LScopedView<StoreBoundController> {
  const _MockSessionDetailPage({required this.sessionId});

  final String sessionId;

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<StoreBoundController>(
      () => StoreBoundController(scope.find<MockStore>()),
    );
  }

  @override
  Widget buildView(BuildContext context, StoreBoundController controller) {
    controller.storeTick.value;
    final session = controller.store.sessionById(sessionId);
    if (session == null) {
      return PrototypeDetailScaffold(
        fallbackRoute: '/calendar',
        title: context.tr.session,
        body: MobilePage(
          children: [
            MobileNote(
              icon: Icons.event_busy_outlined,
              text: context.tr.sessionNotFound,
            ),
          ],
        ),
      );
    }

    final logbook = controller.store.logbookForSession(sessionId);
    final assessment = controller.store.assessmentForSession(sessionId);
    final status = switch (session.attendance) {
      'Absent' => 'absent',
      'Retard' => 'late',
      _ => 'present',
    };
    return PrototypeDetailScaffold(
      fallbackRoute: '/calendar',
      title: session.subject,
      body: _Lesson(
        session: calendarSessionFromMock(session),
        status: status,
        logbook: logbook == null ? null : logbookEntryFromMock(logbook),
        assessment: assessment == null
            ? null
            : (
                title: assessment.title,
                description: assessment.description,
                instructions: assessment.instructions,
                coefficient: null,
                maxScore: assessment.maxScore?.toDouble(),
                mark: assessment.score == null
                    ? null
                    : {
                        'score': assessment.score,
                        'maxScore': assessment.maxScore,
                      },
              ),
      ),
    );
  }
}

class _LiveSessionDetailPage extends LScopedView<SessionDetailController> {
  const _LiveSessionDetailPage({required this.sessionId, this.kindHint});

  final String? kindHint;

  final String sessionId;

  @override
  List<Object?> get args => [sessionId, kindHint];

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<SessionDetailController>(
      () => SessionDetailController(
        sessionId: sessionId,
        academicYear: scope.find<AcademicYearController>(),
        kindHint: kindHint,
        studentContext: scope.find<StudentContextController>(),
        schoolClient: scope.find<SchoolClientFactory>(),
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, SessionDetailController controller) {
    if (controller.isBusy.value && controller.session.value == null) {
      return PrototypeDetailScaffold(
        fallbackRoute: '/calendar',
        title: context.tr.session,
        body: const MobilePage(children: [LinearProgressIndicator()]),
      );
    }

    final session = controller.session.value;
    if (session == null) {
      return PrototypeDetailScaffold(
        fallbackRoute: '/calendar',
        title: context.tr.session,
        body: MobilePage(
          children: [
            MobileNote(
              icon: Icons.event_busy_outlined,
              text: controller.errorMessage.value.isEmpty
                  ? context.tr.sessionNotFound
                  : controller.errorMessage.value,
              action: context.tr.retry,
              onAction: controller.loadDetails,
            ),
          ],
        ),
      );
    }

    final record = controller.attendance.value;
    final title = controller.assessmentTitle.value;
    return PrototypeDetailScaffold(
      fallbackRoute: '/calendar',
      title: session.subject,
      body: _Lesson(
        session: session,
        status: record?.status,
        reason: record?.reason,
        justification: switch (record?.justificationStatus) {
          'excused' || 'approved' => context.tr.rollExcused,
          'pending' => context.tr.workspaceJustificationPending,
          'rejected' => context.tr.workspaceJustificationRejected,
          _ => null,
        },
        logbook: controller.logbook.value,
        assessment: title == null
            ? null
            : (
                title: title,
                description: controller.assessmentDescription.value,
                instructions: controller.assessmentInstructions.value,
                coefficient: controller.assessmentCoefficient.value,
                maxScore: controller.assessmentMaxScore.value,
                mark: controller.assessmentMark.value,
              ),
        onRefresh: controller.loadDetails,
      ),
    );
  }
}

typedef _Assessment = ({
  String title,
  String? description,
  String? instructions,
  double? coefficient,
  double? maxScore,
  Map<String, dynamic>? mark,
});

/// One lesson: when it is and whether the child was there on the frame, then
/// what was done in class.
class _Lesson extends StatelessWidget {
  const _Lesson({
    required this.session,
    required this.status,
    required this.logbook,
    required this.assessment,
    this.reason,
    this.justification,
    this.onRefresh,
  });

  final CalendarSession session;
  final String? status, reason, justification;
  final LogbookEntry? logbook;
  final _Assessment? assessment;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = MobileColors.of(context);
    final live = context.levit.findOrNull<StudentContextController>();
    final now = live == null
        ? SchoolClock.now()
        : atSchool(
            SchoolClock.of(LScope.of(context)).read(),
            live.schoolTimeZone.value,
          );
    final started = !session.startsAt.isAfter(now);
    final teacher = session.teacherName ?? '';
    final away = daysUntil(session.startsAt, now);
    final day = toBeginningOfSentenceCase(
      DateFormat.MMMMEEEEd(context.tr.localeName).format(session.startsAt),
    );
    return MobilePage(
      onRefresh: onRefresh,
      top: MobileOnFrame(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              away.abs() <= 1 || away > 0 && away <= 7
                  ? '$day · ${distanceText(context, session.startsAt, now)}'
                  : day,
              style: text.labelLarge?.copyWith(color: colors.frameAccent),
            ),
            const SizedBox(height: 2),
            MobileDisplay(
              child: Text(
                session.subject,
                style: text.titleLarge?.copyWith(
                  fontSize: MobileText.title,
                  height: 1.2,
                  color: colors.onFrame,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              [
                hoursText(context, session.startsAt, session.endsAt),
                if (teacher.isNotEmpty) teacher,
              ].join(' · '),
              style: text.bodyMedium?.copyWith(color: colors.onFrameMuted),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (session.cancelled)
                  FrameStatus(
                    icon: Icons.event_busy_outlined,
                    label: words(context, 'Annulé', 'Cancelled'),
                  ),
                if (session.assessment)
                  FrameStatus(
                    icon: Icons.fact_check_outlined,
                    color: MobileFrameTone.warn,
                    label: context.tr.timetableSessionKindAssessment,
                  ),
                if (status != null || started && !session.cancelled)
                  FrameAttendance(
                    status,
                    missing: words(
                      context,
                      'Présence non renseignée',
                      'Attendance not recorded',
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      children: [
        if (reason != null || justification != null) ...[
          MobileCard(
            padding: EdgeInsets.zero,
            child: MobileRow(
              icon: Icons.how_to_reg_outlined,
              title:
                  justification ??
                  words(context, 'Motif de l’absence', 'Reason given'),
              subtitle: reason,
            ),
          ),
          const SizedBox(height: 20),
        ],
        if (session.assessment)
          _AssessmentSection(assessment, heading: session.subject)
        else
          _LessonSection(logbook: logbook, over: !session.endsAt.isAfter(now)),
      ],
    );
  }
}

class _LessonSection extends StatelessWidget {
  const _LessonSection({required this.logbook, required this.over});

  final LogbookEntry? logbook;
  final bool over;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final entry = logbook;
    if (entry == null) {
      return MobileNote(
        icon: Icons.menu_book_outlined,
        text: over
            ? context.tr.noLogbookEntryForSession
            : words(
                context,
                'Le contenu du cours apparaîtra ici quand l’enseignant l’aura noté.',
                'What was taught will appear here once the teacher records it.',
              ),
      );
    }
    final homework = entry.homework?.trim() ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 20,
      children: [
        if (homework.isNotEmpty)
          MobileSection(
            title: words(context, 'À faire à la maison', 'Homework'),
            child: MobileCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Icon(
                    Icons.edit_note_outlined,
                    size: 22,
                    color: MobileColors.of(context).warn,
                  ),
                  Expanded(child: Text(homework, style: text.bodyLarge)),
                ],
              ),
            ),
          ),
        MobileSection(
          title: words(context, 'Vu en classe', 'Covered in class'),
          child: MobileCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                if (entry.chapters.isEmpty)
                  Text(entry.chapter, style: text.titleMedium)
                else
                  for (final chapter in entry.chapters)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 6,
                      children: [
                        Text(chapter.name, style: text.titleMedium),
                        MobileStatus(
                          tone: chapter.completed ?? false
                              ? MobileTone.success
                              : MobileTone.info,
                          icon: chapter.completed ?? false
                              ? null
                              : Icons.timelapse,
                          label: chapter.completed == null
                              ? context.tr.logbookReference
                              : chapter.completed!
                              ? context.tr.logbookFinishedHere
                              : context.tr.logbookCovered,
                        ),
                        if (chapter.notes != null) Text(chapter.notes!),
                      ],
                    ),
                if (entry.content.trim().isNotEmpty)
                  Text(entry.content, style: text.bodyLarge),
                for (final objective in entry.objectives)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 8,
                    children: [
                      const Icon(Icons.check, size: 18),
                      Expanded(child: Text(objective)),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _AssessmentSection extends StatelessWidget {
  const _AssessmentSection(this.assessment, {required this.heading});

  /// Already at the top of the page.
  final String heading;
  final _Assessment? assessment;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final details = assessment;
    if (details == null) {
      return MobileNote(
        icon: Icons.fact_check_outlined,
        text: context.tr.noDetailsAvailableForThisAssessment,
      );
    }
    final mark = details.mark;
    final grade = mark == null ? null : gradeParts(context, mark);
    final notes = [
      details.description,
      details.instructions,
    ].whereType<String>().where((part) => part.trim().isNotEmpty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 20,
      children: [
        if (mark != null)
          MobileSection(
            title: context.tr.studentSMark,
            child: MobileCard(
              child: grade == null || mark['designation'] == 'absent'
                  ? Text(
                      officialMarkLabel(context, mark),
                      style: text.titleLarge,
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 8,
                      children: [
                        MobileDisplay(
                          child: GradeText(grade, size: MobileText.figure),
                        ),
                        MobileBar(value: grade.share),
                        if (grade.mention != null) Text(grade.mention!),
                      ],
                    ),
            ),
          ),
        MobileSection(
          title: details.title == heading
              ? words(context, 'Consignes', 'Instructions')
              : details.title,
          child: MobileCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                for (final note in notes) Text(note, style: text.bodyLarge),
                if (details.coefficient != null)
                  Text(
                    [
                      context.tr.coefficient(
                        gradeNumber(context, details.coefficient!),
                      ),
                      if (details.maxScore case final double max)
                        words(
                          context,
                          'noté sur ${gradeNumber(context, max)}',
                          'marked out of ${gradeNumber(context, max)}',
                        ),
                    ].join(' · '),
                    style: text.bodyMedium,
                  )
                else if (notes.isEmpty)
                  Text(
                    context.tr.noDetailsAvailableForThisAssessment,
                    style: text.bodyMedium,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

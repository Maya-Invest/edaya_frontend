import '../offline/teacher_outbox_controller.dart';
import 'roll_call.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/words.dart';
import '../calendar/live_calendar_controller.dart';
import '../context/academic_year_controller.dart';
import '../context/teacher_context_controller.dart';
import 'live_session_controller.dart';

LiveSessionController putLiveSessionController(
  LevitScope scope,
  String sessionId,
) {
  return scope.put(
    () => LiveSessionController(
      sessionId: sessionId,
      calendar: scope.find<LiveCalendarController>(),
      academicYear: scope.find<AcademicYearController>(),
      schoolClient: scope.find<SchoolClientFactory>(),
      outboxStore: scope.find<TeacherOutboxStore>(),
      replay: scope.find<TeacherOutboxController>(),
      teacherContext: scope.find<TeacherContextController>(),
      schoolId: () => scope.find<AppSessionController>().grants.value?.schoolId,
      outboxContext: () => teacherOutboxContextForSession(
        session: scope.find<AppSessionController>(),
        academicYearId: scope
            .find<AcademicYearController>()
            .selectedYearId
            .value,
      ),
    ),
  );
}

class AttendancePage extends StatelessWidget {
  const AttendancePage({super.key, required this.onLogbook});

  /// Goes on to the logbook once the roll is finished.
  final VoidCallback onLogbook;

  @override
  Widget build(BuildContext context) {
    final c = context.levit.find<LiveSessionController>();
    return LWatch(() {
      final String? refusal = c.attendanceError.value.isNotEmpty
          ? c.attendanceError.value
          : !c.supportsAttendanceRecording
          ? context.tr.attendanceRecordingLessonOnly
          : null;
      if (refusal != null) {
        return MobilePage(
          children: [
            MobileNote(
              icon: Icons.info_outline,
              text: refusal,
              action: c.attendanceError.value.isEmpty ? null : context.tr.retry,
              onAction: c.load,
            ),
          ],
        );
      }
      return RollCall(
        afterFinish: MobileNote(
          tone: MobileTone.success,
          icon: Icons.check_circle_outline,
          text: words(context, 'Appel terminé.', 'Roll finished.'),
          action: c.logbookEmpty
              ? words(context, 'Remplir le cahier', 'Fill in the logbook')
              : null,
          onAction: onLogbook,
        ),
        rows: c.students.value,
        submitted: c.attendanceSubmitted.value,
        busy: c.isBusy.value,
        savingDraft: c.draftWrites.writing.value,
        message: c.saveMessage.value,
        pending: c.draftPending.value,
        conflict: c.draftConflict.value,
        windowOpen: c.arrivalWindowActive,
        onBulk: c.markAllPresent,
        onFinish: c.completeAttendance,
        onSync: c.retryAttendanceDraft,
        schoolTime: c.schoolTime,
        onMove: (row, departure) => departure
            ? c.recordDeparture(row.studentId)
            : c.recordArrival(row.studentId),
        onSave: (row, status, comment, reason) async {
          if (reason != null) {
            await c.requestAttendanceCorrection(
              row.studentId,
              status,
              reason,
              teacherExplanation: comment,
            );
            return c.saveMessage.value ==
                    systemL10n().workflowCorrectionPending ||
                c.saveMessage.value == systemL10n().attendanceSavedLocally;
          }
          return c.setAttendanceStatus(row.studentId, status, reason: comment);
        },
      );
    });
  }
}

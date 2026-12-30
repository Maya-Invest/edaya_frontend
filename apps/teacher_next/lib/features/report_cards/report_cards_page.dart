import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/teacher_page.dart';
import '../../app/words.dart';
import '../context/academic_year_controller.dart';
import '../context/teacher_context_controller.dart';
import '../evaluations/evaluations_page.dart';
import '../evaluations/live_evaluations_controller.dart';
import '../evaluations/period_averages.dart';
import 'live_report_cards_controller.dart';

/// The report cards of the class one is responsible for.
class ReportCardsPage extends StatelessWidget {
  const ReportCardsPage({super.key});

  @override
  Widget build(BuildContext context) => LWatch(() {
    final evaluations = context.levit.find<LiveEvaluationsController>();
    final teacher = context.levit.find<TeacherContextController>();
    final mine = teacher.assignments.value.where((a) => a.isHomeroom).toList();
    final active = teacher.activeAssignment;
    // Only one class has report cards for most teachers: go straight to it.
    final own = active?.isHomeroom == true ? active : mine.firstOrNull;
    final periodId = evaluations.selectedPeriodId.value;
    return TeacherPage(
      title: context.tr.navReportCards,
      subtitle: own?.classLabel,
      aboutClass: mine.length > 1,
      parent: own == null
          ? '/home'
          : '/classes/${Uri.encodeComponent(own.classGroupId)}',
      child: own == null || periodId == null
          ? MobilePage(
              children: [
                if (teacher.isLoading.value)
                  const Center(child: CircularProgressIndicator())
                else
                  MobileNote(
                    icon: Icons.workspace_premium_outlined,
                    text: own == null
                        ? context.tr.reportCardsAreAvailableToTheHomeroomTeacher
                        : context.tr.noReportCardsPrepared,
                  ),
              ],
            )
          : ReportCardRosterPage(
              key: ValueKey((own.classGroupId, periodId)),
              classId: own.classGroupId,
              periodId: periodId,
              top: PeriodChoices(evaluations: evaluations),
            ),
    );
  });
}

class ReportCardRosterPage extends LScopedView<LiveReportCardRosterController> {
  const ReportCardRosterPage({
    super.key,
    required this.classId,
    required this.periodId,
    this.top,
  });

  final String classId, periodId;
  final Widget? top;

  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<LiveReportCardRosterController>(
        () => LiveReportCardRosterController(
          classGroupId: classId,
          periodId: periodId,
          teacherContext: scope.find<TeacherContextController>(),
          academicYear: scope.find<AcademicYearController>(),
          schoolClient: scope.find<SchoolClientFactory>(),
        ),
      );

  @override
  Widget buildView(
    BuildContext context,
    LiveReportCardRosterController controller,
  ) {
    final c = controller;
    final rows = c.students.value;
    final more = c.nextCursor.value != null;
    final ready = rows.where((r) => r.hasReportCard).toList();
    final todo = [
      for (final r in ready)
        if (!r.hasComment) r.studentId,
    ];
    final written = ready.length - todo.length;
    final colors = MobileColors.of(context);
    Future<void> open(String id) async {
      await context.push(
        '/report-cards/${Uri.encodeComponent(classId)}/${Uri.encodeComponent(periodId)}/${Uri.encodeComponent(id)}',
        // The comments left to write, to go from one to the next.
        extra: [
          for (final other in todo)
            if (other != id) other,
        ],
      );
      if (!c.isClosed) await c.load();
    }

    return MobilePage(
      storageKey: PageStorageKey(('report-cards', classId, periodId)),
      onRefresh: c.load,
      top: MobileOnFrame(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            ?top,
            if (ready.isNotEmpty && !more) ...[
              Text(
                todo.isEmpty
                    ? words(
                        context,
                        'Toutes les appréciations sont écrites',
                        'Every comment is written',
                      )
                    : words(
                        context,
                        '$written appréciation${written > 1 ? 's' : ''} sur ${ready.length}',
                        '$written of ${ready.length} comments',
                      ),
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: colors.onFrame),
              ),
              MobileBar(value: written / ready.length, onFrame: true),
            ],
          ],
        ),
      ),
      children: [
        if (c.loading.value && rows.isEmpty) const LinearProgressIndicator(),
        if (c.errorMessage.value.isNotEmpty) ...[
          MobileNote(
            icon: Icons.cloud_off_outlined,
            text: c.errorMessage.value,
            action: context.tr.retry,
            onAction: c.load,
          ),
          const SizedBox(height: 12),
        ],
        if (rows.isEmpty && !c.loading.value && c.errorMessage.value.isEmpty)
          MobileNote(icon: Icons.groups_outlined, text: context.tr.noStudents),
        if (rows.isNotEmpty)
          MobileRows(
            children: [
              for (final row in rows)
                MobileRow(
                  key: ValueKey('report-${row.studentId}'),
                  title: row.studentName,
                  subtitle: row.hasReportCard
                      ? null
                      : context.tr.reportCardNotGenerated,
                  below: !row.hasReportCard
                      ? null
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 6,
                          children: [
                            GradeLine({
                              'average': row.overallAverage,
                              'grading': row.grading,
                              'rank': row.rank,
                              'classSize': row.classSize,
                            }),
                            if (row.hasComment)
                              MobileStatus(
                                tone: MobileTone.success,
                                icon: Icons.check,
                                label: context.tr.commentEntered,
                              )
                            else
                              MobileStatus(
                                tone: MobileTone.warning,
                                icon: Icons.edit_outlined,
                                label: words(
                                  context,
                                  'Appréciation à écrire',
                                  'Comment to write',
                                ),
                              ),
                          ],
                        ),
                  onTap: row.hasReportCard ? () => open(row.studentId) : null,
                ),
            ],
          ),
        if (more)
          TextButton(
            onPressed: c.loading.value ? null : () => c.load(more: true),
            child: Text(context.tr.showMore),
          ),
      ],
    );
  }
}

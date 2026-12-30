import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/search_text.dart';
import '../../app/words.dart';
import '../../app/workspace_navigation.dart';
import '../../design/components/sheet_body.dart';
import '../report_cards/report_comment_page.dart';
import 'teacher_gradebook_controller.dart';

/// A result in one line: the mark, the rank and the school's word for it.
class GradeLine extends StatelessWidget {
  const GradeLine(this.result, {super.key});

  final Map result;

  @override
  Widget build(BuildContext context) {
    final summary = compactGradeSummary(context, result);
    final none = summary.visual.isEmpty;
    final scheme = Theme.of(context).colorScheme;
    return Text(
      none
          ? words(context, 'Pas encore de moyenne', 'No average yet')
          : summary.visual,
      semanticsLabel: none ? null : summary.spoken,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        color: none ? scheme.onSurfaceVariant : scheme.onSurface,
        fontWeight: none ? null : FontWeight.w600,
      ),
    );
  }
}

/// Each pupil's average in the subject, and the comment for the report card.
class PeriodAverages extends StatelessWidget {
  const PeriodAverages({super.key, required this.controller});

  final TeacherGradebookController controller;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final c = controller;
    String name(Map row) => '${row['firstName']} ${row['lastName']}'.trim();
    final rows = [...c.students.value]
      ..sort((a, b) => searchText(name(a)).compareTo(searchText(name(b))));
    Future<void> open(Map<String, dynamic> row) async {
      await showWorkspaceEditor<Object?>(
        context: context,
        wide: true,
        title: name(row),
        builder: (_, close) => _SubjectSummary(row: row, controller: c),
      );
      if (!c.isClosed) await c.load();
    }

    return MobilePage(
      storageKey: PageStorageKey((
        'averages',
        c.teacher.activeAssignmentId.value,
        c.evaluations.selectedPeriodId.value,
      )),
      onRefresh: c.load,
      children: [
        if (c.loading.value) const LinearProgressIndicator(),
        if (c.error.value.isNotEmpty)
          MobileNote(
            icon: Icons.cloud_off_outlined,
            text: c.error.value,
            action: context.tr.retry,
            onAction: c.load,
          )
        else if (rows.isEmpty && !c.loading.value)
          MobileNote(
            icon: Icons.groups_outlined,
            text: context.tr.noStudentsEnrolledInThisClassAndSubject,
          ),
        if (rows.isNotEmpty)
          MobileRows(
            children: [
              for (final row in rows)
                MobileRow(
                  key: ValueKey('average-${row['studentId']}'),
                  title: name(row),
                  below: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 6,
                    children: [
                      GradeLine(row),
                      if (row['comment'] case final Map comment)
                        if ((comment['text'] as String? ?? '').trim().isEmpty)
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
                  onTap: () => open(row),
                ),
            ],
          ),
      ],
    );
  });
}

class _SubjectSummary extends StatelessWidget {
  const _SubjectSummary({required this.row, required this.controller});

  final Map<String, dynamic> row;
  final TeacherGradebookController controller;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final comment = row['comment'] as Map?;
    final proposal = comment?['proposal'] as Map?;
    final waiting = proposal?['status'] == 'approved_pending_publication';
    final written = (comment?['text'] as String? ?? '').trim();
    Future<void> write() => showWorkspaceEditor<Object?>(
      context: context,
      title: context.tr.reportComment,
      builder: (_, close) => ReportCardCommentPage(
        classId: controller.teacher.activeAssignment!.classGroupId,
        periodId: controller.evaluations.selectedPeriodId.value!,
        rosterId: row['studentId'] as String,
        subjectId: controller.teacher.activeAssignment!.classSubjectId,
      ),
    );

    return SheetBody(
      children: [
        MobileCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.tr.periodAverage, style: text.labelLarge),
              GradeValue(
                averageText(
                  context,
                  (row['average'] as num?)?.toDouble(),
                  row['grading'] as Map?,
                ),
                row,
                style: text.headlineMedium,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (comment == null)
          MobileNote(
            icon: Icons.rate_review_outlined,
            text: context.tr.theCommentWillBeAvailableOnceTheSchool,
          )
        else
          MobileSection(
            title: context.tr.subjectCommentLabel,
            child: MobileCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 10,
                children: [
                  Text(
                    written.isEmpty ? context.tr.commentNeeded : written,
                    style: text.bodyLarge,
                  ),
                  if (proposal != null) ...[
                    MobileStatus(
                      tone: MobileTone.warning,
                      icon: Icons.hourglass_empty,
                      label: waiting
                          ? words(
                              context,
                              'Approuvée, en attente de publication',
                              'Approved, waiting to be published',
                            )
                          : context.tr.gradebookPending,
                    ),
                    Text(proposal['text'] as String, style: text.bodyLarge),
                  ],
                  FilledButton(
                    key: const ValueKey('write-comment'),
                    onPressed: write,
                    child: Text(
                      waiting ? context.tr.viewComment : context.tr.editComment,
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 20),
        if ((row['contributions'] as List).isNotEmpty)
          MobileSection(
            title: context.tr.workspaceEvaluations,
            child: MobileRows(
              children: [
                for (final result in (row['contributions'] as List).cast<Map>())
                  MobileRow(
                    title: result['title'] as String,
                    subtitle: [
                      if (result['coefficient'] case final num c)
                        context.tr.coefficient(formatGradeNumber(c)),
                      if (result['notes'] case final String notes) notes,
                    ].join(' · '),
                    maxSubtitleLines: 4,
                    below: GradeLine(result),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

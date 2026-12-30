import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../../app/grades.dart';
import '../../app/guardian_words.dart';
import '../../design/components/components.dart';
import 'period_results_controller.dart';
import 'period_results_scope.dart';
import 'results_page.dart';

class SubjectGradesPage extends LScopedView<PeriodResultsController> {
  const SubjectGradesPage({
    super.key,
    required this.periodId,
    required this.subject,
    this.expandedMark,
  });
  final String periodId, subject;
  final String? expandedMark;
  @override
  List<Object?> get args => [periodId, subject, expandedMark];

  @override
  void onConfigureScope(LevitScope scope) => scope.put<PeriodResultsController>(
    () => periodResultsFor(
      scope,
      periodId,
      subjectId: subject,
      focusMarkId: expandedMark,
    ),
  );
  @override
  Widget buildView(BuildContext context, PeriodResultsController controller) {
    if (controller.loading.value) {
      return const MobilePage(children: [LinearProgressIndicator()]);
    }
    if (controller.failed.value) {
      return MobilePage(
        children: [
          MobileNote(
            icon: Icons.cloud_off_outlined,
            text: words(
              context,
              'Impossible de charger les résultats.',
              'Unable to load results.',
            ),
            action: words(context, 'Réessayer', 'Retry'),
            onAction: () => controller.select(periodId),
          ),
        ],
      );
    }
    final subjects = [
      for (final row in controller.sections)
        if (row['sectionKind'] == 'subject') row else ...sectionChildren(row),
    ];
    final section = subjects
        .where(
          (s) => s['subjectId'] == subject || s['classSubjectId'] == subject,
        )
        .firstOrNull;
    if (section == null) {
      return MobilePage(
        children: [
          MobileNote(
            text: words(
              context,
              'Matière indisponible.',
              'Subject unavailable.',
            ),
          ),
        ],
      );
    }
    final marks = controller.marks
        .where(
          (m) =>
              m['subjectId'] == section['subjectId'] ||
              m['classSubjectId'] == section['classSubjectId'],
        )
        .toList();
    final published = controller.result.value?['state'] == 'published';
    final rank = section['rank'];
    final count = section['participantCount'] ?? section['classSize'];
    final comment = section['comment'];
    return MobilePage(
      onRefresh: () => controller.select(periodId),
      top: ResultHeadline(
        over:
            '${controller.result.value?['periodName'] ?? controller.periods.value.where((p) => p['id'] == periodId).firstOrNull?['name'] ?? ''}',
        title: '${section['name']}',
        result: section,
        published: published,
        missing: words(context, 'Pas encore de moyenne', 'No average yet'),
        facts: [
          if (section['coefficient'] is num)
            context.tr.coefficient(
              gradeNumber(context, section['coefficient'] as num),
            ),
          if (rank is int && count is int && rank > 0 && rank <= count)
            context.tr.rankLabel(rank, count),
        ],
      ),
      children: [
        if (comment is String && comment.trim().isNotEmpty) ...[
          MobileCard(
            padding: EdgeInsets.zero,
            child: MobileRow(
              icon: Icons.format_quote,
              title: words(
                context,
                'Appréciation de l’enseignant',
                'Teacher’s comment',
              ),
              subtitle: comment,
            ),
          ),
          const SizedBox(height: 20),
        ],
        MobileSectionTitle(
          title: words(
            context,
            marks.length == 1 ? '1 note' : '${marks.length} notes',
            marks.length == 1 ? '1 mark' : '${marks.length} marks',
          ),
        ),
        if (marks.isEmpty)
          MobileNote(
            text: words(
              context,
              'Aucune note disponible.',
              'No marks available.',
            ),
          )
        else
          MobileRows(
            children: [
              for (final mark in marks)
                _MarkRow(
                  key: ValueKey(mark['id']),
                  mark: mark,
                  focused: mark['id'] == expandedMark,
                ),
            ],
          ),
        if (controller.result.value?['nextCursor'] != null) ...[
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: controller.loadingMore.value
                ? null
                : controller.loadMore,
            child: Text(
              controller.pageFailed.value
                  ? words(context, 'Réessayer', 'Retry')
                  : words(context, 'Afficher plus de notes', 'Load more marks'),
            ),
          ),
        ],
      ],
    );
  }
}

/// A mark with everything said about it, nothing to unfold.
class _MarkRow extends StatelessWidget {
  const _MarkRow({super.key, required this.mark, required this.focused});

  final Map<String, dynamic> mark;

  /// The mark a notification or a link pointed to.
  final bool focused;

  @override
  Widget build(BuildContext context) {
    final withheld =
        mark['designation'] == 'absent' || mark['designation'] == 'exempt';
    final grade = withheld ? null : gradeParts(context, mark);
    final date = DateTime.tryParse('${mark['date'] ?? ''}');
    return MobileRow(
      selected: focused,
      title: '${mark['title']}',
      subtitle: [
        [
          if (date != null)
            DateFormat.yMMMd(
              Localizations.localeOf(context).languageCode,
            ).format(date),
          if (mark['coefficient'] is num)
            words(
              context,
              'Coef. ${gradeNumber(context, mark['coefficient'] as num)}',
              'Coef. ${gradeNumber(context, mark['coefficient'] as num)}',
            ),
          ?grade?.mention,
        ].join(' · '),
        for (final field in ['notes', 'description', 'instructions'])
          if (mark[field] is String &&
              (mark[field] as String).trim().isNotEmpty)
            (mark[field] as String).trim(),
      ].where((line) => line.isNotEmpty).join('\n'),
      trailing: grade == null
          ? Text(
              officialMarkLabel(context, mark),
              style: Theme.of(context).textTheme.titleMedium,
            )
          : GradeText(grade, size: MobileText.section),
      below: grade == null ? null : MobileBar(value: grade.share),
    );
  }
}

String markLabel(BuildContext context, Map<String, dynamic> mark) =>
    officialMarkLabel(context, mark);

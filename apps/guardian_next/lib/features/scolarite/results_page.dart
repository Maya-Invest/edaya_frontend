import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../../app/grades.dart';
import '../../app/guardian_words.dart';
import '../../design/components/components.dart';
import 'period_results_controller.dart';
import 'period_results_scope.dart';
import 'report_card_controller.dart';

List<Map<String, dynamic>> sectionChildren(Map<String, dynamic> row) =>
    (row['subResults'] as List? ?? [])
        .map((r) => Map<String, dynamic>.from(r as Map))
        .toList();

class ResultsPage extends LScopedView<PeriodResultsController> {
  const ResultsPage({super.key, this.period});
  final String? period;
  @override
  List<Object?> get args => [period];

  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<PeriodResultsController>(() => periodResultsFor(scope, period));
  @override
  Widget buildView(BuildContext context, PeriodResultsController controller) {
    final data = controller.result.value;
    final selected = controller.selectedPeriod.value;
    return MobilePage(
      storageKey: const PageStorageKey('results'),
      onRefresh: () => selected == null
          ? controller.initialize()
          : controller.select(selected),
      top: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          if (controller.periods.value.length > 1)
            MobileChoices<String>(
              values: [
                for (final p in controller.periods.value) p['id'] as String,
              ],
              selected: selected,
              labelOf: (id) {
                final p = controller.periods.value.firstWhere(
                  (row) => row['id'] == id,
                );
                return '${p['name'] ?? p['label'] ?? id}';
              },
              onSelected: controller.select,
            ),
          if (data != null)
            ResultHeadline(
              over: [
                words(context, 'Moyenne générale', 'Overall average'),
                // A lone period has no selector to name it.
                if (controller.periods.value.length == 1)
                  '${controller.periods.value.single['name'] ?? ''}',
              ].where((part) => part.isNotEmpty).join(' · '),
              result: data,
              published: data['state'] == 'published',
              missing: data['calculationReady'] == true
                  ? words(context, 'Pas encore de moyenne', 'No average yet')
                  : words(
                      context,
                      'Moyenne en cours de calcul',
                      'Average being calculated',
                    ),
              action: data['reportId'] is String
                  ? _ReportDownload(
                      key: ValueKey(data['reportId']),
                      reportId: data['reportId'] as String,
                    )
                  : null,
            ),
        ],
      ),
      children: [
        if (controller.loading.value) const LinearProgressIndicator(),
        if (controller.failed.value)
          _Retry(
            onTap: () => selected == null
                ? controller.initialize()
                : controller.select(selected),
          ),
        if (!controller.loading.value &&
            !controller.failed.value &&
            controller.periods.value.isEmpty)
          MobileNote(
            text: words(
              context,
              'Aucune période disponible.',
              'No periods available.',
            ),
          ),
        if (data != null)
          ..._results(context, data, controller.sections, (subject) {
            context.push(
              Uri(
                path:
                    '/scolarite/period/$selected/subject/${subject['subjectId'] ?? subject['classSubjectId']}',
                queryParameters: {'year': controller.yearId},
              ).toString(),
            );
          }),
      ],
    );
  }

  List<Widget> _results(
    BuildContext context,
    Map<String, dynamic> data,
    List<Map<String, dynamic>> sections,
    ValueChanged<Map<String, dynamic>> open,
  ) {
    final loose = [
      for (final row in sections)
        if (row['sectionKind'] != 'module') row,
    ];
    final modules = [
      for (final row in sections)
        if (row['sectionKind'] == 'module') row,
    ];
    final comments = [
      for (final (key, author) in [
        (
          'teacherComment',
          words(context, 'Appréciation de l’enseignant', 'Teacher’s comment'),
        ),
        (
          'principalComment',
          words(context, 'Appréciation de la direction', 'Head’s comment'),
        ),
      ])
        if (data[key] is String && (data[key] as String).trim().isNotEmpty)
          MobileRow(
            icon: Icons.format_quote,
            title: author,
            subtitle: data[key] as String,
          ),
    ];
    return [
      if (comments.isNotEmpty) ...[
        MobileRows(children: comments),
        const SizedBox(height: 20),
      ],
      if (sections.isEmpty)
        MobileNote(
          icon: Icons.assessment_outlined,
          text: words(
            context,
            'Aucun résultat disponible pour cette période.',
            'No results available for this period.',
          ),
        )
      else ...[
        _Extremes([
          ...loose,
          for (final module in modules) ...sectionChildren(module),
        ]),
        if (loose.isNotEmpty) ...[
          MobileSectionTitle(title: context.tr.academicSubjects),
          MobileRows(
            children: [
              for (final subject in loose)
                _SubjectRow(subject: subject, onOpen: () => open(subject)),
            ],
          ),
          const SizedBox(height: 20),
        ],
        for (final module in modules) ...[
          _ModuleTitle(module),
          MobileRows(
            children: [
              for (final subject in sectionChildren(module))
                _SubjectRow(subject: subject, onOpen: () => open(subject)),
            ],
          ),
          const SizedBox(height: 20),
        ],
      ],
    ];
  }
}

/// A result on the frame: the figure first, then how far it can be trusted.
class ResultHeadline extends StatelessWidget {
  const ResultHeadline({
    super.key,
    required this.over,
    required this.result,
    required this.published,
    required this.missing,
    this.title,
    this.facts = const [],
    this.action,
  });

  final String over, missing;
  final String? title;
  final Map<String, dynamic> result;
  final bool published;
  final List<String> facts;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = MobileColors.of(context);
    final text = Theme.of(context).textTheme;
    final grade = gradeParts(context, result);
    return MobileOnFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            over,
            style: text.labelLarge?.copyWith(color: colors.frameAccent),
          ),
          if (title != null) ...[
            const SizedBox(height: 2),
            MobileDisplay(
              child: Text(
                title!,
                style: text.titleLarge?.copyWith(
                  fontSize: MobileText.title,
                  height: 1.2,
                  color: colors.onFrame,
                ),
              ),
            ),
          ],
          const SizedBox(height: 4),
          if (grade == null)
            Text(
              missing,
              style: text.titleMedium?.copyWith(color: colors.onFrame),
            )
          else ...[
            MobileDisplay(child: GradeText(grade, size: MobileText.hero)),
            const SizedBox(height: 10),
            MobileBar(value: grade.share, onFrame: true),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              published
                  ? FrameStatus(
                      icon: Icons.verified_outlined,
                      color: MobileFrameTone.ok,
                      label: words(
                        context,
                        'Bulletin publié',
                        'Report published',
                      ),
                    )
                  : FrameStatus(
                      icon: Icons.pending_outlined,
                      color: MobileFrameTone.warn,
                      label: words(
                        context,
                        'Résultats provisoires',
                        'Provisional results',
                      ),
                    ),
              if (grade?.mention != null)
                FrameStatus(
                  icon: Icons.workspace_premium_outlined,
                  label: grade!.mention!,
                ),
            ],
          ),
          if (facts.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              facts.join(' · '),
              style: text.bodyMedium?.copyWith(color: colors.onFrameMuted),
            ),
          ],
          if (action != null) ...[const SizedBox(height: 14), action!],
        ],
      ),
    );
  }
}

/// The two ends of the list, once there are enough subjects to compare.
class _Extremes extends StatelessWidget {
  const _Extremes(this.subjects);

  final List<Map<String, dynamic>> subjects;

  @override
  Widget build(BuildContext context) {
    final graded = [
      for (final row in subjects)
        if (gradeParts(context, row) case final parts?)
          (name: '${row['name']}', grade: parts),
    ]..sort((a, b) => b.grade.share.compareTo(a.grade.share));
    if (graded.length < 4 ||
        graded.first.grade.share == graded.last.grade.share) {
      return const SizedBox.shrink();
    }
    Widget tile(
      IconData icon,
      String label,
      ({String name, GradeParts grade}) row,
    ) => MobileCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Row(
            spacing: 6,
            children: [
              Icon(
                icon,
                size: 18,
                color: Theme.of(context).colorScheme.primary,
              ),
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          MobileDisplay(child: GradeText(row.grade, size: MobileText.tile)),
          Text(row.name, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: MobileTiles(
        children: [
          tile(
            Icons.trending_up,
            words(context, 'La plus haute', 'Highest'),
            graded.first,
          ),
          tile(
            Icons.trending_down,
            words(context, 'La plus basse', 'Lowest'),
            graded.last,
          ),
        ],
      ),
    );
  }
}

class _ModuleTitle extends StatelessWidget {
  const _ModuleTitle(this.module);

  final Map<String, dynamic> module;

  @override
  Widget build(BuildContext context) {
    final grade = gradeParts(context, module);
    final comment = module['comment'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: MobileSectionTitle(
                title:
                    module['name']?.toString() ?? context.tr.academicSubjects,
              ),
            ),
            if (grade != null) GradeText(grade, size: MobileText.section),
          ],
        ),
        if (comment is String && comment.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(comment),
          ),
      ],
    );
  }
}

class _SubjectRow extends StatelessWidget {
  const _SubjectRow({required this.subject, required this.onOpen});

  final Map<String, dynamic> subject;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final grade = gradeParts(context, subject);
    final rank = subject['rank'];
    final count = subject['participantCount'] ?? subject['classSize'];
    final comment = subject['comment'];
    return MobileRow(
      title: '${subject['name']}',
      subtitle: [
        if (grade == null) words(context, 'Pas encore de note', 'No mark yet'),
        if (subject['coefficient'] is num)
          words(
            context,
            'Coef. ${gradeNumber(context, subject['coefficient'] as num)}',
            'Coef. ${gradeNumber(context, subject['coefficient'] as num)}',
          ),
        if (rank is int && count is int && rank > 0 && rank <= count)
          words(
            context,
            'Rang ${compactRank(rank, count, 'fr')}',
            'Rank ${compactRank(rank, count, 'en')}',
          ),
        ?grade?.mention,
        if (comment is String && comment.trim().isNotEmpty) comment.trim(),
      ].join(' · '),
      trailing: grade == null
          ? null
          : GradeText(grade, size: MobileText.section),
      below: grade == null ? null : MobileBar(value: grade.share),
      onTap: onOpen,
    );
  }
}

class _ReportDownload extends LScopedView<ReportCardController> {
  const _ReportDownload({super.key, required this.reportId});
  final String reportId;
  @override
  void onConfigureScope(LevitScope scope) => scope.put<ReportCardController>(
    () => ReportCardController(
      reportCardId: reportId,
      downloadOnly: true,
      schoolClient: scope.find<SchoolClientFactory>(),
    ),
  );
  @override
  Widget buildView(BuildContext context, ReportCardController controller) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OutlinedButton.icon(
            onPressed:
                controller.downloadStatus.value ==
                    ReportCardPdfStatus.downloading
                ? null
                : controller.downloadPdf,
            icon: const Icon(Icons.download_outlined),
            label: Text(
              words(context, 'Télécharger le bulletin', 'Download report card'),
            ),
          ),
          if (controller.downloadMessage.value.isNotEmpty)
            Text(controller.downloadMessage.value),
        ],
      );
}

class _Retry extends StatelessWidget {
  const _Retry({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: MobileNote(
      icon: Icons.cloud_off_outlined,
      text: words(
        context,
        'Impossible de charger les résultats.',
        'Unable to load results.',
      ),
      action: words(context, 'Réessayer', 'Retry'),
      onAction: onTap,
    ),
  );
}

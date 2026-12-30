import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../../app/guardian_words.dart';
import '../../design/components/components.dart';
import '../../live/runtime.dart';
import '../../mock/mock_store.dart' hide SubjectProgressSummary;
import '../context/academic_year_controller.dart';
import '../context/student_context_controller.dart';
import 'progress_controller.dart';

class ProgressOverviewPage extends StatelessWidget {
  const ProgressOverviewPage({super.key, this.subjectId});
  final String? subjectId;
  @override
  Widget build(BuildContext context) {
    if (prototypeIsLive(context))
      return _LiveProgress(key: ValueKey(subjectId), subjectId: subjectId);
    final store = context.levit.find<MockStore>();
    return ListenableBuilder(
      listenable: store,
      builder: (_, _) => _ProgressContent(
        subjectId: subjectId,
        summaries: [
          for (final s in store.subjectProgressSummaries)
            SubjectProgressSummary(
              subject: s.subject,
              classSubjectId: s.subject,
              progress: s.progress,
              status: s.status,
              topicCount: s.topicCount,
              completed: store
                  .topicsForSubject(s.subject)
                  .where((t) => t.progress >= 1)
                  .length,
            ),
        ],
        topics: {
          for (final s in store.subjectProgressSummaries)
            s.subject: [
              for (final t in store.topicsForSubject(s.subject))
                ProgressTopic(
                  id: t.title,
                  title: t.title,
                  progress: t.progress,
                  status: t.status,
                ),
            ],
        },
      ),
    );
  }
}

class _LiveProgress extends LScopedView<ProgressController> {
  const _LiveProgress({super.key, this.subjectId});
  final String? subjectId;
  @override
  void onConfigureScope(LevitScope scope) => scope.put<ProgressController>(
    () => ProgressController(
      subjectId: subjectId,
      studentContext: scope.find<StudentContextController>(),
      academicYear: scope.find<AcademicYearController>(),
      schoolClient: scope.find<SchoolClientFactory>(),
    ),
  );
  @override
  Widget buildView(BuildContext context, ProgressController controller) =>
      _ProgressContent(
        subjectId: subjectId,
        summaries: controller.summaries.value,
        topics: controller.topicsBySubject.value,
        busy: controller.isBusy.value,
        error: controller.errorMessage.value,
        refresh: controller.load,
      );
}

class _ProgressContent extends StatelessWidget {
  const _ProgressContent({
    required this.summaries,
    required this.topics,
    this.subjectId,
    this.busy = false,
    this.error = '',
    this.refresh,
  });
  final List<SubjectProgressSummary> summaries;
  final Map<String, List<ProgressTopic>> topics;
  final String? subjectId;
  final bool busy;
  final String error;
  final Future<void> Function()? refresh;
  @override
  Widget build(BuildContext context) {
    final subject = summaries
        .where((s) => s.classSubjectId == subjectId)
        .firstOrNull;
    final rows = subjectId == null ? summaries : [?subject];
    final overall = rows.isEmpty
        ? 0.0
        : rows.fold<double>(0, (sum, s) => sum + s.progress) / rows.length;
    final chapters = topics[subject?.classSubjectId] ?? const <ProgressTopic>[];
    return MobilePage(
      storageKey: PageStorageKey(('progress', subjectId)),
      onRefresh: refresh,
      top: rows.isEmpty
          ? null
          : _Overview(
              value: overall,
              over: subject == null
                  ? words(context, 'Toutes les matières', 'All subjects')
                  : words(context, 'Programme de l’année', 'This year’s plan'),
              title:
                  subject?.subject ??
                  words(
                    context,
                    'du programme vu en moyenne',
                    'of the curriculum covered on average',
                  ),
              detail: subject == null ? null : _chapters(context, subject),
              action: subject == null
                  ? null
                  : OutlinedButton.icon(
                      onPressed: () => context.push(
                        '/scolarite/progress/${Uri.encodeComponent(subject.classSubjectId)}/cahier',
                      ),
                      icon: const Icon(Icons.menu_book_outlined),
                      label: Text(context.tr.logbook),
                    ),
            ),
      children: [
        if (busy) const LinearProgressIndicator(),
        if (error.isNotEmpty)
          MobileNote(
            icon: Icons.cloud_off_outlined,
            text: error,
            action: context.tr.retry,
            onAction: refresh,
          ),
        if (subjectId == null && summaries.isNotEmpty)
          MobileRows(
            children: [
              for (final s in summaries)
                MobileRow(
                  title: s.subject,
                  subtitle: _chapters(context, s),
                  trailing: Text(
                    '${(s.progress * 100).round()} %',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  below: MobileBar(value: s.progress),
                  onTap: () => context.push(
                    '/scolarite/progress/${Uri.encodeComponent(s.classSubjectId)}',
                  ),
                ),
            ],
          ),
        if (chapters.isNotEmpty) ...[
          MobileSectionTitle(title: words(context, 'Chapitres', 'Chapters')),
          for (final (index, topic) in chapters.indexed)
            _Chapter(
              topic: topic,
              first: index == 0,
              last: index == chapters.length - 1,
            ),
        ],
        if (!busy &&
            error.isEmpty &&
            (subjectId == null
                ? summaries.isEmpty
                : subject == null || subject.topicCount == 0))
          MobileNote(
            icon: Icons.menu_book_outlined,
            text: context.tr.logbookEmptyCurriculum,
          ),
      ],
    );
  }

  static String _chapters(BuildContext context, SubjectProgressSummary s) =>
      s.topicCount == 0
      ? context.tr.logbookEmptyCurriculum
      : [
          words(
            context,
            '${s.completed} chapitre${s.completed > 1 ? 's' : ''} sur ${s.topicCount} terminé${s.completed > 1 ? 's' : ''}',
            '${s.completed} of ${s.topicCount} chapters finished',
          ),
          if (s.ongoing > 0)
            words(context, '${s.ongoing} en cours', '${s.ongoing} under way'),
        ].join(' · ');

  static String _state(BuildContext context, ProgressTopic topic) =>
      topic.progress >= 1
      ? words(context, 'Terminé', 'Finished')
      : topic.inProgress || topic.progress > 0
      ? words(context, 'En cours', 'Under way')
      : words(context, 'À venir', 'Still to come');
}

class _Overview extends StatelessWidget {
  const _Overview({
    required this.value,
    required this.over,
    required this.title,
    this.detail,
    this.action,
  });

  final double value;
  final String over, title;
  final String? detail;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = MobileColors.of(context);
    final text = Theme.of(context).textTheme;
    return MobileOnFrame(
      child: Row(
        spacing: 16,
        children: [
          MobileRing(
            value: value,
            size: 88,
            onFrame: true,
            child: Text(
              '${(value * 100).round()} %',
              style: text.titleLarge?.copyWith(color: colors.onFrame),
            ),
          ),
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
                    style: text.titleLarge?.copyWith(
                      fontSize: MobileText.section,
                      height: 1.25,
                      color: colors.onFrame,
                    ),
                  ),
                ),
                if (detail != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    detail!,
                    style: text.bodyMedium?.copyWith(
                      color: colors.onFrameMuted,
                    ),
                  ),
                ],
                if (action != null) ...[const SizedBox(height: 10), action!],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A step on the year's path: behind, here, or ahead.
class _Chapter extends StatelessWidget {
  const _Chapter({
    required this.topic,
    required this.first,
    required this.last,
  });

  final ProgressTopic topic;
  final bool first, last;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final done = topic.progress >= 1;
    final here = !done && (topic.inProgress || topic.progress > 0);
    final line = ColoredBox(color: scheme.outlineVariant);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          SizedBox(
            width: 24,
            child: Column(
              children: [
                SizedBox(width: 2, height: 14, child: first ? null : line),
                Icon(
                  done
                      ? Icons.check_circle
                      : here
                      ? Icons.timelapse
                      : Icons.radio_button_unchecked,
                  size: 22,
                  color: done
                      ? MobileColors.of(context).ok
                      : here
                      ? scheme.primary
                      : scheme.outline,
                ),
                Expanded(child: SizedBox(width: 2, child: last ? null : line)),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: MobileCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                borderColor: here ? scheme.primary : null,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 2,
                  children: [
                    Text(
                      topic.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontSize: MobileText.row,
                      ),
                    ),
                    Text(
                      here && topic.progress > 0
                          ? '${_ProgressContent._state(context, topic)} · ${(topic.progress * 100).round()} %'
                          : _ProgressContent._state(context, topic),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontSize: MobileText.detail,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    if (here && topic.progress > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: MobileBar(value: topic.progress),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

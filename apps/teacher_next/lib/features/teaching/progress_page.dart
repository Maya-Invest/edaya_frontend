import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/teacher_page.dart';
import '../../app/when.dart';
import '../../app/words.dart';
import '../context/teacher_context_controller.dart';
import 'live_class_workspace_controller.dart';
import 'teaching_models.dart';

/// How far one class is through the programme, and the lessons behind it.
class ProgressPage extends StatelessWidget {
  const ProgressPage({super.key});

  @override
  Widget build(BuildContext context) => LWatch(() {
    final teacher = context.levit.find<TeacherContextController>();
    final active = teacher.activeAssignment;
    return TeacherPage(
      title: words(context, 'Programme', 'Curriculum'),
      aboutClass: true,
      parent: active == null
          ? '/home'
          : '/classes/${Uri.encodeComponent(active.classGroupId)}',
      child: active?.classSubjectId == null
          ? MobilePage(
              children: [
                if (teacher.isLoading.value)
                  const Center(child: CircularProgressIndicator())
                else
                  MobileNote(
                    icon: Icons.route_outlined,
                    text: context.tr.noTeachingAssignmentSelected,
                  ),
              ],
            )
          : _Progress(key: ValueKey(active!.id), id: active.classGroupId),
    );
  });
}

class _Progress extends LScopedView<LiveClassWorkspaceController> {
  const _Progress({super.key, required this.id});

  final String id;

  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<LiveClassWorkspaceController>(
        () => LiveClassWorkspaceController(
          classGroupId: id,
          teacherContext: scope.find<TeacherContextController>(),
          schoolClient: scope.find<SchoolClientFactory>(),
        ),
      );

  @override
  Widget buildView(BuildContext context, LiveClassWorkspaceController c) {
    final overview = c.progressOverview.value;
    final entries = c.logbookEntries.value;
    final pageError = c.logbookPageError.value;
    final teacher = context.levit.find<TeacherContextController>();
    final colors = MobileColors.of(context);
    final waiting = [
      if (c.loading.value) const LinearProgressIndicator(),
      if (c.errorMessage.value.isNotEmpty) ...[
        MobileNote(
          icon: Icons.cloud_off_outlined,
          text: c.errorMessage.value,
          action: context.tr.retry,
          onAction: c.load,
        ),
        const SizedBox(height: 12),
      ],
    ];
    return Column(
      children: [
        if (overview != null && overview.chapterCount > 0)
          MobileWidth(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: MobileOnFrame(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [
                    Text(
                      '${overview.classSubjectCompletedPercentage} % · ${context.tr.logbookChapterCounts(overview.completedChapterCount, overview.chapterCount, overview.ongoingChapterCount)}',
                      style: Theme.of(
                        context,
                      ).textTheme.bodyMedium?.copyWith(color: colors.onFrame),
                    ),
                    MobileBar(
                      value: overview.classSubjectCompletedPercentage / 100,
                      onFrame: true,
                    ),
                  ],
                ),
              ),
            ),
          ),
        Expanded(
          child: WorkspaceTabs(
            values: const ['chapters', 'logbook'],
            labels: [context.tr.workspaceChapters, context.tr.logbook],
            children: [
              MobilePage(
                storageKey: PageStorageKey(('chapters', id)),
                onRefresh: c.load,
                children: [
                  ...waiting,
                  if (overview?.chapterCount == 0)
                    MobileNote(
                      icon: Icons.route_outlined,
                      text: context.tr.logbookEmptyCurriculum,
                    ),
                  if (overview != null && overview.matters.isNotEmpty)
                    MobileRows(
                      children: [
                        for (final (index, m) in overview.matters.indexed)
                          _chapter(context, index, m),
                      ],
                    ),
                ],
              ),
              MobilePage(
                storageKey: PageStorageKey(('logbook', id)),
                onRefresh: c.load,
                children: [
                  ...waiting,
                  if (entries.isEmpty && c.logbookReady.value)
                    MobileNote(
                      icon: Icons.menu_book_outlined,
                      text: context.tr.noCompletedLogbook,
                    ),
                  if (entries.isNotEmpty)
                    MobileRows(
                      children: [
                        for (final entry in entries)
                          MobileRow(
                            icon: Icons.menu_book_outlined,
                            title: entry.displayLabel,
                            subtitle: dayText(
                              context,
                              teacher.schoolTime(entry.startsAt),
                            ),
                            onTap: () async {
                              await context.push(
                                '/session/${Uri.encodeComponent(entry.lessonSessionId)}?tab=logbook',
                              );
                              if (!c.isClosed) await c.loadTeachingData();
                            },
                          ),
                      ],
                    ),
                  if (pageError.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    MobileNote(icon: Icons.cloud_off_outlined, text: pageError),
                  ],
                  if (c.nextLogbookCursor.value != null)
                    TextButton(
                      onPressed: c.loadingMore.value ? null : c.loadMoreLogbook,
                      child: Text(
                        pageError.isEmpty
                            ? context.tr.showMore
                            : context.tr.retry,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _chapter(BuildContext context, int index, TeachingMatterProgress m) {
    final (icon, color, label) = switch (m.status) {
      TeachingMatterStatus.completed => (
        Icons.check_circle,
        MobileColors.of(context).ok,
        context.tr.matterStatusCompleted,
      ),
      TeachingMatterStatus.inProgress => (
        Icons.timelapse,
        Theme.of(context).colorScheme.primary,
        context.tr.matterStatusInProgress,
      ),
      TeachingMatterStatus.notStarted => (
        Icons.radio_button_unchecked,
        null,
        context.tr.matterStatusNotStarted,
      ),
    };
    return MobileRow(
      icon: icon,
      iconColor: color,
      title: '${index + 1}. ${m.name}',
      subtitle: label,
    );
  }
}

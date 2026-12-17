import '../../design/workspace_layout.dart';
import 'package:edaya_shared/edaya_shared.dart';
import '../context/teacher_context_controller.dart';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../design/colors.dart';
import '../../design/components/components.dart';
import '../../design/spacing.dart';
import '../../live/runtime.dart';
import '../../mock/mock_store.dart';
import '../context/store_bound_controller.dart';
import 'family_feedback_controller.dart';

class FamilyFeedbackListPage extends StatefulWidget {
  const FamilyFeedbackListPage({super.key, this.listVisible = true});

  final bool listVisible;

  @override
  State<FamilyFeedbackListPage> createState() => _FamilyFeedbackListState();
}

class _FamilyFeedbackListState extends State<FamilyFeedbackListPage> {
  bool _hasOpened = false;

  @override
  Widget build(BuildContext context) {
    if (widget.listVisible) _hasOpened = true;
    if (!_hasOpened) return const SizedBox.shrink();
    if (prototypeIsLive(context)) {
      return const _LiveFamilyFeedbackListPage();
    }
    return const _MockFamilyFeedbackListPage();
  }
}

class FamilyFeedbackDetailPage extends StatelessWidget {
  const FamilyFeedbackDetailPage({
    super.key,
    required this.feedbackId,
    this.fromHome = false,
  });

  final String feedbackId;
  final bool fromHome;

  @override
  Widget build(BuildContext context) {
    if (prototypeIsLive(context)) {
      return _LiveFamilyFeedbackDetailPage(
        key: ValueKey(feedbackId),
        feedbackId: feedbackId,
        fromHome: fromHome,
      );
    }
    return _MockFamilyFeedbackDetailPage(
      feedbackId: feedbackId,
      fromHome: fromHome,
    );
  }
}

class _MockFamilyFeedbackListPage extends LScopedView<StoreBoundController> {
  const _MockFamilyFeedbackListPage();

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<StoreBoundController>(
      () => StoreBoundController(scope.find<MockStore>()),
    );
  }

  @override
  Widget buildView(BuildContext context, StoreBoundController controller) {
    controller.storeTick.value;
    final items = controller.store.familyFeedback;
    final embedded = ModalRoute.of(context) is ModalBottomSheetRoute;

    return PrototypeDetailScaffold(
      fallbackRoute: '/evaluations',
      title: context.tr.teacherTaskFamilyFeedback,
      embedded: embedded,
      body: ListView(
        padding: const EdgeInsets.all(PrototypeSpacing.md),
        children: [
          for (final item in items) ...[
            ListRow(
              title: item.title,
              subtitle: item.subtitle,
              badge: item.open ? context.tr.inboxStatusNew : context.tr.archive,
              badgeTone: item.open ? SemanticTone.warning : SemanticTone.info,
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.go('/evaluations/avis/${item.id}'),
            ),
            const SizedBox(height: PrototypeSpacing.xs),
          ],
        ],
      ),
    );
  }
}

class _MockFamilyFeedbackDetailPage extends LScopedView<StoreBoundController> {
  const _MockFamilyFeedbackDetailPage({
    required this.feedbackId,
    required this.fromHome,
  });

  final String feedbackId;
  final bool fromHome;

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<StoreBoundController>(
      () => StoreBoundController(scope.find<MockStore>()),
    );
  }

  @override
  Widget buildView(BuildContext context, StoreBoundController controller) {
    controller.storeTick.value;
    final item = controller.store.familyFeedbackById(feedbackId);
    final embedded = ModalRoute.of(context) is ModalBottomSheetRoute;

    return PrototypeDetailScaffold(
      fallbackRoute: fromHome ? '/home' : '/evaluations/avis',
      title: item?.title ?? context.tr.feedback,
      embedded: embedded && !fromHome,
      body: ListView(
        padding: const EdgeInsets.all(PrototypeSpacing.md),
        children: [
          Text(item?.subtitle ?? context.tr.resultNotFound),
          const SizedBox(height: PrototypeSpacing.md),
          Text(
            item?.open == true
                ? context.tr.newFeedbackIsAvailablePastFeedbackStaysUnder
                : context.tr.archivedResultsForThisCampaign,
          ),
        ],
      ),
    );
  }
}

class _LiveFamilyFeedbackListPage
    extends LScopedView<LiveFamilyFeedbackController> {
  const _LiveFamilyFeedbackListPage();

  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<LiveFamilyFeedbackController>(
        () => LiveFamilyFeedbackController(
          session: scope.find<AppSessionController>(),
          schoolClient: scope.find<SchoolClientFactory>(),
          teacherContext: scope.find<TeacherContextController>(),
        ),
      );

  @override
  Widget buildView(
    BuildContext context,
    LiveFamilyFeedbackController controller,
  ) {
    Widget tile(TeacherFamilyFeedbackResult item) => ListTile(
      title: Text(
        '${item.title} · ${item.className} · ${item.subjectName}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        context.tr.surveyResponseRatio(
          item.completedSlotCount,
          item.eligibleSlotCount,
        ),
      ),
      onTap: () => context.push(
        '/evaluations/avis/${Uri.encodeComponent(item.targetId)}',
      ),
    );
    final tc = controller.teacherContext!;
    return DataState(
      status: tc.activeAssignment?.classSubjectId == null && tc.isLoading.value
          ? DataStatus.loading
          : controller.status.value,
      emptyMessage: tc.activeAssignment?.classSubjectId == null
          ? context.tr.noTeachingAssignmentSelected
          : context.tr.noFeedbackPublishedForThisClassAndSubject,
      errorMessage: context.tr.familyFeedbackLoadFailed,
      onRetry: controller.load,
      child: ListView(
        children: [for (final item in controller.results.value) tile(item)],
      ),
    );
  }
}

class _LiveFamilyFeedbackDetailPage
    extends LScopedView<LiveFamilyFeedbackController> {
  const _LiveFamilyFeedbackDetailPage({
    super.key,
    required this.feedbackId,
    required this.fromHome,
  });

  final String feedbackId;
  final bool fromHome;

  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<LiveFamilyFeedbackController>(
        () => LiveFamilyFeedbackController(
          session: scope.find<AppSessionController>(),
          schoolClient: scope.find<SchoolClientFactory>(),
          teacherContext: scope.find<TeacherContextController>(),
          feedbackId: feedbackId,
        ),
      );

  @override
  Widget buildView(
    BuildContext context,
    LiveFamilyFeedbackController controller,
  ) {
    final item = controller.resultById(feedbackId);
    final embedded = ModalRoute.of(context) is ModalBottomSheetRoute;
    return PrototypeDetailScaffold(
      fallbackRoute: fromHome ? '/home' : '/evaluations/avis',
      title: context.tr.teacherTaskFamilyFeedback,
      embedded: embedded && !fromHome,
      body: item == null
          ? EmptyState(
              title: context.tr.feedback,
              message: controller.errorMessage.value.isEmpty
                  ? (controller.isBusy.value
                        ? context.tr.loading
                        : context.tr.familyFeedbackEmpty)
                  : controller.errorMessage.value,
            )
          : ListView(
              padding: const EdgeInsets.all(PrototypeSpacing.md),
              children: [
                WorkspaceColumns(
                  firstFraction: 0.4,
                  first: [
                    Text(item.title),
                    Text('${item.className} · ${item.subjectName}'),
                    Text(
                      context.tr.surveyResponseRatio(
                        item.completedSlotCount,
                        item.eligibleSlotCount,
                      ),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: PrototypeSpacing.sm),
                    Text(
                      context.tr.responseRate(
                        (item.responseRate * 100).toStringAsFixed(0),
                      ),
                    ),
                    if (!item.overallSuppressed &&
                        item.themes != null &&
                        item.themes!.trim().isNotEmpty) ...[
                      const SizedBox(height: PrototypeSpacing.md),
                      Text(item.themes!),
                    ],
                    const SizedBox(height: PrototypeSpacing.sectionGap),
                  ],
                  second: [
                    if (item.overallSuppressed)
                      Text(
                        context
                            .tr
                            .detailsAreHiddenUntilTheConfidentialityThresholdIs,
                      )
                    else
                      for (final question in item.questions) ...[
                        ListRow(
                          title: question.label,
                          subtitle: question.suppressed
                              ? context.tr.confidentialityThreshold
                              : context.tr.responseCount(question.nScored),
                        ),
                        if (!question.suppressed)
                          Wrap(
                            spacing: 16,
                            runSpacing: 8,
                            children: [
                              for (final score in question.distribution.entries)
                                Text('${score.key}/5 · ${score.value}'),
                              if (question.nCannotAssess > 0)
                                Text(
                                  context.tr.cannotAssess(
                                    question.nCannotAssess,
                                  ),
                                ),
                            ],
                          ),
                        const SizedBox(height: PrototypeSpacing.xs),
                      ],
                  ],
                ),
              ],
            ),
    );
  }
}

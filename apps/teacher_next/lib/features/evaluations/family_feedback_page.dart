import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/teacher_page.dart';
import '../../app/words.dart';
import '../../design/components/sheet_body.dart';
import '../context/teacher_context_controller.dart';
import 'family_feedback_controller.dart';

/// What families answered about this class and subject.
class FamilyFeedbackListPage extends StatefulWidget {
  const FamilyFeedbackListPage({super.key, this.listVisible = true});

  /// False while only one result is shown, as after a notification.
  final bool listVisible;

  @override
  State<FamilyFeedbackListPage> createState() => _FamilyFeedbackListState();
}

class _FamilyFeedbackListState extends State<FamilyFeedbackListPage> {
  bool _opened = false;

  @override
  Widget build(BuildContext context) {
    if (widget.listVisible) _opened = true;
    return TeacherPage(
      title: context.tr.teacherTaskFamilyFeedback,
      aboutClass: true,
      child: _opened ? const _Results() : const MobilePage(children: []),
    );
  }
}

class _Results extends LScopedView<LiveFamilyFeedbackController> {
  const _Results();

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
    final teacher = controller.teacherContext!;
    final taught = teacher.activeAssignment?.classSubjectId != null;
    final status = controller.status.value;
    final results = controller.results.value;
    final loading = taught
        ? status == DataStatus.loading
        : teacher.isLoading.value;
    return MobilePage(
      onRefresh: controller.load,
      children: [
        if (loading)
          const Center(child: CircularProgressIndicator())
        else if (!taught || status == DataStatus.empty)
          MobileNote(
            icon: Icons.poll_outlined,
            text: taught
                ? context.tr.noFeedbackPublishedForThisClassAndSubject
                : context.tr.noTeachingAssignmentSelected,
          )
        else if (results.isEmpty)
          MobileNote(
            icon: Icons.cloud_off_outlined,
            text: context.tr.familyFeedbackLoadFailed,
            action: context.tr.retry,
            onAction: controller.load,
          ),
        if (results.isNotEmpty)
          MobileRows(
            children: [
              for (final item in results)
                MobileRow(
                  icon: Icons.poll_outlined,
                  title: item.title,
                  subtitle: '${item.className} · ${item.subjectName}',
                  below: _Answers(item),
                  onTap: () => context.push(
                    '/evaluations/avis/${Uri.encodeComponent(item.targetId)}',
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// How many families answered.
class _Answers extends StatelessWidget {
  const _Answers(this.item);

  final TeacherFamilyFeedbackResult item;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 6,
    children: [
      Text(
        context.tr.surveyResponseRatio(
          item.completedSlotCount,
          item.eligibleSlotCount,
        ),
      ),
      if (item.eligibleSlotCount > 0)
        MobileBar(value: item.completedSlotCount / item.eligibleSlotCount),
    ],
  );
}

/// One result, whichever class it is about: a notification leads here too.
class FamilyFeedbackDetailPage
    extends LScopedView<LiveFamilyFeedbackController> {
  FamilyFeedbackDetailPage({required this.feedbackId})
    : super(key: ValueKey(feedbackId));

  final String feedbackId;

  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<LiveFamilyFeedbackController>(
        () => LiveFamilyFeedbackController(
          session: scope.find<AppSessionController>(),
          schoolClient: scope.find<SchoolClientFactory>(),
          feedbackId: feedbackId,
        ),
      );

  @override
  Widget buildView(
    BuildContext context,
    LiveFamilyFeedbackController controller,
  ) {
    final item = controller.resultById(feedbackId);
    final text = Theme.of(context).textTheme;
    if (item == null) {
      return SheetBody(
        children: [
          if (controller.status.value == DataStatus.loading)
            const Center(child: CircularProgressIndicator())
          else
            MobileNote(
              icon: Icons.poll_outlined,
              text: controller.errorMessage.value.isEmpty
                  ? context.tr.familyFeedbackEmpty
                  : controller.errorMessage.value,
            ),
        ],
      );
    }
    final themes = item.themes?.trim() ?? '';
    return SheetBody(
      children: [
        MobileCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              Text(item.title, style: text.titleLarge),
              Text('${item.className} · ${item.subjectName}'),
              _Answers(item),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (item.overallSuppressed)
          MobileNote(
            icon: Icons.lock_outline,
            text: context.tr.detailsAreHiddenUntilTheConfidentialityThresholdIs,
          )
        else ...[
          if (themes.isNotEmpty) ...[
            MobileSection(
              title: words(context, 'Ce qui revient', 'What comes up'),
              child: MobileCard(child: Text(themes, style: text.bodyLarge)),
            ),
            const SizedBox(height: 20),
          ],
          for (final question in item.questions) ...[
            MobileCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  Text(question.label, style: text.titleMedium),
                  Text(
                    question.suppressed
                        ? context.tr.confidentialityThreshold
                        : context.tr.responseCount(question.nScored),
                    style: text.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (!question.suppressed) ...[
                    for (final score in question.distribution.entries)
                      Row(
                        spacing: 10,
                        children: [
                          SizedBox(
                            width: MediaQuery.textScalerOf(context).scale(30),
                            child: Text('${score.key}/5'),
                          ),
                          Expanded(
                            child: MobileBar(
                              value: question.nScored == 0
                                  ? 0
                                  : score.value / question.nScored,
                            ),
                          ),
                          SizedBox(
                            width: MediaQuery.textScalerOf(context).scale(26),
                            child: Text(
                              '${score.value}',
                              textAlign: TextAlign.end,
                            ),
                          ),
                        ],
                      ),
                    if (question.nCannotAssess > 0)
                      Text(context.tr.cannotAssess(question.nCannotAssess)),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ],
    );
  }
}

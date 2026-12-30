import 'package:flutter/foundation.dart' show mapEquals;
import 'dart:async';

import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/guardian_words.dart';
import '../../design/components/components.dart';
import '../context/student_context_controller.dart';

class GuardianFamilyFeedbackController extends LevitController
    with LevitTasksMixin {
  GuardianFamilyFeedbackController({
    required StudentContextController studentContext,
    required SchoolClientFactory schoolClient,
  }) : _studentContext = studentContext,
       _schoolClient = schoolClient;

  final StudentContextController _studentContext;
  final SchoolClientFactory _schoolClient;

  final _read = LxVar<LxStatus<List<GuardianFamilyFeedbackCampaign>>>(
    LxIdle(),
    isSensitive: true,
  );
  late final campaigns = lxComputed(
    () => _read.value.lastValue ?? const <GuardianFamilyFeedbackCampaign>[],
    isSensitive: true,
  );
  late final errorMessage = lxComputed(
    () => _read.value.failure((error) => error),
  );

  GuardianPupilSelection? _selection;
  Future<void>? _pending;
  int _generation = 0;

  @override
  void onInit() {
    super.onInit();

    LxWorker(
      lxComputed(() => _studentContext.verifiedSelection, isSensitive: true),
      (_) => _loadSelection(),
    );
    unawaited(_loadSelection());
  }

  DataStatus get dataStatus =>
      _read.value.dataStatus((campaigns) => campaigns.isEmpty);

  String emptyMessage(BuildContext context) => context.tr.familyFeedbackEmpty;

  Future<void> loadCampaigns() => _loadSelection(refresh: true);

  Future<void> _loadSelection({bool refresh = false}) {
    final selection = _studentContext.verifiedSelection;
    final changed = _selection != selection;
    if (!changed && (!refresh || _pending != null)) {
      return _pending ?? Future.value();
    }
    final generation = ++_generation;
    _selection = selection;
    _pending = null;
    _read.value = selection == null
        ? LxIdle()
        : changed
        ? LxWaiting()
        : LxWaiting.fromPrevious(_read.value);
    if (selection == null) return Future.value();
    bool current() =>
        !isClosed &&
        generation == _generation &&
        selection == _studentContext.verifiedSelection;
    return _pending =
        runLatestOrNull('_loadSelection', (task) async {
          try {
            final items = await listGuardianFamilyFeedbackCampaigns(
              _schoolClient().cancelledBy(task.cancelled),
              studentId: selection.studentId,
            );
            task.throwIfCancelled();
            if (current()) _read.value = LxSuccess(items);
          } on Object catch (error, stack) {
            task.throwIfCancelled();
            if (current()) {
              _read.value = LxError.fromPrevious(error, stack, _read.value);
            }
          }
        }, metadata: personalTask).whenComplete(() {
          if (generation == _generation) _pending = null;
        });
  }
}

class GuardianFeedbackCampaignPage
    extends LScopedView<GuardianFamilyFeedbackController> {
  const GuardianFeedbackCampaignPage({super.key, required this.campaignId});
  final String campaignId;

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<GuardianFamilyFeedbackController>(
      () => GuardianFamilyFeedbackController(
        studentContext: scope.find<StudentContextController>(),
        schoolClient: scope.find<SchoolClientFactory>(),
      ),
    );
  }

  @override
  Widget buildView(
    BuildContext context,
    GuardianFamilyFeedbackController controller,
  ) {
    return PrototypeDetailScaffold(
      fallbackRoute: '/inbox/avis',
      title: context.tr.familyFeedbackTitle,
      body: LWatch(() {
        final campaign = controller.campaigns.value
            .where((c) => c.campaignId == campaignId)
            .firstOrNull;
        if (campaign == null) {
          return MobilePage(
            onRefresh: controller.loadCampaigns,
            children: [
              switch (controller.dataStatus) {
                DataStatus.loading => const LinearProgressIndicator(),
                DataStatus.error => MobileNote(
                  icon: Icons.cloud_off_outlined,
                  text: controller.errorMessage.value,
                  action: context.tr.retry,
                  onAction: controller.loadCampaigns,
                ),
                _ => MobileNote(
                  icon: Icons.poll_outlined,
                  text: context.tr.familyFeedbackEmpty,
                ),
              },
            ],
          );
        }
        final colors = MobileColors.of(context);
        final text = Theme.of(context).textTheme;
        return MobilePage(
          onRefresh: controller.loadCampaigns,
          top: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: MobileDisplay(
                  child: Text(
                    campaign.title,
                    style: text.titleLarge?.copyWith(
                      fontSize: MobileText.title,
                      height: 1.2,
                      color: colors.onFrame,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              if (campaign.total > 0)
                MobileBar(
                  value: campaign.completed / campaign.total,
                  onFrame: true,
                ),
              const SizedBox(height: 8),
              Text(
                words(
                  context,
                  '${campaign.completed} sur ${campaign.total} complétés',
                  '${campaign.completed} of ${campaign.total} completed',
                ),
                style: text.bodyMedium?.copyWith(color: colors.onFrameMuted),
              ),
            ],
          ),
          children: [
            MobileRows(
              children: [
                for (final target in campaign.targets)
                  MobileRow(
                    key: ValueKey('feedback-target-${target.id}'),
                    title: _about(target.context),
                    subtitle: _with(target.context),
                    below: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: MobileStatus(
                        label: switch (target.state) {
                          'open' => context.tr.familyFeedbackSlotOpen,
                          'already_completed' ||
                          'completed' => context.tr.familyFeedbackSlotCompleted,
                          _ => context.tr.familyFeedbackClosed,
                        },
                        tone: switch (target.state) {
                          'open' => MobileTone.info,
                          'already_completed' ||
                          'completed' => MobileTone.success,
                          _ => MobileTone.neutral,
                        },
                      ),
                    ),
                    onTap: () async {
                      await context.push(
                        '/inbox/avis/${Uri.encodeComponent(campaignId)}/${Uri.encodeComponent(target.id)}?studentId=${Uri.encodeQueryComponent(target.studentId)}',
                      );
                      if (!controller.isClosed) {
                        await controller.loadCampaigns();
                      }
                    },
                  ),
              ],
            ),
          ],
        );
      }),
    );
  }
}

/// What a questionnaire is about; the child is already in the header.
String _about(FamilyFeedbackContext about) =>
    about.subjectName.isEmpty ? about.summary : about.subjectName;

String? _with(FamilyFeedbackContext about) => about.subjectName.isEmpty
    ? null
    : [
        about.teacherName,
        about.className,
        about.periodName,
      ].where((part) => part.isNotEmpty).join(' · ');

class GuardianFamilyFeedbackQuestionnaireArgs {
  const GuardianFamilyFeedbackQuestionnaireArgs({
    required this.campaignId,
    required this.studentId,
    required this.targetId,
  });

  final String campaignId;
  final String studentId, targetId;
}

class GuardianFamilyFeedbackQuestionnaireController extends LevitController
    with LevitTasksMixin {
  GuardianFamilyFeedbackQuestionnaireController({
    required this.questionnaireArgs,
    required SchoolClientFactory schoolClient,
  }) : _schoolClient = schoolClient;

  final GuardianFamilyFeedbackQuestionnaireArgs questionnaireArgs;
  final SchoolClientFactory _schoolClient;

  final _read = LxVar<LxStatus<GuardianFamilyFeedbackQuestionnaire>>(
    LxWaiting(),
    isSensitive: true,
  );
  late final questionnaire = lxComputed(
    () => _read.value.lastValue,
    isSensitive: true,
  );
  late final errorMessage = lxComputed(
    () => _read.value.failure((error) => error),
  );
  void answer(String id, Object answer) =>
      _answers.value = {...answers.value, id: answer};
  final _answers = LxVar<Map<String, Object>>({}, isSensitive: true);
  late final answers = _answers.asReadable;
  final _comment = LxVar('', isSensitive: true);
  late final comment = _comment.asReadable;
  void changeComment(String next) => _comment.value = next;
  final _receipt = LxVar<FamilyFeedbackReceipt?>(null, isSensitive: true);
  late final receipt = _receipt.asReadable;
  final _submissionFailed = LxVar(false);
  late final submissionFailed = _submissionFailed.asReadable;

  @override
  void onInit() {
    super.onInit();

    unawaited(load());
  }

  DataStatus get dataStatus => _read.value.dataStatus((_) => false);

  int _loadGeneration = 0;
  String? _language;

  void showInLanguage(String language) {
    if (_language == language) return;
    _language = language;
    scheduleMicrotask(() {
      if (!isClosed && _language == language) unawaited(load());
    });
  }

  Future<void> load() async {
    final generation = ++_loadGeneration;
    final language = _language ?? systemL10n().localeName;
    _language = language;
    _read.value = LxWaiting.fromPrevious(_read.value);
    await runLatestOrNull('load', (task) async {
      try {
        final result = await getGuardianFamilyFeedbackQuestionnaire(
          _schoolClient().cancelledBy(task.cancelled),
          campaignId: questionnaireArgs.campaignId,
          studentId: questionnaireArgs.studentId,
          targetId: questionnaireArgs.targetId,
          locale: language,
        );
        task.throwIfCancelled();
        if (!isClosed && generation == _loadGeneration)
          _read.value = LxSuccess(result);
      } catch (error, stack) {
        task.throwIfCancelled();
        if (!isClosed && generation == _loadGeneration)
          _read.value = LxError.fromPrevious(error, stack, _read.value);
      }
    }, metadata: personalTask);
  }

  String? _requestId;
  Map<String, Object>? _attemptAnswers;
  String? _attemptComment;

  Future<void> submit() async {
    final current = questionnaire.value;
    if (isBusy.value ||
        receipt.value != null ||
        current == null ||
        !current.isOpen) {
      return;
    }
    _submissionFailed.value = false;
    var sent = false;
    await runJoin('submit', (task) async {
      try {
        final text = current.instrument?.allowComment == true
            ? comment.value.trim()
            : null;
        if (!mapEquals(_attemptAnswers, answers.value) ||
            _attemptComment != text) {
          _requestId = familyFeedbackRequestId();
          _attemptAnswers = Map.of(answers.value);
          _attemptComment = text;
        }
        final result = await submitFamilyFeedbackResponse(
          _schoolClient(),
          campaignId: questionnaireArgs.campaignId,
          studentId: questionnaireArgs.studentId,
          targetId: questionnaireArgs.targetId,
          answers: answers.value,
          requestId: _requestId!,
          comment: text,
        );
        task.throwIfCancelled();
        if (isClosed) return;
        _receipt.value = result;
        sent = true;
      } catch (_) {
        if (!isClosed) _submissionFailed.value = true;
      }
    }, metadata: personalTask);
    // A running task cannot start another one, so reload once it has ended.
    if (sent && !isClosed) await load();
  }
}

class GuardianFamilyFeedbackQuestionnairePage
    extends LScopedView<GuardianFamilyFeedbackQuestionnaireController> {
  const GuardianFamilyFeedbackQuestionnairePage({
    super.key,
    required this.questionnaireArgs,
  });

  final GuardianFamilyFeedbackQuestionnaireArgs questionnaireArgs;

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<GuardianFamilyFeedbackQuestionnaireController>(
      () => GuardianFamilyFeedbackQuestionnaireController(
        questionnaireArgs: questionnaireArgs,
        schoolClient: scope.find<SchoolClientFactory>(),
      ),
    );
  }

  @override
  Widget buildView(
    BuildContext context,
    GuardianFamilyFeedbackQuestionnaireController controller,
  ) {
    controller.showInLanguage(context.tr.localeName);
    return PrototypeDetailScaffold(
      fallbackRoute: '/inbox/avis',
      title: context.tr.familyFeedbackTitle,
      body: LWatch(
        () => DataState(
          status: controller.dataStatus,
          errorMessage: controller.errorMessage.value,
          onRetry: controller.load,
          child: _QuestionnaireBody(controller: controller),
        ),
      ),
    );
  }
}

class _QuestionnaireBody extends StatelessWidget {
  const _QuestionnaireBody({required this.controller});

  final GuardianFamilyFeedbackQuestionnaireController controller;

  @override
  Widget build(BuildContext context) {
    return LWatch(() {
      final data = controller.questionnaire.value;
      if (data == null) {
        return const SizedBox.shrink();
      }
      if (data.isCompleted ||
          data.isAlreadyCompleted ||
          controller.receipt.value != null) {
        return SheetBody(
          children: [
            if (data.context != null) ...[
              Text(data.context!.summary),
              const SizedBox(height: 12),
            ],
            MobileNote(
              tone: MobileTone.success,
              text:
                  data.isAlreadyCompleted ||
                      controller.receipt.value ==
                          FamilyFeedbackReceipt.alreadyCompleted
                  ? context.tr.familyFeedbackAlreadyCompleted
                  : context.tr.familyFeedbackSubmitted,
            ),
            const SizedBox(height: 12),
            Text(context.tr.familyFeedbackConfidential),
          ],
        );
      }
      if (!data.isOpen || data.instrument == null) {
        return SheetBody(
          children: [
            if (data.context != null) ...[
              Text(data.context!.summary),
              const SizedBox(height: 12),
            ],
            MobileNote(
              icon: Icons.lock_outline,
              text: context.tr.familyFeedbackClosed,
            ),
          ],
        );
      }
      final instrument = data.instrument!;
      final answered = controller.answers.value.length;
      final total = instrument.items.length;
      return SheetBody(
        children: [
          if (data.context != null) ...[
            Text(
              _about(data.context!),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(
              [data.context!.studentName, _with(data.context!)]
                  .whereType<String>()
                  .where((part) => part.isNotEmpty)
                  .join(' · '),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
          ],
          Text(instrument.intro),
          const SizedBox(height: 8),
          Text(
            '${instrument.confidentialityNotice} ${instrument.scaleHelper}',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          if (total > 0) ...[
            MobileBar(value: answered / total),
            const SizedBox(height: 6),
            Text(
              words(
                context,
                '$answered réponse${answered > 1 ? 's' : ''} sur $total',
                '$answered of $total answered',
              ),
            ),
            const SizedBox(height: 16),
          ],
          for (final item in instrument.items) ...[
            SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    item.stem,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (item.description != null) Text(item.description!),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final score in [1, 2, 3, 4, 5])
                        ChoiceChip(
                          key: ValueKey('feedback-${item.id}-$score'),
                          label: Text(
                            instrument.scaleLabels['$score'] ?? '$score',
                          ),
                          selected: controller.answers.value[item.id] == score,
                          onSelected: controller.isBusy.value
                              ? null
                              : (_) {
                                  controller.answer(item.id, score);
                                },
                        ),
                      ChoiceChip(
                        label: Text(
                          instrument.scaleLabels['cannot_assess'] ??
                              context.tr.familyFeedbackCannotAssess,
                        ),
                        selected:
                            controller.answers.value[item.id] ==
                            'cannot_assess',
                        onSelected: controller.isBusy.value
                            ? null
                            : (_) {
                                controller.answer(item.id, 'cannot_assess');
                              },
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (instrument.allowComment)
            TextField(
              enabled: !controller.isBusy.value,
              decoration: InputDecoration(
                labelText: context.tr.familyFeedbackComment,
                helperText: instrument.commentPrompt,
                helperMaxLines: 4,
              ),
              maxLines: 4,
              onChanged: (next) => controller.changeComment(next),
            ),
          const SizedBox(height: 12),
          if (controller.submissionFailed.value)
            Semantics(
              liveRegion: true,
              child: Text(
                context.tr.familyFeedbackSubmitFailed,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          FilledButton(
            key: const ValueKey('feedback-submit'),
            onPressed:
                !controller.isBusy.value &&
                    controller.answers.value.length == instrument.items.length
                ? controller.submit
                : null,
            child: Text(
              controller.submissionFailed.value
                  ? context.tr.retry
                  : context.tr.familyFeedbackSubmit,
            ),
          ),
        ],
      );
    });
  }
}

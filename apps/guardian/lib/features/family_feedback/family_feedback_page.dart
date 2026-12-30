import 'package:flutter/foundation.dart' show mapEquals;
import 'dart:async';

import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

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

  final _campaigns = LxVar<List<GuardianFamilyFeedbackCampaign>>(const []);
  late final campaigns = _campaigns.asReadable;
  final _errorMessage = LxVar('');
  late final errorMessage = _errorMessage.asReadable;

  GuardianPupilSelection? _selection;
  Future<void>? _pending;
  int _generation = 0;

  @override
  void onInit() {
    super.onInit();

    for (final changes in [
      _studentContext.activeStudent.stream,
      _studentContext.isLoading.stream,
      _studentContext.linkedStudentsResolved.stream,
    ]) {
      own(changes.listen((_) => unawaited(_loadSelection())));
    }
    unawaited(_loadSelection());
  }

  DataStatus get dataStatus {
    if (isBusy.value && campaigns.value.isEmpty) {
      return DataStatus.loading;
    }
    if (errorMessage.value.isNotEmpty && campaigns.value.isEmpty) {
      return DataStatus.error;
    }
    if (campaigns.value.isEmpty) {
      return DataStatus.empty;
    }
    return DataStatus.ready;
  }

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
    _errorMessage.value = '';
    if (changed) _campaigns.value = const [];
    if (selection == null) return Future.value();
    bool current() =>
        !isClosed &&
        generation == _generation &&
        selection == _studentContext.verifiedSelection;
    return _pending =
        runLatestOrNull('_loadSelection', (task) async {
          try {
            final items = await listGuardianFamilyFeedbackCampaigns(
              _schoolClient(),
              studentId: selection.studentId,
            );
            task.throwIfCancelled();
            if (current()) _campaigns.value = items;
          } on Object catch (error) {
            if (current()) _errorMessage.value = error.toString();
          }
        }).whenComplete(() {
          if (generation == _generation) _pending = null;
        });
  }
}

class GuardianFamilyFeedbackPage
    extends LScopedView<GuardianFamilyFeedbackController> {
  const GuardianFamilyFeedbackPage({super.key});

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
    return DataState(
      status: controller.dataStatus,
      errorMessage: controller.errorMessage.value,
      emptyMessage: controller.emptyMessage(context),
      onRetry: controller.loadCampaigns,
      child: RefreshIndicator(
        onRefresh: controller.loadCampaigns,
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: controller.campaigns.value.length,
          itemBuilder: (context, index) {
            final item = controller.campaigns.value[index];
            return Card(
              child: ListTile(
                title: Text(item.title),
                subtitle: Text('${item.completed} / ${item.total}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () =>
                    context.push('/inbox/avis/${item.campaignId}', extra: item),
              ),
            );
          },
        ),
      ),
    );
  }
}

class GuardianFeedbackCampaignPage extends GuardianFamilyFeedbackPage {
  const GuardianFeedbackCampaignPage({super.key, required this.campaignId});
  final String campaignId;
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
        return DataState(
          status: campaign == null && controller.dataStatus == DataStatus.ready
              ? DataStatus.empty
              : controller.dataStatus,
          emptyMessage: context.tr.familyFeedbackEmpty,
          errorMessage: controller.errorMessage.value,
          onRetry: controller.loadCampaigns,
          child: ListView(
            children: [
              if (campaign != null) ...[
                ListTile(
                  title: Semantics(header: true, child: Text(campaign.title)),
                  subtitle: Text('${campaign.completed} / ${campaign.total}'),
                ),
                for (final target in campaign.targets)
                  ListTile(
                    key: ValueKey('feedback-target-${target.id}'),
                    title: Text(target.context.summary),
                    subtitle: Text(
                      target.state == 'open'
                          ? context.tr.familyFeedbackSlotOpen
                          : (target.state == 'already_completed' ||
                                target.state == 'completed')
                          ? context.tr.familyFeedbackSlotCompleted
                          : context.tr.familyFeedbackClosed,
                    ),
                    onTap: () async {
                      await context.push(
                        '/inbox/avis/${Uri.encodeComponent(campaignId)}/${Uri.encodeComponent(target.id)}?studentId=${Uri.encodeQueryComponent(target.studentId)}',
                      );
                      if (!controller.isClosed)
                        await controller.loadCampaigns();
                    },
                  ),
              ],
            ],
          ),
        );
      }),
    );
  }
}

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

  final _questionnaire = LxVar<GuardianFamilyFeedbackQuestionnaire?>(null);
  late final questionnaire = _questionnaire.asReadable;
  void answer(String id, Object answer) =>
      _answers.value = {...answers.value, id: answer};
  final _answers = LxVar<Map<String, Object>>({});
  late final answers = _answers.asReadable;
  final _comment = LxVar('');
  late final comment = _comment.asReadable;
  void changeComment(String next) => _comment.value = next;
  final _errorMessage = LxVar('');
  late final errorMessage = _errorMessage.asReadable;
  final _receipt = LxVar<FamilyFeedbackReceipt?>(null);
  late final receipt = _receipt.asReadable;
  final _submissionFailed = LxVar(false);
  late final submissionFailed = _submissionFailed.asReadable;

  @override
  void onInit() {
    super.onInit();

    unawaited(load());
  }

  DataStatus get dataStatus {
    if (isBusy.value && questionnaire.value == null) {
      return DataStatus.loading;
    }
    if (errorMessage.value.isNotEmpty && questionnaire.value == null) {
      return DataStatus.error;
    }
    return DataStatus.ready;
  }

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
    _errorMessage.value = '';
    await runLatestOrNull('load', (task) async {
      try {
        final result = await getGuardianFamilyFeedbackQuestionnaire(
          _schoolClient(),
          campaignId: questionnaireArgs.campaignId,
          studentId: questionnaireArgs.studentId,
          targetId: questionnaireArgs.targetId,
          locale: language,
        );
        task.throwIfCancelled();
        if (!isClosed && generation == _loadGeneration)
          _questionnaire.value = result;
      } catch (error) {
        if (!isClosed && generation == _loadGeneration)
          _errorMessage.value = error.toString();
      }
    });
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
    });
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
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (data.context != null) ...[
              Text(data.context!.summary),
              const SizedBox(height: 12),
            ],
            Text(
              data.isAlreadyCompleted ||
                      controller.receipt.value ==
                          FamilyFeedbackReceipt.alreadyCompleted
                  ? context.tr.familyFeedbackAlreadyCompleted
                  : context.tr.familyFeedbackSubmitted,
            ),
            const SizedBox(height: 8),
            Text(context.tr.familyFeedbackConfidential),
          ],
        );
      }
      if (!data.isOpen) {
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (data.context != null) ...[
              Text(data.context!.summary),
              const SizedBox(height: 12),
            ],
            Text(context.tr.familyFeedbackClosed),
          ],
        );
      }
      final instrument = data.instrument;
      if (instrument == null) {
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [Text(context.tr.familyFeedbackClosed)],
        );
      }
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (data.context != null) ...[
            Text(
              data.context!.summary,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 12),
          ],
          Text(instrument.intro),
          const SizedBox(height: 8),
          Text(instrument.confidentialityNotice),
          const SizedBox(height: 8),
          Text(instrument.scaleHelper),
          const SizedBox(height: 12),
          for (final item in instrument.items) ...[
            Text(item.stem, style: Theme.of(context).textTheme.titleSmall),
            if (item.description != null) Text(item.description!),
            Wrap(
              spacing: 8,
              children: [
                for (final score in [1, 2, 3, 4, 5])
                  ChoiceChip(
                    key: ValueKey('feedback-${item.id}-$score'),
                    label: Text(instrument.scaleLabels['$score'] ?? '$score'),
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
                      controller.answers.value[item.id] == 'cannot_assess',
                  onSelected: controller.isBusy.value
                      ? null
                      : (_) {
                          controller.answer(item.id, 'cannot_assess');
                        },
                ),
              ],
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

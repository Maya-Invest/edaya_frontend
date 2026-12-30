import 'package:edaya_guardian_next/features/family_feedback/family_feedback_page.dart';
import 'package:edaya_guardian_next/design/theme.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/testing.dart';

const args = GuardianFamilyFeedbackQuestionnaireArgs(
  campaignId: 'campaign',
  studentId: 'pupil',
  targetId: 'target',
);

class Client extends Fake implements api.SchoolClient {
  @override
  api.SchoolClient cancelledBy(Future<void> cancelled) => this;
  Client(this.already, {this.readable = false});
  final bool already;

  /// Whether the questionnaire can be read again after it was sent.
  final bool readable;
  int reads = 0;
  bool posted = false;
  final requestIds = <String>[];
  @override
  Future<Map<String, dynamic>> runQuery(
    String name,
    Map<String, dynamic> args,
  ) async {
    reads++;
    if (posted && !readable) throw StateError('Disconnected');
    return {
      'campaignId': 'campaign',
      'studentId': 'pupil',
      'slotId': 'slot',
      'slotState': 'open',
      'templateTitle': 'Survey',
      'questions': [
        {'id': 'q', 'label': 'First question'},
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> runCommand(
    String name,
    Map<String, dynamic> data,
  ) async {
    posted = true;
    requestIds.add(data['requestId'] as String);
    if (!already && requestIds.length == 1)
      throw StateError('Submission interrupted');
    return {
      'status': 'completed',
      'alreadyCompleted': already,
      'campaignId': 'campaign',
      'targetId': 'target',
      'slotId': 'slot',
      'studentId': 'pupil',
    };
  }
}

class FormProbe extends GuardianFamilyFeedbackQuestionnairePage {
  const FormProbe(this.client) : super(questionnaireArgs: args);
  final Client client;
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<GuardianFamilyFeedbackQuestionnaireController>(
        () => GuardianFamilyFeedbackQuestionnaireController(
          questionnaireArgs: args,
          schoolClient: () => client,
        ),
      );
}

void main() {
  for (final already in [false, true]) {
    testWidgets(
      'receipt and retry at 200% text, previously completed = $already',
      (t) async {
        LevitFlutter.ensureInitialized();
        await t.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => t.binding.setSurfaceSize(null));
        final client = Client(already);
        await t.pumpWidget(
          MaterialApp(
            theme: PrototypeTheme.light,
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (ctx, child) => MediaQuery(
              data: MediaQuery.of(
                ctx,
              ).copyWith(textScaler: TextScaler.linear(2)),
              child: child!,
            ),
            home: FormProbe(client),
          ),
        );
        await t.pumpAndSettle();
        final chip = find.byKey(const ValueKey('feedback-q-4'));
        await t.ensureVisible(chip);
        await t.tap(chip);
        await t.pump();
        final submit = find.byKey(const ValueKey('feedback-submit'));
        await t.ensureVisible(submit);
        await t.pumpAndSettle();
        await t.tap(submit);
        await t.pumpAndSettle();
        expect(client.posted, isTrue);
        expect(t.takeException(), isNull);
        if (already) {
          expect(find.text('Your response was recorded.'), findsNothing);
          expect(
            find.text('A response is already recorded for this student.'),
            findsOneWidget,
          );
        } else {
          expect(
            find.text('We couldn’t confirm your response. Try again.'),
            findsOneWidget,
          );
          expect(submit, findsOneWidget);
          expect(t.widget<ChoiceChip>(chip).selected, isTrue);
          await t.ensureVisible(submit);
          await t.pumpAndSettle();
          await t.tap(submit);
          await t.pumpAndSettle();
          expect(client.requestIds, [
            client.requestIds.first,
            client.requestIds.first,
          ]);
          expect(find.text('Your response was recorded.'), findsOneWidget);
        }
      },
    );
  }

  test(
    'a questionnaire that was sent is read again and never reported as failed',
    () async {
      final client = Client(true, readable: true);
      final scope = LevitTestScope();
      addTearDown(scope.dispose);
      final form = scope.put(
        () => GuardianFamilyFeedbackQuestionnaireController(
          questionnaireArgs: args,
          schoolClient: () => client,
        ),
      );
      await form.load();
      final reads = client.reads;
      await form.submit();
      expect(form.receipt.value, isNotNull);
      expect(form.submissionFailed.value, isFalse);
      expect(client.reads, reads + 1);
    },
  );
}

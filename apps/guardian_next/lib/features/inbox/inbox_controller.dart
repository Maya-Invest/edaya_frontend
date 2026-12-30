import 'dart:async';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../context/student_context_controller.dart';

class InboxController extends RecipientInboxController {
  InboxController({
    required super.session,
    required super.schoolClient,
    required StudentContextController studentContext,
  }) : _students = studentContext,
       super(kind: 'guardian');

  final StudentContextController _students;
  final _campaigns = LxVar<LxStatus<List<GuardianFamilyFeedbackCampaign>>>(
    LxIdle(),
    isSensitive: true,
  );
  late final campaigns = _campaigns.asReadable;
  int _generation = 0;
  GuardianPupilSelection? _selection;

  int get openCampaignCount =>
      campaigns.value.lastValue?.where((item) => item.hasOpenTargets).length ??
      0;

  @override
  void onInit() {
    super.onInit();
    LxWorker(
      lxComputed(() => _students.verifiedSelection, isSensitive: true),
      (_) => unawaited(refreshRelated()),
    );
  }

  @override
  Future<void> refreshRelated() async {
    final generation = ++_generation;
    final selection = hasRecipient ? _students.verifiedSelection : null;
    _campaigns.value = selection == null
        ? LxIdle()
        : _selection == selection
        ? LxWaiting.fromPrevious(_campaigns.value)
        : LxWaiting();
    _selection = selection;
    if (selection == null) return;
    bool current() =>
        !isClosed &&
        hasRecipient &&
        _generation == generation &&
        _students.verifiedSelection == selection;
    try {
      final result = await listGuardianFamilyFeedbackCampaigns(
        schoolClient(),
        studentId: selection.studentId,
      );
      if (current()) _campaigns.value = LxSuccess(result);
    } catch (error, stack) {
      if (current()) _campaigns.value = LxError(error, stack);
    }
  }
}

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
  final _campaigns = LxVar<List<GuardianFamilyFeedbackCampaign>>(const []);
  late final campaigns = _campaigns.asReadable;
  final _campaignsLoading = LxVar(false);
  late final campaignsLoading = _campaignsLoading.asReadable;
  final _campaignsError = LxVar('');
  late final campaignsError = _campaignsError.asReadable;
  int _generation = 0;
  GuardianPupilSelection? _selection;

  int get openCampaignCount =>
      campaigns.value.where((item) => item.hasOpenTargets).length;

  @override
  void onInit() {
    super.onInit();
    for (final changes in [
      _students.activeStudent.stream,
      _students.isLoading.stream,
      _students.linkedStudentsResolved.stream,
    ]) {
      own(changes.listen((_) => unawaited(refreshRelated())));
    }
  }

  @override
  Future<void> refreshRelated() async {
    final generation = ++_generation;
    final selection = hasRecipient ? _students.verifiedSelection : null;
    if (_selection != selection || selection == null)
      _campaigns.value = const [];
    _selection = selection;
    _campaignsError.value = '';
    _campaignsLoading.value = selection != null;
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
      if (current()) _campaigns.value = result;
    } catch (error) {
      if (current()) {
        _campaigns.value = const [];
        _campaignsError.value = systemL10n().couldNotLoadInbox(
          error.toString(),
        );
      }
    } finally {
      if (current()) _campaignsLoading.value = false;
    }
  }
}

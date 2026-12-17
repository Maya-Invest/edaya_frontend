import 'dart:async';

import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../context/student_context_controller.dart';
import 'academic_data.dart';
import 'models/curriculum_scope_models.dart';

class SubjectLogbookController extends LevitController
    with LevitReactiveTasksMixin {
  SubjectLogbookController({
    required this.subject,
    this.byId = false,
    required StudentContextController studentContext,
    required SchoolClientFactory schoolClient,
  }) : _studentContext = studentContext,
       _schoolClient = schoolClient;

  final String subject;
  final bool byId;
  final _subjectLabel = LxVar<String?>(null);
  late final subjectLabel = _subjectLabel.asReadable;
  final StudentContextController _studentContext;
  final SchoolClientFactory _schoolClient;
  int _loadGeneration = 0;

  @override
  Future<void> onClose() async {
    _loadGeneration++;
    await super.onClose();
  }

  final _entries = LxVar<List<CurriculumLogEntry>>(const []);
  late final entries = _entries.asReadable;
  final _errorMessage = LxVar('');
  late final errorMessage = _errorMessage.asReadable;

  @override
  void onInit() {
    super.onInit();

    for (final stream in [
      _studentContext.activeStudent.stream,
      _studentContext.classGroupId.stream,
    ]) {
      own(stream.listen((_) => unawaited(load())));
    }
    unawaited(load());
  }

  Future<void> load() async {
    final generation = ++_loadGeneration;
    final studentId = _studentContext.activeStudentId;
    final yearId = _studentContext.activeYearId;
    final classGroupId = _studentContext.classGroupId.value;
    final classLabel = _studentContext.classLabel.value;
    bool isCurrent() =>
        !isClosed &&
        generation == _loadGeneration &&
        yearId == _studentContext.activeYearId &&
        studentId == _studentContext.activeStudentId &&
        classGroupId == _studentContext.classGroupId.value &&
        classLabel == _studentContext.classLabel.value;
    _errorMessage.value = '';
    _subjectLabel.value = null;
    _entries.value = const [];
    if (studentId == null ||
        yearId == null ||
        classGroupId == null ||
        classLabel == null) {
      _entries.value = const [];
      return;
    }

    await runLatestOrNull('load', (task) async {
      try {
        final client = _schoolClient();
        final participation = await StudentSubjectParticipation.load(
          client,
          studentId,
          academicYearId: yearId,
        );
        task.throwIfCancelled();
        if (!isCurrent()) return;
        final options = await fetchClassSubjectOptions(
          client: client,
          participation: participation,
          offeringId: byId ? subject : null,
          classGroupId: classGroupId,
          classLabel: classLabel,
          subjectFallback: systemL10n().subjectFallback,
        );
        task.throwIfCancelled();
        if (!isCurrent()) return;
        final option = options
            .where((o) => byId ? o.id == subject : o.subjectName == subject)
            .singleOrNull;
        if (option == null) {
          _entries.value = const [];
          return;
        }

        _subjectLabel.value = option.subjectName;
        final logEntries = await fetchCurriculumLogEntries(
          studentId: studentId,
          academicYearId: yearId,
          participation: participation,
          client: client,
          classGroupId: classGroupId,
          classSubjectId: option.id,
          classLabel: classLabel,
          subjectLabel: option.subjectName,
          matterFallback: systemL10n().unitFallback,
        );
        task.throwIfCancelled();
        if (!isCurrent()) return;
        _entries.value = logEntries.where((e) => e.hasContent).toList();
      } on Object catch (error) {
        if (!isCurrent()) return;
        _errorMessage.value = systemL10n().couldNotLoadAcademicData(
          error.toString(),
        );
        _entries.value = const [];
      }
    });
  }
}

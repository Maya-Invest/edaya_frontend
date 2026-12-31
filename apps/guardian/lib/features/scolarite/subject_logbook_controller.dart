import 'dart:async';

import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../context/student_context_controller.dart';
import 'academic_data.dart';
import 'models/curriculum_scope_models.dart';

typedef _Logbook = ({String? subject, List<CurriculumLogEntry> entries});

class SubjectLogbookController extends LevitController with LevitTasksMixin {
  SubjectLogbookController({
    required this.subject,
    this.byId = false,
    required StudentContextController studentContext,
    required SchoolClientFactory schoolClient,
  }) : _studentContext = studentContext,
       _schoolClient = schoolClient;

  final String subject;
  final bool byId;
  final StudentContextController _studentContext;
  final SchoolClientFactory _schoolClient;
  int _loadGeneration = 0;

  @override
  Future<void> onClose() async {
    _loadGeneration++;
    await super.onClose();
  }

  final _read = LxVar<LxStatus<_Logbook>>(LxIdle(), isSensitive: true);
  late final subjectLabel = lxComputed(
    () => _read.value.lastValue?.subject,
    isSensitive: true,
  );
  late final entries = lxComputed(
    () => _read.value.lastValue?.entries ?? const <CurriculumLogEntry>[],
    isSensitive: true,
  );
  late final loading = lxComputed(() => _read.value.isWaiting);
  late final errorMessage = lxComputed(
    () => _read.value.failure(systemL10n().couldNotLoadAcademicData),
  );

  @override
  void onInit() {
    super.onInit();

    LxWorker(
      lxComputed(
        () => (
          _studentContext.activeStudentId,
          _studentContext.activeYearId,
          _studentContext.classGroupId.value,
          _studentContext.classLabel.value,
        ),
        isSensitive: true,
      ),
      (_) => load(),
    );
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
    if (studentId == null ||
        yearId == null ||
        classGroupId == null ||
        classLabel == null) {
      _read.value = LxIdle();
      return;
    }

    _read.value = LxWaiting();
    await runLatestOrNull('load', (task) async {
      try {
        final client = _schoolClient().cancelledBy(task.cancelled);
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
          _read.value = const LxSuccess((subject: null, entries: []));
          return;
        }

        // The page is named while its entries are still being read.
        _read.value = LxWaiting((
          subject: option.subjectName,
          entries: const [],
        ));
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
        _read.value = LxSuccess((
          subject: option.subjectName,
          entries: logEntries.where((e) => e.hasContent).toList(),
        ));
      } on Object catch (error, stack) {
        task.throwIfCancelled();
        if (!isCurrent()) return;
        _read.value = LxError.fromPrevious(error, stack, _read.value);
      }
    }, metadata: personalTask);
  }
}

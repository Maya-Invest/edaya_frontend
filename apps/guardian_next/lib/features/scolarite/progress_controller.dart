import 'dart:async';

import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../context/student_context_controller.dart';
import 'academic_data.dart';
import 'models/curriculum_scope_models.dart';

class SubjectProgressSummary {
  const SubjectProgressSummary({
    required this.subject,
    required this.classSubjectId,
    required this.progress,
    required this.status,
    required this.topicCount,
    this.completed = 0,
    this.ongoing = 0,
  });

  final String subject;
  final String classSubjectId;
  final double progress;
  final String status;
  final int topicCount, completed, ongoing;

  bool get hasProgramme => topicCount > 0;
}

class ProgressTopic {
  const ProgressTopic({
    required this.id,
    required this.title,
    required this.progress,
    required this.status,
    this.inProgress = false,
  });

  final bool inProgress;
  final String id;
  final String title;
  final double progress;
  final String status;
}

typedef _Progress = ({
  List<SubjectProgressSummary> summaries,
  Map<String, List<ProgressTopic>> topics,
});

class ProgressController extends LevitController with LevitTasksMixin {
  ProgressController({
    this.subjectId,
    required StudentContextController studentContext,
    required SchoolClientFactory schoolClient,
  }) : _studentContext = studentContext,
       _schoolClient = schoolClient;

  final String? subjectId;
  final StudentContextController _studentContext;
  final SchoolClientFactory _schoolClient;
  int _loadGeneration = 0;
  ({GuardianPupilSelection pupil, String group, String label})? _lastScope;
  Future<void>? _pending;

  ({GuardianPupilSelection pupil, String group, String label})? get _scope {
    final pupil = _studentContext.verifiedSelection;
    final group = _studentContext.classGroupId.value;
    final label = _studentContext.classLabel.value;
    if (pupil == null || group == null || label == null) return null;
    return (pupil: pupil, group: group, label: label);
  }

  @override
  Future<void> onClose() async {
    _loadGeneration++;
    await super.onClose();
  }

  final _read = LxVar<LxStatus<_Progress>>(LxIdle(), isSensitive: true);
  late final summaries = lxComputed(
    () =>
        _read.value.valueOrNull?.summaries ?? const <SubjectProgressSummary>[],
    isSensitive: true,
  );
  late final topicsBySubject = lxComputed(
    () =>
        _read.value.valueOrNull?.topics ??
        const <String, List<ProgressTopic>>{},
    isSensitive: true,
  );
  late final loading = lxComputed(() => _read.value.isWaiting);
  late final errorMessage = lxComputed(
    () => _read.value.failure(systemL10n().couldNotLoadAcademicData),
  );

  @override
  void onInit() {
    super.onInit();

    LxWorker(lxComputed(() => _scope, isSensitive: true), (_) => _select());

    unawaited(_select());
  }

  Future<void> load() => _select(refresh: true);

  Future<void> _select({bool refresh = false}) {
    if (isClosed) return Future.value();
    final scope = _scope;
    if (_lastScope == scope && (!refresh || _pending != null)) {
      return _pending ?? Future.value();
    }
    _lastScope = scope;
    final generation = ++_loadGeneration;
    _pending = null;
    _read.value = scope == null ? LxIdle() : LxWaiting();
    if (scope == null) return Future.value();
    bool current() =>
        !isClosed && generation == _loadGeneration && _scope == scope;

    return _pending =
        runLatestOrNull('_select', (task) async {
          try {
            final client = _schoolClient().cancelledBy(task.cancelled);
            final pupil = scope.pupil;
            final selection = await StudentSubjectParticipation.load(
              client,
              pupil.studentId,
              academicYearId: pupil.academicYearId,
            );
            task.throwIfCancelled();
            if (!current()) return;
            final words = systemL10n();
            final options = await fetchClassSubjectOptions(
              client: client,
              participation: selection,
              classGroupId: scope.group,
              classLabel: scope.label,
              subjectFallback: words.subjectFallback,
              offeringId: subjectId,
              includeProgress: true,
            );
            task.throwIfCancelled();
            if (!current()) return;
            final next = <SubjectProgressSummary>[];
            var topics = const <String, List<ProgressTopic>>{};
            for (final option in options) {
              final overview = subjectId == null
                  ? CurriculumProgressOverview.fromOffering(option.offering)
                  : await fetchCurriculumProgressOverview(
                      studentId: pupil.studentId,
                      academicYearId: pupil.academicYearId,
                      client: client,
                      classSubject: option.offering,
                      matterFallback: words.unitFallback,
                    );
              task.throwIfCancelled();
              if (!current()) return;
              final progress = overview.classSubjectCompletedPercentage / 100.0;
              next.add(
                SubjectProgressSummary(
                  subject: option.subjectName,
                  classSubjectId: option.id,
                  progress: progress,
                  topicCount: overview.chapterCount,
                  completed: overview.completedChapterCount,
                  ongoing: overview.ongoingChapterCount,
                  status: overview.chapterCount == 0
                      ? words.logbookEmptyCurriculum
                      : '${overview.classSubjectCompletedPercentage}% · ${words.logbookChapterCounts(overview.completedChapterCount, overview.chapterCount, overview.ongoingChapterCount)}',
                ),
              );
              if (subjectId != null) {
                topics = {
                  option.id: [
                    for (final m in overview.matters)
                      ProgressTopic(
                        id: m.id,
                        title: m.name,
                        progress: m.completedPercentage / 100.0,
                        inProgress:
                            m.status == CurriculumMatterStatus.inProgress,
                        status: switch (m.status) {
                          CurriculumMatterStatus.completed =>
                            words.matterStatusCompleted,
                          CurriculumMatterStatus.inProgress =>
                            words.matterStatusInProgress,
                          CurriculumMatterStatus.notStarted =>
                            words.matterStatusNotStarted,
                        },
                      ),
                  ],
                };
              }
            }
            _read.value = LxSuccess((summaries: next, topics: topics));
          } catch (error, stack) {
            task.throwIfCancelled();
            if (current()) _read.value = LxError(error, stack);
          }
        }, metadata: personalTask).whenComplete(() {
          if (generation == _loadGeneration) _pending = null;
        });
  }
}

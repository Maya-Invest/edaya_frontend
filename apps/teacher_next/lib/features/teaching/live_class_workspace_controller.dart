import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../context/teacher_context_controller.dart';
import 'teaching_data.dart';
import 'teaching_models.dart';

typedef _TeacherScope = ({
  String? teacherId,
  String? schoolId,
  String? yearId,
  String? assignmentId,
});

typedef _LogPages = ({List<TeachingLogEntry> entries, String? next});

class LiveClassWorkspaceController extends LevitController
    with LevitTasksMixin {
  LiveClassWorkspaceController({
    required this.classGroupId,
    this.recordedOnly = true,
    required TeacherContextController teacherContext,
    required SchoolClientFactory schoolClient,
  }) : _teacherContext = teacherContext,
       _schoolClient = schoolClient;

  final String classGroupId;
  final bool recordedOnly;
  final TeacherContextController _teacherContext;
  final SchoolClientFactory _schoolClient;

  final _selectedClassSubjectId = LxVar<String?>(null);
  late final selectedClassSubjectId = _selectedClassSubjectId.asReadable;
  final _classSubjectOptions = LxVar<List<TeachingClassSubjectOption>>(
    const [],
  );
  late final classSubjectOptions = _classSubjectOptions.asReadable;
  final _overview = LxVar<LxStatus<TeachingProgressOverview>>(
    LxIdle(),
    isSensitive: true,
  );
  late final progressOverview = lxComputed(
    () => _overview.value.lastValue,
    isSensitive: true,
  );
  final _logbook = LxVar<LxStatus<_LogPages>>(LxIdle(), isSensitive: true);
  late final logbookEntries = lxComputed(
    () => _logbook.value.lastValue?.entries ?? const <TeachingLogEntry>[],
    isSensitive: true,
  );
  late final logbookReady = lxComputed(() => _logbook.value.hasLastValue);

  /// Older pages follow the page on screen, not one being read again.
  late final nextLogbookCursor = lxComputed(
    () => _logbook.value.valueOrNull?.next,
  );
  final _older = LxVar<LxStatus<void>>(LxIdle());
  late final loadingMore = lxComputed(() => _older.value.isWaiting);
  late final logbookPageError = lxComputed(
    () => _older.value.failure(systemL10n().couldNotLoadTeachingData),
  );
  Completer<void>? _abort;

  /// Which subject the page is about; the two reads above depend on it.
  final _subject = LxVar<LxStatus<void>>(LxIdle());
  late final loading = lxComputed(
    () =>
        _subject.value.isWaiting ||
        _overview.value.isWaiting ||
        _logbook.value.isWaiting,
  );
  late final errorMessage = lxComputed(() {
    for (final LxStatus<Object?> read in [
      _subject.value,
      _overview.value,
      _logbook.value,
    ]) {
      if (read.hasError) {
        return read.failure(systemL10n().couldNotLoadTeachingData);
      }
    }
    return '';
  });
  int _teachingGeneration = 0;

  (_TeacherScope, String?)? _displayedSelection;

  _TeacherScope get _contextKey {
    final selection = _teacherContext.selection;
    return (
      teacherId: _teacherContext.teacherId.value,
      schoolId: selection?.schoolId,
      yearId: selection?.academicYearId,
      assignmentId: _teacherContext.activeAssignmentId.value,
    );
  }

  @override
  void onInit() {
    super.onInit();

    unawaited(load());
  }

  String get classLabel {
    for (final assigned in _teacherContext.assignedClasses.value) {
      if (assigned.id == classGroupId) {
        return assigned.label;
      }
    }
    return classGroupId;
  }

  TeachingClassSubjectOption? get selectedOption {
    final id = selectedClassSubjectId.value;
    if (id == null) {
      return null;
    }
    return classSubjectOptions.value.where((item) => item.id == id).firstOrNull;
  }

  Future<void> selectSubject(String? classSubjectId) async {
    _selectedClassSubjectId.value = classSubjectId;
    await loadTeachingData();
  }

  Future<void> load() async {
    _subject.value = LxWaiting();
    final contextKey = _contextKey;
    if (_displayedSelection?.$1 != contextKey) _resetTeaching();
    await runLatestOrNull('load', (task) async {
      try {
        final assignment = _teacherContext.activeAssignment;
        final catalog = _teacherContext.catalog;
        final offeringId = assignment?.classSubjectId;
        final options =
            assignment != null &&
                offeringId != null &&
                assignment.classGroupId == classGroupId &&
                catalog != null &&
                catalog.fresh &&
                catalog.options.contains(assignment)
            ? [
                TeachingClassSubjectOption(
                  id: offeringId,
                  classGroupId: classGroupId,
                  subjectName: assignment.subjectLabel,
                  classLabel: classLabel,
                ),
              ]
            : await fetchTeachingSubjectsForClass(
                client: _schoolClient().cancelledBy(task.cancelled),
                classGroupId: classGroupId,
                taughtClassSubjectIds: {?offeringId},
                isHomeroomClass: false,
                classLabelById: {classGroupId: classLabel},
                subjectFallback: systemL10n().subjectFallback,
              );
        task.throwIfCancelled();
        if (isClosed || contextKey != _contextKey) return;
        _classSubjectOptions.value = options;
        if (options.isEmpty) {
          _selectedClassSubjectId.value = null;
          _resetTeaching();
          _subject.value = const LxSuccess(null);
          return;
        }
        final current = selectedClassSubjectId.value;
        if (current == null || !options.any((item) => item.id == current)) {
          _selectedClassSubjectId.value = options.first.id;
        }
        _subject.value = const LxSuccess(null);
        await loadTeachingData();
        task.throwIfCancelled();
      } on Object catch (error, stack) {
        task.throwIfCancelled();
        if (isClosed || contextKey != _contextKey) return;
        if (_denied(error)) _resetTeaching();
        _subject.value = LxError(error, stack);
      }
    }, metadata: personalTask);
  }

  void _cancelReads() {
    ++_teachingGeneration;
    _abort?.complete();
    _abort = null;
  }

  @override
  Future<void> onClose() async {
    _cancelReads();
    await super.onClose();
  }

  void _resetTeaching() {
    _cancelReads();
    Levit.batch(() {
      _overview.value = LxIdle();
      _logbook.value = LxIdle();
      _older.value = LxIdle();
    });
  }

  bool _denied(Object error) =>
      error is api.ApiError && (error.status == 401 || error.status == 403);

  bool _current(int generation, _TeacherScope scope) =>
      !isClosed && generation == _teachingGeneration && scope == _contextKey;

  Future<void> loadTeachingData() async {
    final option = selectedOption;
    final scope = _contextKey;
    final selection = (scope, option?.id);
    if (_displayedSelection != selection || option == null) {
      _resetTeaching();
      _displayedSelection = selection;
    } else {
      _cancelReads();
    }
    final generation = _teachingGeneration;
    if (option == null) return;
    Levit.batch(() {
      if (_subject.value.hasError) _subject.value = const LxSuccess(null);
      _overview.value = LxWaiting.fromPrevious(_overview.value);
      _logbook.value = LxWaiting.fromPrevious(_logbook.value);
      _older.value = LxIdle();
    });
    final abort = _abort = Completer<void>();
    Future<void> part<T>(
      LxVar<LxStatus<T>> read,
      Future<T> Function() fetch,
    ) async {
      try {
        final value = await fetch();
        if (_current(generation, scope)) read.value = LxSuccess(value);
      } on Object catch (error, stack) {
        if (!_current(generation, scope)) return;
        if (_denied(error)) _resetTeaching();
        read.value = LxError.fromPrevious(error, stack, read.value);
      }
    }

    await Future.wait<void>([
      part(
        _overview,
        () => fetchTeachingProgressOverview(
          client: _schoolClient(),
          classSubjectId: option.id,
          matterFallback: systemL10n().chapterFallback,
        ),
      ),
      part(_logbook, () async {
        final page = await fetchTeachingLogPage(
          client: _schoolClient(),
          option: option,
          recordedOnly: recordedOnly,
          abort: abort.future,
        );
        return (entries: page.items, next: page.nextCursor);
      }),
    ]);
  }

  Future<void> loadMoreLogbook() async {
    final cursor = nextLogbookCursor.value;
    final option = selectedOption;
    final abort = _abort;
    final scope = _contextKey;
    if (loadingMore.value ||
        cursor == null ||
        option == null ||
        abort == null ||
        _displayedSelection != (scope, option.id)) {
      return;
    }
    final generation = _teachingGeneration;
    _older.value = LxWaiting();
    try {
      final page = await fetchTeachingLogPage(
        client: _schoolClient(),
        option: option,
        recordedOnly: recordedOnly,
        abort: abort.future,
        cursor: cursor,
      );
      if (!_current(generation, scope)) return;
      final seen = logbookEntries.value
          .map((entry) => entry.lessonSessionId)
          .toSet();
      Levit.batch(() {
        _logbook.value = LxSuccess((
          entries: [
            ...logbookEntries.value,
            ...page.items.where((entry) => seen.add(entry.lessonSessionId)),
          ],
          next: page.nextCursor,
        ));
        _older.value = const LxSuccess(null);
      });
    } on Object catch (error, stack) {
      if (!_current(generation, scope)) return;
      if (_denied(error)) {
        _resetTeaching();
        _logbook.value = LxError(error, stack);
      } else {
        _older.value = LxError(error, stack);
      }
    }
  }
}

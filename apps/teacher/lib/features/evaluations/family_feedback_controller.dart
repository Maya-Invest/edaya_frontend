import 'dart:async';

import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../context/teacher_context_controller.dart';

class LiveFamilyFeedbackController extends LevitController
    with LevitTasksMixin {
  LiveFamilyFeedbackController({
    required AppSessionController session,
    required SchoolClientFactory schoolClient,
    this.teacherContext,
    this.feedbackId,
  }) : _session = session,
       _schoolClient = schoolClient;

  final TeacherContextController? teacherContext;
  final String? feedbackId;
  final AppSessionController _session;
  final SchoolClientFactory _schoolClient;

  final _read = LxVar<LxStatus<List<TeacherFamilyFeedbackResult>>>(
    LxWaiting(),
    isSensitive: true,
  );
  late final results = lxComputed(
    () => _read.value.valueOrNull ?? const <TeacherFamilyFeedbackResult>[],
    isSensitive: true,
  );
  late final errorMessage = lxComputed(
    () => _read.value.failure((error) => error),
    isSensitive: true,
  );
  late final status = lxComputed(
    () => _read.value.dataStatus((results) => results.isEmpty),
  );
  int _generation = 0;
  Object? _pendingScope;
  Future<void>? _pending;

  ({
    String account,
    String school,
    String actor,
    String? group,
    String? offering,
    String? year,
  })?
  get _selection {
    final grants = _session.grants.value;
    final account = _session.user.value?.id;
    final assignment = teacherContext?.activeAssignment;
    if (account == null ||
        grants?.kind != 'teacher' ||
        (teacherContext != null && assignment?.classSubjectId == null)) {
      return null;
    }
    return (
      account: account,
      school: grants!.schoolId,
      actor: grants.actorId,
      group: assignment?.classGroupId,
      offering: assignment?.classSubjectId,
      year: teacherContext?.catalog?.workspace.year,
    );
  }

  @override
  void onInit() {
    super.onInit();

    LxWorker(lxComputed(() => _selection, isSensitive: true), (_) => load());
    unawaited(load());
  }

  TeacherFamilyFeedbackResult? resultById(String targetId) {
    for (final item in results.value) {
      if (item.targetId == targetId) {
        return item;
      }
    }
    return null;
  }

  Future<void> load() {
    if (isClosed || this.scope?.isClosing == true) return Future.value();
    final scope = _selection;
    if (_pending != null && _pendingScope == scope) return _pending!;
    final generation = ++_generation;
    _pending = null;
    _pendingScope = scope;
    _read.value = scope == null ? LxIdle() : LxWaiting();
    if (scope == null) return Future.value();
    bool current() =>
        !isClosed &&
        this.scope?.isClosing != true &&
        generation == _generation &&
        _selection == scope;
    return _pending =
        runLatestOrNull('load', (task) async {
          if (!current()) return;
          try {
            final id = feedbackId;
            final data = id == null
                ? await listTeacherFeedbackSummaries(
                    _schoolClient().cancelledBy(task.cancelled),
                    academicYearId: scope.year,
                    classGroupId: scope.group,
                    classSubjectId: scope.offering,
                  )
                : [
                    await getTeacherFamilyFeedbackResult(
                      _schoolClient().cancelledBy(task.cancelled),
                      id,
                    ),
                  ];
            task.throwIfCancelled();
            if (current()) {
              _read.value = LxSuccess(
                data
                    .where(
                      (item) =>
                          (scope.group == null ||
                              item.classGroupId == scope.group) &&
                          (scope.year == null ||
                              item.academicYearId == scope.year) &&
                          (scope.offering == null ||
                              item.classSubjectId == scope.offering),
                    )
                    .toList(),
              );
            }
          } on Object catch (error, stack) {
            task.throwIfCancelled();
            if (current()) _read.value = LxError(error, stack);
          }
        }, metadata: personalTask).whenComplete(() {
          if (generation == _generation) _pending = null;
        });
  }
}

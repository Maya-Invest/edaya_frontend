import 'dart:async';
import 'dart:typed_data';

import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../context/academic_year_controller.dart';
import '../context/student_context_controller.dart';
import '../my_students/linked_student.dart';

typedef _Papers = ({List<DocumentIssuanceRecord> rows, String? next});

class ChildProfileController extends LevitController
    with LevitTasksMixin, WorkspaceBound {
  ChildProfileController({
    required SchoolClientFactory schoolClient,
    required StudentContextController studentContext,
    required AcademicYearController academicYear,
  }) : _schoolClient = schoolClient,
       _studentContext = studentContext,
       _academicYear = academicYear;

  final SchoolClientFactory _schoolClient;
  final StudentContextController _studentContext;
  final AcademicYearController _academicYear;

  final _student = LxVar<LinkedStudent?>(null, isSensitive: true);
  late final student = _student.asReadable;
  final _photo = LxVar<LxStatus<Map<String, dynamic>>>(
    LxIdle(),
    isSensitive: true,
  );
  late final decision = lxComputed(
    () => _photo.value.valueOrNull,
    isSensitive: true,
  );
  late final photoError = lxComputed(
    () => _photo.value.failure(systemL10n().childProfileLoadError),
  );
  final _papers = LxVar<LxStatus<_Papers>>(LxIdle(), isSensitive: true);
  late final leftoverPapers = lxComputed(
    () => _papers.value.lastValue?.rows ?? const <DocumentIssuanceRecord>[],
    isSensitive: true,
  );
  late final nextCursor = lxComputed(() => _papers.value.lastValue?.next);
  late final papersLoading = lxComputed(() => _papers.value.isWaiting);
  late final papersError = lxComputed(
    () => _papers.value.failure(systemL10n().childProfileLoadError),
  );

  /// Set when the family may no longer read this child at all.
  final _errorMessage = LxVar('');
  late final errorMessage = _errorMessage.asReadable;
  final _statusMessage = LxVar('');
  late final statusMessage = _statusMessage.asReadable;
  final _isSaving = LxVar(false);
  late final isSaving = _isSaving.asReadable;

  GuardianPupilSelection? _selection;
  int _generation = 0;
  Completer<void>? _abort;
  GuardianPupilSelection? get selection => _studentContext.verifiedSelection;
  bool get _visible =>
      _selection != null && _selection == selection && !workspaceExpired;

  Map<String, dynamic>? get ownSubmission => _visible
      ? (decision.value?['ownSubmission'] as Map<String, dynamic>?)
      : null;

  DataStatus get dataStatus {
    if (selection == null) {
      return _studentContext.isLoading.value
          ? DataStatus.loading
          : DataStatus.empty;
    }
    if (!_visible) return DataStatus.loading;
    if (errorMessage.value.isNotEmpty) return DataStatus.error;
    return student.value == null ? DataStatus.loading : DataStatus.ready;
  }

  @override
  void onInit() {
    super.onInit();

    LxWorker(
      lxComputed(() => selection, isSensitive: true),
      (_) => unawaited(load()),
    );
    unawaited(load());
  }

  @override
  Future<void> onClose() async {
    _cancelReads();
    await super.onClose();
  }

  void _cancelReads() {
    _generation++;
    _abort?.complete();
    _abort = null;
  }

  void _clear() => Levit.batch(() {
    _student.value = null;
    _photo.value = LxIdle();
    _papers.value = LxIdle();
    _statusMessage.value = '';
  });

  Future<void> load() async {
    _cancelReads();
    final scope = selection;
    _selection = scope;
    _clear();
    _errorMessage.value = '';
    if (scope == null || workspaceExpired) return;
    _student.value = _studentContext.activeStudent.value;
    _abort = Completer<void>();
    await runLatestOrNull('load', (task) async {
      await Future.wait([_readPhoto(scope), _readPapers(scope)]);
      task.throwIfCancelled();
    }, metadata: personalTask);
  }

  Map<String, dynamic> _query(GuardianPupilSelection scope) => {
    'studentId': scope.studentId,
    'academicYearId': scope.academicYearId,
  };

  bool _current(int generation) => generation == _generation && _visible;

  void _readFailed(Object error, void Function() keepSection) {
    if (error is api.ApiError && (error.status == 401 || error.status == 403)) {
      _cancelReads();
      _clear();
      _errorMessage.value = systemL10n().childProfileLoadError('$error');
    } else {
      keepSection();
    }
  }

  Future<void> _readPhoto(GuardianPupilSelection scope) async {
    final generation = _generation;
    _photo.value = LxWaiting();
    try {
      final data = await _schoolClient().getGuardianChildPhoto(
        _query(scope),
        abortTrigger: _abort!.future,
      );
      if (!_current(generation)) return;
      final pupil = LinkedStudent.fromJson(
        data['student'] as Map<String, dynamic>,
      );
      if (pupil.id != scope.studentId ||
          pupil.schoolId != scope.schoolId ||
          data['academicYearId'] != scope.academicYearId) {
        throw const FormatException('Unexpected pupil profile');
      }
      final result = data['decision'] as Map<String, dynamic>;
      if (!const {'none', 'rejected', 'pending'}.contains(result['status'])) {
        throw const FormatException('Unexpected photo decision');
      }
      _student.value = pupil;
      _photo.value = LxSuccess(result);
    } on Object catch (error, stack) {
      if (_current(generation)) {
        _readFailed(error, () => _photo.value = LxError(error, stack));
      }
    }
  }

  Future<void> retryPhoto() async {
    if (_visible && photoError.value.isNotEmpty) await _readPhoto(_selection!);
  }

  Future<void> _readPapers(
    GuardianPupilSelection scope, [
    String? cursor,
  ]) async {
    final generation = _generation;
    _papers.value = LxWaiting.fromPrevious(_papers.value);
    try {
      final data = await _schoolClient().getGuardianPapers({
        ..._query(scope),
        'cursor': ?cursor,
      }, abortTrigger: _abort!.future);
      if (!_current(generation)) return;
      if (data['studentId'] != scope.studentId ||
          data['academicYearId'] != scope.academicYearId) {
        throw const FormatException('Unexpected school document scope');
      }
      final rows = (data['items'] as List).cast<Map<String, dynamic>>().map(
        DocumentIssuanceRecord.fromJson,
      );
      _papers.value = LxSuccess((
        rows: [if (cursor != null) ...leftoverPapers.value, ...rows],
        next: data['nextCursor'] as String?,
      ));
    } on Object catch (error, stack) {
      if (!_current(generation)) return;
      if (cursor != null && error is api.ApiError && error.status == 400) {
        _papers.value = LxIdle();
        await _readPapers(scope);
      } else {
        _readFailed(
          error,
          () =>
              _papers.value = LxError.fromPrevious(error, stack, _papers.value),
        );
      }
    }
  }

  Future<void> loadMorePapers() async {
    if (_visible &&
        !papersLoading.value &&
        (nextCursor.value != null || papersError.value.isNotEmpty)) {
      await _readPapers(_selection!, nextCursor.value);
    }
  }

  Future<int?> portraitLimit() async {
    final scope = selection;
    if (!_visible || scope == null || isSaving.value) return null;
    _isSaving.value = true;
    try {
      final cap = await readProfilePhotoLimit(_schoolClient());
      return !workspaceExpired && scope == selection ? cap : null;
    } catch (error) {
      if (!workspaceExpired && scope == selection)
        _statusMessage.value = mutationFailureMessage(
          error,
          systemL10n().profilePhotoUpdateError('$error'),
        );
      return null;
    } finally {
      if (!workspaceExpired) _isSaving.value = false;
    }
  }

  Future<bool> submitPortrait(
    Uint8List jpegBytes, {
    GuardianPupilSelection? expectedSelection,
  }) async {
    final current = student.value;
    final scope = selection;
    if (!_visible ||
        scope == null ||
        current == null ||
        (expectedSelection != null && scope != expectedSelection) ||
        decision.value == null ||
        decision.value?['status'] == 'pending' ||
        isSaving.value) {
      return false;
    }

    _statusMessage.value = '';
    _isSaving.value = true;
    try {
      final client = _schoolClient();
      final uploaded = await uploadProfilePhoto(
        client: client,
        schoolId: scope.schoolId,
        ownerKind: 'student',
        ownerId: current.id,
        jpegBytes: jpegBytes,
      );
      if (scope != selection || workspaceExpired) return false;
      final key =
          schoolStoragePrefix(client) +
          studentPhotoCommandStorageKey('submit', current.id);
      final requestId = await stableRequestId(key);
      if (scope != selection || workspaceExpired) return false;
      await client.submitStudentPhoto({
        'requestId': requestId,
        'studentId': current.id,
        'attachmentId': uploaded.attachmentId,
      });
      if (client is DemoSchoolClient) await clearStoredId(key);
      if (scope != selection || workspaceExpired) return false;
      await _studentContext.reloadContext();
      if (scope != selection || workspaceExpired) return false;
      await load();
      if (scope != selection || workspaceExpired) return false;
      _statusMessage.value = systemL10n().childProfileSubmitted;
      return true;
    } on api.ApiError catch (error) {
      if (scope != selection || workspaceExpired) return false;
      _statusMessage.value = mutationFailureMessage(
        error,
        systemL10n().childProfileSubmitError('$error'),
      );
      return false;
    } on Object catch (error) {
      if (scope != selection || workspaceExpired) return false;
      _statusMessage.value = mutationFailureMessage(
        error,
        systemL10n().childProfileSubmitError('$error'),
      );
      return false;
    } finally {
      if (!workspaceExpired) _isSaving.value = false;
    }
  }

  Future<bool> withdrawPending() async {
    final current = student.value;
    final scope = selection;
    final row = ownSubmission;
    if (!_visible ||
        scope == null ||
        current == null ||
        row == null ||
        isSaving.value) {
      return false;
    }

    _statusMessage.value = '';
    _isSaving.value = true;
    try {
      final client = _schoolClient();
      final key =
          schoolStoragePrefix(client) +
          studentPhotoCommandStorageKey('withdraw', current.id);
      final requestId = await stableRequestId(key);
      if (scope != selection || workspaceExpired) return false;
      await client.withdrawStudentPhotoSubmission({
        'requestId': requestId,
        'submissionId': row['id'],
        'expectedVersion': row['version'],
      });
      if (client is DemoSchoolClient) await clearStoredId(key);
      if (scope != selection || workspaceExpired) return false;
      await load();
      if (scope != selection || workspaceExpired) return false;
      _statusMessage.value = systemL10n().childProfileWithdrawn;
      return true;
    } on api.ApiError catch (error) {
      if (scope != selection || workspaceExpired) return false;
      _statusMessage.value = mutationFailureMessage(
        error,
        systemL10n().childProfileWithdrawError('$error'),
      );
      return false;
    } on Object catch (error) {
      if (scope != selection || workspaceExpired) return false;
      _statusMessage.value = mutationFailureMessage(
        error,
        systemL10n().childProfileWithdrawError('$error'),
      );
      return false;
    } finally {
      if (!workspaceExpired) _isSaving.value = false;
    }
  }

  Future<DocumentJobResult> downloadLeftover(DocumentIssuanceRecord paper) {
    if (!_visible || !leftoverPapers.value.any((row) => row.id == paper.id)) {
      return Future.value(const DocumentJobResult.missing());
    }
    final generation = _generation;
    return downloadReadyIssuance(
      _schoolClient(),
      readyIssuanceId: paper.id,
      canOpen: () => _current(generation),
      sourceId: paper.sourceId,
      templateKey: paper.templateKey,
      studentId: student.value?.id,
      academicYearId: _academicYear.selectedYearId.value,
    );
  }
}

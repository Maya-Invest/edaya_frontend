import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:edaya_shared/edaya_shared.dart';
import 'package:levit_flutter/levit_flutter.dart';

class PendingSessionInvitation {
  const PendingSessionInvitation({
    required this.id,
    required this.schoolName,
    required this.inviteeName,
    this.expiresAt,
  });

  factory PendingSessionInvitation.fromJson(Map<String, dynamic> json) {
    return PendingSessionInvitation(
      id: json['id'] as String? ?? '',
      schoolName: json['schoolName'] as String? ?? '',
      inviteeName: json['inviteeName'] as String? ?? '',
      expiresAt: json['expiresAt'] as String?,
    );
  }

  final String id;
  final String schoolName;
  final String inviteeName;
  final String? expiresAt;
}

class WaitingForStudentsController extends LevitController
    with LevitTasksMixin {
  WaitingForStudentsController({
    required AppSessionController session,
    required SchoolClientFactory schoolClient,
    required Future<void> Function() onCheckAgain,
  }) : _session = session,
       _schoolClient = schoolClient,
       _onCheckAgain = onCheckAgain;

  final AppSessionController _session;
  final SchoolClientFactory _schoolClient;
  final Future<void> Function() _onCheckAgain;

  final _read = LxVar<LxStatus<List<PendingSessionInvitation>>>(
    LxWaiting(),
    isSensitive: true,
  );
  late final invitations = lxComputed(
    () => _read.value.lastValue ?? const <PendingSessionInvitation>[],
    isSensitive: true,
  );
  late final loadStatus = lxComputed(
    () => _read.value.isWaiting
        ? DataStatus.loading
        : _read.value.dataStatus((invitations) => invitations.isEmpty),
  );
  final _acceptError = LxVar('');
  late final errorMessage = lxComputed(
    () => _acceptError.value.isNotEmpty
        ? _acceptError.value
        : _read.value.failure(systemL10n().invitationLoadError),
  );
  final _acceptingId = LxVar<String?>(null);
  late final acceptingId = _acceptingId.asReadable;

  @override
  void onInit() {
    super.onInit();

    unawaited(loadInvitations());
  }

  Future<void> checkAgain() {
    return runJoin('check-again', (task) async {
      await loadInvitations(task);
      task.throwIfCancelled();
      await _onCheckAgain();
      task.throwIfCancelled();
    }, metadata: personalTask);
  }

  Future<void> loadInvitations([LevitTaskContext? task]) async {
    Levit.batch(() {
      _acceptError.value = '';
      _read.value = LxWaiting.fromPrevious(_read.value);
    });
    try {
      final client = _schoolClient();
      final result =
          await (task == null ? client : client.cancelledBy(task.cancelled))
              .listMyInvitations();
      final raw = result['invitations'];
      final loaded = <PendingSessionInvitation>[];
      if (raw is List) {
        for (final item in raw) {
          if (item is Map<String, dynamic>) {
            final invitation = PendingSessionInvitation.fromJson(item);
            if (invitation.id.isNotEmpty) {
              loaded.add(invitation);
            }
          } else if (item is Map) {
            final invitation = PendingSessionInvitation.fromJson(
              Map<String, dynamic>.from(item),
            );
            if (invitation.id.isNotEmpty) {
              loaded.add(invitation);
            }
          }
        }
      }
      _read.value = LxSuccess(loaded);
    } on Object catch (error, stack) {
      task?.throwIfCancelled();
      _read.value = LxError(error, stack);
    }
  }

  Future<void> accept(PendingSessionInvitation invitation) {
    if (invitation.id.isEmpty) {
      return Future.value();
    }
    return runJoin('accept-invitation', (task) async {
      _acceptError.value = '';
      _acceptingId.value = invitation.id;
      try {
        await _schoolClient().acceptMyInvitation(invitationId: invitation.id);
        task.throwIfCancelled();
        await loadInvitations(task);
        task.throwIfCancelled();
        await _onCheckAgain();
        task.throwIfCancelled();
      } on api.ApiError catch (error) {
        task.throwIfCancelled();
        final code = _errorCode(error);
        if (code == 'SUBJECT_ALREADY_LINKED') {
          _acceptError.value = systemL10n().invitationWrongAccount;
          return;
        }
        if (code == 'INVITATION_ALREADY_ACCEPTED') {
          _acceptError.value = systemL10n().invitationAlreadyAccepted;
          return;
        }
        _acceptError.value = systemL10n().invitationLoadError('$error');
      } on Object catch (error) {
        task.throwIfCancelled();
        _acceptError.value = systemL10n().invitationLoadError('$error');
      } finally {
        _acceptingId.value = null;
      }
    }, metadata: personalTask);
  }

  Future<void> signOut() => _session.signOut();

  String? _errorCode(api.ApiError error) {
    final body = error.body;
    if (body is Map && body['code'] is String) {
      return body['code'] as String;
    }
    return null;
  }
}

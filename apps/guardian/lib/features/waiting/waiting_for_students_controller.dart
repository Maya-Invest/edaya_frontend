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
    with LevitReactiveTasksMixin {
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

  final _invitations = LxVar<List<PendingSessionInvitation>>(const []);
  late final invitations = _invitations.asReadable;
  final _loadStatus = LxVar(DataStatus.loading);
  late final loadStatus = _loadStatus.asReadable;
  final _errorMessage = LxVar('');
  late final errorMessage = _errorMessage.asReadable;
  final _acceptingId = LxVar<String?>(null);
  late final acceptingId = _acceptingId.asReadable;

  @override
  void onInit() {
    super.onInit();

    unawaited(loadInvitations());
  }

  Future<void> checkAgain() {
    return runJoin('check-again', (task) async {
      await loadInvitations();
      task.throwIfCancelled();
      await _onCheckAgain();
      task.throwIfCancelled();
    });
  }

  Future<void> loadInvitations() async {
    _errorMessage.value = '';
    _loadStatus.value = DataStatus.loading;
    try {
      final result = await _schoolClient().listMyInvitations();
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
      _invitations.value = loaded;
      _loadStatus.value = loaded.isEmpty ? DataStatus.empty : DataStatus.ready;
    } on api.ApiError catch (error) {
      _invitations.value = const [];
      _errorMessage.value = systemL10n().invitationLoadError('$error');
      _loadStatus.value = DataStatus.error;
    } on Object catch (error) {
      _invitations.value = const [];
      _errorMessage.value = systemL10n().invitationLoadError('$error');
      _loadStatus.value = DataStatus.error;
    }
  }

  Future<void> accept(PendingSessionInvitation invitation) {
    if (invitation.id.isEmpty) {
      return Future.value();
    }
    return runJoin('accept-invitation', (task) async {
      _errorMessage.value = '';
      _acceptingId.value = invitation.id;
      try {
        await _schoolClient().acceptMyInvitation(invitationId: invitation.id);
        task.throwIfCancelled();
        await loadInvitations();
        task.throwIfCancelled();
        await _onCheckAgain();
        task.throwIfCancelled();
      } on api.ApiError catch (error) {
        final code = _errorCode(error);
        if (code == 'SUBJECT_ALREADY_LINKED') {
          _errorMessage.value = systemL10n().invitationWrongAccount;
          return;
        }
        if (code == 'INVITATION_ALREADY_ACCEPTED') {
          _errorMessage.value = systemL10n().invitationAlreadyAccepted;
          return;
        }
        _errorMessage.value = systemL10n().invitationLoadError('$error');
      } on Object catch (error) {
        _errorMessage.value = systemL10n().invitationLoadError('$error');
      } finally {
        _acceptingId.value = null;
      }
    });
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

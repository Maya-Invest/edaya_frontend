import '../../access/workspace_context.dart';
import 'dart:async';
import 'dart:typed_data';

import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../../access/personal_task.dart';

import '../../access/school_client.dart';
import '../../api/mutation_feedback.dart';
import '../../common/widgets/data_state.dart';
import '../../l10n/l10n_lookup.dart';
import '../auth/app_session_controller.dart';
import '../profile_photo/profile_photo_upload.dart';
import 'account_profile_data.dart';
import 'account_profile_models.dart';

class AccountProfileController extends LevitController
    with LevitTasksMixin, WorkspaceBound {
  AccountProfileController({
    required AppSessionController session,
    required SchoolClientFactory schoolClient,
    this.onProfileSaved,
  }) : _session = session,
       _schoolClient = schoolClient;

  AppSessionController get session => _session;
  SchoolClientFactory get schoolClient => _schoolClient;
  final AppSessionController _session;
  final SchoolClientFactory _schoolClient;
  final Future<void> Function(AccountContactProfile profile)? onProfileSaved;

  final _profile = LxVar<AccountContactProfile?>(null, isSensitive: true);
  late final profile = _profile.asReadable;
  final _errorMessage = LxVar('');
  late final errorMessage = _errorMessage.asReadable;
  final _saveMessage = LxVar('');
  late final saveMessage = _saveMessage.asReadable;
  final _isSaving = LxVar(false);
  late final isSaving = _isSaving.asReadable;
  final _formRevision = LxVar(0);
  late final formRevision = _formRevision.asReadable;

  late final firstNameController = own(
    TextEditingController(),
    dispose: (input) => input.dispose(),
  );
  late final lastNameController = own(
    TextEditingController(),
    dispose: (input) => input.dispose(),
  );
  late final emailController = own(
    TextEditingController(),
    dispose: (input) => input.dispose(),
  );
  late final phoneController = own(
    TextEditingController(),
    dispose: (input) => input.dispose(),
  );
  late final alternativePhoneController = own(
    TextEditingController(),
    dispose: (input) => input.dispose(),
  );
  final _emailNotificationsEnabled = LxVar(true);
  late final emailNotificationsEnabled = _emailNotificationsEnabled.asReadable;
  void changeEmailNotificationsEnabled(bool next) =>
      _emailNotificationsEnabled.value = next;
  final _smsNotificationsEnabled = LxVar(true);
  late final smsNotificationsEnabled = _smsNotificationsEnabled.asReadable;
  void changeSmsNotificationsEnabled(bool next) =>
      _smsNotificationsEnabled.value = next;
  final _pushNotificationsEnabled = LxVar(true);
  late final pushNotificationsEnabled = _pushNotificationsEnabled.asReadable;
  void changePushNotificationsEnabled(bool next) =>
      _pushNotificationsEnabled.value = next;
  bool get _closed => workspaceExpired;
  int _loadGeneration = 0;
  String get _identity =>
      "${_session.user.value?.id}:${_session.grants.value?.schoolId}:$profileKind:$actorId";

  @override
  void onInit() {
    super.onInit();

    unawaited(loadProfile());
  }

  @override
  Future<void> onClose() async {
    _loadGeneration++;
    await super.onClose();
  }

  String? get profileKind => _session.grants.value?.kind;

  String? get actorId => _session.grants.value?.actorId;

  bool get isGuardian => profileKind == 'guardian';

  bool get showsPhoneField =>
      profileKind == 'guardian' || profileKind == 'teacher';

  String? get loginEmail => _session.user.value?.email;

  bool get canUploadPhoto =>
      profileKind == 'guardian' || profileKind == 'staff';

  bool get canSave {
    formRevision.value;
    return (profileKind == 'guardian' ||
            firstNameController.text.trim().isNotEmpty) &&
        lastNameController.text.trim().isNotEmpty &&
        profile.value?.id == actorId &&
        !isSaving.value;
  }

  bool get isDirty {
    formRevision.value;
    final current = profile.value;
    if (current == null) return false;
    return (!isGuardian &&
            (firstNameController.text.trim() != current.firstName ||
                lastNameController.text.trim() != current.lastName)) ||
        emailController.text.trim() != (current.email ?? '') ||
        phoneController.text.trim() != (current.phone ?? '') ||
        (isGuardian &&
            (alternativePhoneController.text.trim() !=
                    (current.alternativePhone ?? '') ||
                emailNotificationsEnabled.value !=
                    current.emailNotificationsEnabled ||
                smsNotificationsEnabled.value !=
                    current.smsNotificationsEnabled ||
                pushNotificationsEnabled.value !=
                    current.pushNotificationsEnabled));
  }

  void discardChanges() {
    final current = profile.value;
    if (current != null) _bindForm(current);
    markFormChanged();
  }

  void markFormChanged() {
    _formRevision.value = formRevision.value + 1;
  }

  DataStatus get dataStatus {
    if (isBusy.value && profile.value == null) {
      return DataStatus.loading;
    }
    if (errorMessage.value.isNotEmpty && profile.value == null) {
      return DataStatus.error;
    }
    if (profile.value == null) {
      return DataStatus.empty;
    }
    return DataStatus.ready;
  }

  Future<void> loadProfile() async {
    final kind = profileKind;
    final id = actorId;
    final identity = _identity;
    final generation = ++_loadGeneration;
    if (kind == null || id == null) {
      _errorMessage.value = systemL10n().accountProfileUnavailable;
      return;
    }

    _errorMessage.value = '';
    await runLatestOrNull('loadProfile', (task) async {
      try {
        final loaded = await loadAccountContactProfile(
          _schoolClient(),
          kind: kind,
          actorId: id,
        );
        task.throwIfCancelled();
        if (_closed || identity != _identity || generation != _loadGeneration)
          return;
        _profile.value = loaded;
        _bindForm(loaded);
      } on api.ApiError catch (error) {
        if (!_closed && identity == _identity && generation == _loadGeneration)
          _errorMessage.value = systemL10n().accountProfileLoadError('$error');
      } on Object catch (error) {
        if (!_closed && identity == _identity && generation == _loadGeneration)
          _errorMessage.value = systemL10n().accountProfileLoadError('$error');
      }
    }, metadata: personalTask);
  }

  Future<int?> portraitLimit() async {
    if (!canUploadPhoto || isSaving.value) return null;
    final identity = _identity;
    _isSaving.value = true;
    try {
      final cap = await readProfilePhotoLimit(_schoolClient());
      return !_closed && identity == _identity ? cap : null;
    } catch (error) {
      if (!_closed && identity == _identity)
        _saveMessage.value = mutationFailureMessage(
          error,
          systemL10n().profilePhotoUpdateError('$error'),
        );
      return null;
    } finally {
      if (!_closed) _isSaving.value = false;
    }
  }

  Future<bool> publishOwnPortrait(Uint8List jpegBytes) async {
    final kind = profileKind;
    final current = profile.value;
    final schoolId = _session.grants.value?.schoolId;
    if (_closed ||
        isSaving.value ||
        kind == null ||
        current == null ||
        schoolId == null ||
        !canUploadPhoto) {
      return false;
    }

    final identity = _identity;
    _saveMessage.value = '';
    _isSaving.value = true;
    try {
      final uploaded = await uploadProfilePhoto(
        client: _schoolClient(),
        schoolId: schoolId,
        ownerKind: kind,
        ownerId: current.id,
        jpegBytes: jpegBytes,
      );
      if (_closed || identity != _identity) return false;
      final updated = current.copyWith(photoUrl: uploaded.photoUrl);
      if (kind == 'guardian') {
        await _schoolClient().updateGuardianProfile({
          'guardianId': current.id,
          'photoUrl': uploaded.photoUrl,
        });
      } else {
        await saveAccountContactProfile(
          _schoolClient(),
          kind: kind,
          profile: updated,
        );
      }
      if (_closed || identity != _identity) return false;
      _profile.value = updated;
      _saveMessage.value = systemL10n().profilePhotoUpdateSuccess;
      return true;
    } on api.ApiError catch (error) {
      if (_closed || identity != _identity) return false;
      _saveMessage.value = mutationFailureMessage(
        error,
        systemL10n().profilePhotoUpdateError('$error'),
      );
      return false;
    } on Object catch (error) {
      if (_closed || identity != _identity) return false;
      _saveMessage.value = mutationFailureMessage(
        error,
        systemL10n().profilePhotoUpdateError('$error'),
      );
      return false;
    } finally {
      if (!_closed) _isSaving.value = false;
    }
  }

  Future<bool> saveProfile() async {
    final kind = profileKind;
    final current = profile.value;
    if (_closed || kind == null || current == null || !canSave) {
      return false;
    }

    final identity = _identity;
    _saveMessage.value = '';
    _isSaving.value = true;
    try {
      final updated = AccountContactProfile(
        id: current.id,
        firstName: isGuardian
            ? current.firstName
            : firstNameController.text.trim(),
        lastName: isGuardian
            ? current.lastName
            : lastNameController.text.trim(),
        email: emailController.text.trim().isEmpty
            ? null
            : emailController.text.trim(),
        phone: showsPhoneField && phoneController.text.trim().isNotEmpty
            ? phoneController.text.trim()
            : null,
        alternativePhone: alternativePhoneController.text.trim().isEmpty
            ? null
            : alternativePhoneController.text.trim(),
        emailNotificationsEnabled: emailNotificationsEnabled.value,
        smsNotificationsEnabled: smsNotificationsEnabled.value,
        pushNotificationsEnabled: pushNotificationsEnabled.value,
        photoUrl: current.photoUrl,
        hasAccess: current.hasAccess,
      );

      await saveAccountContactProfile(
        _schoolClient(),
        kind: kind,
        profile: updated,
      );
      if (_closed || identity != _identity) return false;
      _profile.value = updated;
      _saveMessage.value = systemL10n().accountProfileUpdateSuccess;
      await refreshAfterMutation(() async {
        await onProfileSaved?.call(updated);
      }, showWarning: (message) => _saveMessage.value = message);
      return true;
    } on api.ApiError catch (error) {
      if (_closed || identity != _identity) return false;
      _saveMessage.value = mutationFailureMessage(
        error,
        systemL10n().accountProfileSaveError('$error'),
      );
      return false;
    } on Object catch (error) {
      if (_closed || identity != _identity) return false;
      _saveMessage.value = mutationFailureMessage(
        error,
        systemL10n().accountProfileSaveError('$error'),
      );
      return false;
    } finally {
      if (!_closed) _isSaving.value = false;
    }
  }

  void _bindForm(AccountContactProfile loaded) {
    firstNameController.text = loaded.firstName;
    lastNameController.text = loaded.lastName;
    emailController.text = loaded.email ?? '';
    phoneController.text = loaded.phone ?? '';
    alternativePhoneController.text = loaded.alternativePhone ?? '';
    _emailNotificationsEnabled.value = loaded.emailNotificationsEnabled;
    _smsNotificationsEnabled.value = loaded.smsNotificationsEnabled;
    _pushNotificationsEnabled.value = loaded.pushNotificationsEnabled;
  }
}

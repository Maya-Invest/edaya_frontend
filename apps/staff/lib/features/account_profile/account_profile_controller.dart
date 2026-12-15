import 'dart:async';
import 'dart:typed_data';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_shared/profile_photo.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'account_editor.dart';
import 'account_profile_service.dart';
import 'package:edaya_staff/services/photo_picker_stub.dart'
    if (dart.library.js_interop) 'package:edaya_staff/services/photo_picker_web.dart'
    as picker;

class AccountProfileController extends LevitController {
  AccountProfileController(this._router);
  final StaffRouter _router;
  late final heading = own(
    FocusNode(debugLabel: 'Account settings', skipTraversal: true),
  );
  static const tabs = ['profile', 'notifications', 'security'];

  String get tab {
    final value = _router.address.queryParameters['modalTab'];
    return tabs.contains(value) ? value! : 'profile';
  }

  @override
  void onInit() {
    super.onInit();
    _focus();
    LxWorker.onChangeDistinct(lxComputed(() => tab), (_) => _focus());
  }

  void _focus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!isClosed && !isClosing && heading.context != null) {
        heading.requestFocus();
      }
    });
  }

  void select(String value) {
    if (tabs.contains(value) && value != tab) _update(value);
  }

  void close() => _update(null);

  void _update(String? value) {
    final location = _router.location.value;
    final uri = location.uri;
    if (isClosing ||
        isClosed ||
        uri.queryParameters['modal'] != 'account-profile') {
      return;
    }
    final fields = Map<String, dynamic>.of(uri.queryParametersAll)
      ..remove('modal')
      ..remove('modalTab')
      ..remove('unlink');
    if (value != null) {
      fields['modal'] = 'account-profile';
      fields['modalTab'] = value;
    }
    _router.open(
      Uri(
        path: uri.path,
        queryParameters: fields.isEmpty ? null : fields,
        fragment: uri.hasFragment ? uri.fragment : null,
      ),
      from: location.origin == null ? null : Uri.tryParse(location.origin!),
    );
  }
}

enum PhotoNotice { unavailable, invalid, tooLarge, failed, saved, policy }

class AccountIdentityController extends AccountEditor {
  AccountIdentityController(
    super.work,
    super.session,
    super.router,
    super.shell,
    super.discard,
  );
  final _profile = LxVar<LxStatus<AccountStaff>>(
    LxWaiting(),
    isSensitive: true,
  );
  final _photo = LxVar<Uint8List?>(null, isSensitive: true);
  final _source = LxVar<Uint8List?>(null, isSensitive: true);
  final _rotation = LxVar(0);
  final _saving = LxVar(false);
  final _preparing = LxVar(false);
  final _message = LxVar<PhotoNotice?>(null);
  late final button = own(FocusNode());
  late final rotateButton = own(FocusNode());
  int? _limit;

  AccountStaff? get profile => switch (_profile.value) {
    LxSuccess<AccountStaff>(:final value) => value,
    _ => null,
  };
  bool get failed => _profile.value is LxError;
  Uint8List? get image => _source.value ?? _photo.value;
  int get turns => _rotation.value;
  bool get canChange => profile?.linked == true && api.canEditPhoto;
  PhotoNotice? get notice => _message.value;
  bool get preparing => _preparing.value;
  @override
  bool get dirty => _source.value != null;
  @override
  bool get saving => _saving.value;

  @override
  void onInit() {
    super.onInit();
    whenProfileAvailable(() => unawaited(load(cached: true)));
  }

  Future<void> load({bool cached = false}) async {
    if (!current || dirty || saving || preparing) return;
    _profile.value = LxWaiting();
    _message.value = null;
    _photo.value = null;
    await runLatestOrNull<void>('profile', (task) async {
      try {
        final data = await api.load(cached: cached ? shell?.profile : null);
        if (!current || task.isCancelled) return;
        _profile.value = LxSuccess(data);
        if (data.photoUrl == null) return;
        final result = await api.photo(data);
        if (current &&
            !task.isCancelled &&
            _message.value != PhotoNotice.saved) {
          _photo.value = result;
        }
      } catch (error, stack) {
        if (!current || task.isCancelled) return;
        if (profile == null) {
          _profile.value = LxError(error, stack);
        } else if (!dirty && _message.value == null) {
          _message.value = PhotoNotice.unavailable;
        }
      }
    }, metadata: privateTask);
  }

  Future<void> pick() async {
    if (!current || !canChange || saving || preparing || dirty) return;
    try {
      final bytes = await picker.pickPhoto();
      if (current && bytes != null) await preview(bytes);
    } catch (_) {
      if (current) _message.value = PhotoNotice.invalid;
    }
  }

  Future<void> preview(Uint8List source) async {
    if (!current || !canChange || saving || preparing || dirty) return;
    _source.value = source;
    _rotation.value = 0;
    _focus(rotateButton);
    await policy();
  }

  Future<void> policy() async {
    if (!current || !dirty || preparing || saving) return;
    _message.value = null;
    _preparing.value = true;
    _limit = null;
    try {
      await runLatestOrNull<void>('policy', (task) async {
        try {
          final limit = await api.photoLimit();
          if (current && !task.isCancelled && dirty) _limit = limit;
        } catch (_) {
          if (current && !task.isCancelled && dirty) {
            _message.value = PhotoNotice.policy;
          }
        }
      }, metadata: privateTask);
    } finally {
      if (current) _preparing.value = false;
    }
  }

  void rotate() {
    if (dirty && !saving) _rotation.value = (turns + 1) % 4;
  }

  void cancel() {
    if (saving) return;
    _source.value = null;
    _rotation.value = 0;
    _message.value = null;
    _limit = null;
    _focus(button);
  }

  void _focus(FocusNode target) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (current && target.context != null) target.requestFocus();
    });
  }

  Future<void> save() async {
    final data = profile;
    final source = _source.value;
    final limit = _limit;
    if (!current ||
        !canChange ||
        saving ||
        preparing ||
        source == null ||
        data == null ||
        limit == null) {
      return;
    }
    await runJoin<void>('photo', (task) async {
      _saving.value = true;
      _message.value = null;
      try {
        final jpeg = encodeProfilePhotoJpeg(
          source,
          rotationTurns: turns,
          maxBytes: limit,
        );
        final updated = await api.savePhoto(data, jpeg);
        if (!current || task.isCancelled) return;
        _profile.value = LxSuccess(updated);
        _photo.value = jpeg;
        _source.value = null;
        _rotation.value = 0;
        _limit = null;
        _message.value = PhotoNotice.saved;
        _focus(button);
        await refreshShell();
      } catch (error) {
        if (current) {
          _message.value = switch (error) {
            ProfilePhotoTooLargeException() ||
            ApiError(status: 413) => PhotoNotice.tooLarge,
            FormatException() => PhotoNotice.invalid,
            _ => PhotoNotice.failed,
          };
        }
      } finally {
        if (current) _saving.value = false;
      }
    }, metadata: privateTask);
  }
}

import 'dart:async';
import 'dart:typed_data';

import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:edaya_shared/edaya_shared.dart';
import 'package:http/http.dart' as http;
import 'package:levit_flutter/levit_flutter.dart';

import 'signature_encode.dart';

class TeacherSignatureController extends LevitController {
  TeacherSignatureController({
    required this.session,
    required this.schoolClient,
    http.Client? httpClient,
  }) : _http = httpClient ?? schoolMediaClient(schoolClient());
  final AppSessionController session;
  final SchoolClientFactory schoolClient;
  final http.Client _http;
  final _currentAttachmentId = LxVar<String?>(null, isSensitive: true);
  late final currentAttachmentId = _currentAttachmentId.asReadable;
  final _currentImage = LxVar<Uint8List?>(null, isSensitive: true);
  late final currentImage = _currentImage.asReadable;
  final _draft = LxVar<Uint8List?>(null, isSensitive: true);
  late final draft = _draft.asReadable;
  bool confirmingClose = false;
  final _loading = LxVar(false);
  late final loading = _loading.asReadable;
  final _saving = LxVar(false);
  late final saving = _saving.asReadable;
  final _error = LxVar('');
  late final error = _error.asReadable;
  final _message = LxVar('');
  late final message = _message.asReadable;
  final _identity = LxVar('', isSensitive: true);
  late final identity = _identity.asReadable;
  Map<String, dynamic>? _intent;
  String? _attemptId;
  String? _clearRequestId;
  bool _putDone = false;
  bool _closed = false;
  int _generation = 0;

  String get sessionKey {
    final grants = session.grants.value;
    return '${session.user.value?.id}|${grants?.schoolId}|${grants?.kind}|${grants?.actorId}';
  }

  bool get available => session.grants.value?.kind == 'teacher';
  bool _current(String key, int generation) =>
      !_closed && key == sessionKey && generation == _generation;

  @override
  void onInit() {
    super.onInit();

    _identity.value = sessionKey;
    void changed() {
      if (sessionKey == identity.value) return;
      _generation++;
      _identity.value = sessionKey;
      _currentAttachmentId.value = null;
      _currentImage.value = null;
      discardDraft();
      _loading.value = false;
      _saving.value = false;
      _error.value = '';
      _message.value = '';
      unawaited(load());
    }

    LxWorker(lxComputed(() => sessionKey, isSensitive: true), (_) => changed());
    unawaited(load());
  }

  @override
  Future<void> onClose() async {
    _closed = true;
    _generation++;
    _intent = null;
    _attemptId = null;
    _http.close();
    await super.onClose();
  }

  void setDraft(Uint8List bytes) {
    if (!available || saving.value) return;
    _draft.value = bytes;
    _intent = null;
    _attemptId = null;
    _putDone = false;
    _error.value = '';
    _message.value = '';
  }

  void discardDraft() {
    _draft.value = null;
    _intent = null;
    _attemptId = null;
    _clearRequestId = null;
    _putDone = false;
  }

  Future<Uint8List?> _preview(
    api.SchoolClient client,
    String? id,
    String key,
    int generation,
  ) async {
    if (id == null) return null;
    final grant = await client.getDownloadUrl(attachmentId: id);
    if (!_current(key, generation)) return null;
    final response = await _http
        .get(
          Uri.parse(
            ApiBaseUrlConfig.rewriteLocalDevUrl(grant['downloadUrl'] as String),
          ),
        )
        .timeout(const Duration(seconds: 30));
    if (!_current(key, generation)) return null;
    if (response.statusCode != 200 ||
        response.bodyBytes.length > teacherSignatureMaxBytes) {
      throw StateError('SIGNATURE_UNAVAILABLE');
    }
    return response.bodyBytes;
  }

  Future<void> load() async {
    if (!available || saving.value || loading.value) return;
    final key = sessionKey;
    final generation = _generation;
    final client = schoolClient();
    final id = session.grants.value!.actorId;
    _loading.value = true;
    _error.value = '';
    try {
      final teacher = await client.teachers.get(id);
      if (!_current(key, generation)) return;
      final attachmentId = teacher['signatureAttachmentId'] as String?;
      if (currentAttachmentId.value != attachmentId) {
        _currentImage.value = null;
        _clearRequestId = null;
      }
      _currentAttachmentId.value = attachmentId;
      final image = await _preview(client, attachmentId, key, generation);
      if (!_current(key, generation)) return;
      _currentImage.value = image;
    } catch (_) {
      if (_current(key, generation)) {
        _error.value = systemL10n().teacherSignatureLoadError;
      }
    } finally {
      if (_current(key, generation)) _loading.value = false;
    }
  }

  Future<bool> save() async {
    final bytes = draft.value;
    if (!available || bytes == null || saving.value) return false;
    final key = sessionKey;
    final generation = _generation;
    final client = schoolClient();
    _saving.value = true;
    _error.value = '';
    _message.value = '';
    try {
      if (!_putDone &&
          _intent != null &&
          DateTime.parse(
            _intent!['expiresAt'] as String,
          ).isBefore(DateTime.now())) {
        _intent = null;
        _attemptId = null;
      }
      _attemptId ??= newProfilePhotoRequestId();
      final intent =
          _intent ??
          await client.createTeacherSignatureUpload({
            'attachmentId': _attemptId,
            'fileName': 'signature.png',
            'mimeType': 'image/png',
            'sizeBytes': bytes.length,
          });
      if (!_current(key, generation)) return false;
      _intent = intent;
      if (!_putDone) {
        final rawHeaders = intent['headers'];
        final headers = <String, String>{
          if (rawHeaders is Map)
            for (final entry in rawHeaders.entries)
              entry.key.toString(): entry.value.toString(),
          'Content-Type': 'image/png',
        };
        final response = await _http
            .put(
              Uri.parse(
                ApiBaseUrlConfig.rewriteLocalDevUrl(
                  intent['uploadUrl'] as String,
                ),
              ),
              headers: headers,
              body: bytes,
            )
            .timeout(const Duration(seconds: 30));
        if (!_current(key, generation)) return false;
        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw StateError('SIGNATURE_UPLOAD_FAILED');
        }
        _putDone = true;
      }
      final teacher = await client.completeTeacherSignatureUpload({
        'attachmentId': intent['attachmentId'],
      });
      if (!_current(key, generation)) return false;
      final savedId = teacher['signatureAttachmentId'] as String?;
      _currentAttachmentId.value = savedId;
      final preview = savedId == intent['attachmentId']
          ? bytes
          : await _preview(client, savedId, key, generation);
      if (!_current(key, generation)) return false;
      _currentImage.value = preview;
      discardDraft();
      _message.value = systemL10n().teacherSignatureSaved;
      return true;
    } catch (failure) {
      if (_current(key, generation)) {
        if (failure is api.ApiError &&
            failure.body.toString().contains('ATTACHMENT_UPLOAD_EXPIRED')) {
          _intent = null;
          _attemptId = null;
          _putDone = false;
        }
        _error.value = systemL10n().teacherSignatureSaveError;
      }
      return false;
    } finally {
      if (_current(key, generation)) _saving.value = false;
    }
  }

  Future<bool> remove() async {
    final id = currentAttachmentId.value;
    if (!available || id == null || saving.value) return false;
    final key = sessionKey;
    final generation = _generation;
    final client = schoolClient();
    _saving.value = true;
    _error.value = '';
    try {
      _clearRequestId ??= newProfilePhotoRequestId();
      final teacher = await client.clearTeacherSignature({
        'requestId': _clearRequestId,
        'attachmentId': id,
      });
      if (!_current(key, generation)) return false;
      final savedId = teacher['signatureAttachmentId'] as String?;
      _currentAttachmentId.value = savedId;
      final preview = await _preview(client, savedId, key, generation);
      if (!_current(key, generation)) return false;
      _currentImage.value = preview;
      discardDraft();
      _message.value = systemL10n().teacherSignatureRemoved;
      return true;
    } catch (_) {
      if (_current(key, generation)) {
        _error.value = systemL10n().teacherSignatureSaveError;
      }
      return false;
    } finally {
      if (_current(key, generation)) _saving.value = false;
    }
  }
}

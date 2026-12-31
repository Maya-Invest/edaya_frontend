import 'dart:typed_data';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'workspace.dart';
import 'storage.dart';

class PersonPhotos {
  PersonPhotos(this.work, this.auth, this.kind, this.actor, this._check);
  final Workspace work;
  final AuthClient auth;
  final String kind, actor;
  final void Function() _check;
  SchoolClient get _client => work.client;

  Uri _transfer(String value) {
    final uri = Uri.parse(value);
    if (uri.origin != Uri.parse(auth.baseUrl).origin ||
        uri.userInfo.isNotEmpty ||
        !uri.path.startsWith('/core/files/memory/')) {
      throw const FormatException('Unexpected photo location');
    }
    return uri;
  }

  Future<Uint8List?> photo(String? path) async {
    _check();
    final id = RegExp(r'^/core/files/([a-zA-Z0-9_-]+)/content$').firstMatch(path ?? '')?.group(1);
    if (id == null) return null;
    final intent = await _client.getDownloadUrl(attachmentId: id);
    _check();
    return fetch(intent['downloadUrl']);
  }

  /// Bytes behind an address the server just granted.
  Future<Uint8List> fetch(String granted) async {
    final response = await auth.businessHttpClient.get(_transfer(granted));
    _check();
    if (response.statusCode != 200) throw ApiError(response.statusCode, null);
    return response.bodyBytes;
  }

  Future<int> photoLimit() async {
    _check();
    final policy = await _client.schoolCapabilities(payload: const {});
    _check();
    final limit = policy['profilePhotoMaxBytes'];
    if (policy['active'] != true ||
        policy['schoolId'] != work.schoolId ||
        limit is! int ||
        limit <= 0) {
      throw ApiError(403, null);
    }
    return limit;
  }

  Future<String> savePhoto(Uint8List bytes) async {
    _check();
    if (bytes.length > await photoLimit()) throw ApiError(413, null);
    _check();
    const mime = 'image/jpeg';
    final key = kind == 'staff'
        ? 'profile-photo-${work.schoolId}-$actor'
        : 'profile-photo-$kind-${work.schoolId}-$actor';
    final details = {
      'ownerKind': kind,
      'ownerId': actor,
      'fileName': 'profile.jpg',
      'mimeType': mime,
      'sizeBytes': bytes.length,
    };
    final intent = await _client.createProfilePhotoUpload({
      ...details,
      'attachmentId': ?preference(key),
    });
    _check();
    final String id = intent['attachmentId'];
    if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(id)) {
      throw const FormatException('Invalid photo identity');
    }
    final uri = _transfer(intent['uploadUrl']);
    remember(key, id);
    final put = await auth.businessHttpClient.put(
      uri,
      headers: const {'Content-Type': mime},
      body: bytes,
    );
    if (put.statusCode < 200 || put.statusCode >= 300) {
      throw ApiError(put.statusCode, null);
    }
    _check();
    await _client.completeProfilePhotoUpload({
      ...details,
      'id': id,
      'schoolId': work.schoolId,
      'storageKey': intent['storageKey'],
      'status': 'ready',
    });
    _check();
    return '/core/files/$id/content';
  }
}

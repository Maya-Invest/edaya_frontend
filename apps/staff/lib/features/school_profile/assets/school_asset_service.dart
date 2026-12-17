import 'dart:typed_data';

import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/services/rust_api.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

enum SchoolAsset {
  logo,
  crest,
  stamp,
  signature;

  String get purpose => 'school.$name';
  String get slot => '${name}AttachmentId';
  bool get publishable => this == logo || this == crest;
}

enum AssetIssue { size, format, unavailable, refresh }

class AssetFile {
  const AssetFile(this.name, this.mime, this.bytes);
  final String name, mime;
  final Uint8List bytes;
  static const max = 1048576;
  static const allowed = {'image/jpeg', 'image/webp', 'image/png'};
  static void validate(String type, int size) {
    if (size < 1 || size > max) throw AssetIssue.size;
    if (!allowed.contains(type)) throw AssetIssue.format;
  }

  void check() {
    validate(mime, bytes.length);
    bool starts(List<int> magic, [int offset = 0]) =>
        bytes.length >= magic.length + offset &&
        listEquals(bytes.sublist(offset, offset + magic.length), magic);
    if (name.isEmpty ||
        name.trim() != name ||
        RegExp(r'[\\/\x00-\x1f]').hasMatch(name) ||
        !switch (mime) {
          'image/jpeg' => starts([255, 216, 255]),
          'image/png' => starts([137, 80, 78, 71, 13, 10, 26, 10]),
          _ => starts('RIFF'.codeUnits) && starts('WEBP'.codeUnits, 8),
        }) {
      throw AssetIssue.format;
    }
  }
}

class SchoolAssetService {
  SchoolAssetService(this.work, this.session, this.mounted);
  final Workspace work;
  final StaffSession session;
  final bool Function() mounted;
  bool get current =>
      mounted() &&
      identical(session.work, work) &&
      session.account?.id == work.account.id;
  bool get manage => current && work.can('SCHOOL_LIFECYCLE_MANAGE');

  void _check(bool writing) {
    if (!(writing ? manage : current)) throw AssetIssue.unavailable;
  }

  /// Rust grants are private, expiring links. Never forward the bearer token
  /// to redirects, a storage host, or another application route.
  Future<Uint8List> _transfer(String link, [AssetFile? file]) async {
    final auth = session.auth;
    final origin = Uri.parse(rustOrigin(auth.baseUrl));
    final url = Uri.parse(link);
    if (!url.hasAuthority ||
        url.origin != origin.origin ||
        url.userInfo.isNotEmpty ||
        url.hasQuery ||
        url.hasFragment ||
        !RegExp(r'^/core/files/memory/[-_a-zA-Z0-9]+$').hasMatch(url.path)) {
      throw AssetIssue.unavailable;
    }
    _check(file != null);
    final req = http.Request(file == null ? 'GET' : 'PUT', url)
      ..followRedirects = false;
    if (file != null) {
      req.headers['Content-Type'] = file.mime;
      req.bodyBytes = file.bytes;
    }
    final response = await auth.businessHttpClient.send(req);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      await response.stream.drain<void>();
      throw AssetIssue.unavailable;
    }
    if (file != null) {
      await response.stream.drain<void>();
      return Uint8List(0);
    }
    final data = BytesBuilder(copy: false);
    await for (final chunk in response.stream) {
      _check(false);
      if (data.length + chunk.length > AssetFile.max) throw AssetIssue.size;
      data.add(chunk);
    }
    return data.takeBytes();
  }

  Future<Uint8List> preview(String id) async {
    _check(false);
    if (!RegExp(r'^[-a-zA-Z0-9_.]+$').hasMatch(id) || id == '..' || id == '.') {
      throw AssetIssue.unavailable;
    }
    final grant = await work.client.getDownloadUrl(attachmentId: id);
    return _transfer(grant['downloadUrl'] as String);
  }

  // Retain only pending transfers, scoped to this editor and the exact bytes.
  final _pending = <SchoolAsset, ({AssetFile file, String id})>{};
  Future<void> upload(SchoolAsset asset, AssetFile file) async {
    _check(true);
    file.check();
    final pending = _pending.remove(asset);
    final metadata = {
      'purpose': asset.purpose,
      'fileName': file.name,
      'mimeType': file.mime,
      'sizeBytes': file.bytes.length,
    };
    final intent = await work.client
        .runCommand('create-school-issuance-asset-upload', {
          ...metadata,
          if (pending != null &&
              pending.file.name == file.name &&
              pending.file.mime == file.mime &&
              listEquals(pending.file.bytes, file.bytes))
            'attachmentId': pending.id,
        });
    _check(true);
    final id = intent['attachmentId'] as String;
    final key = intent['storageKey'] as String;
    if (id.isEmpty || key.isEmpty || intent['status'] != 'pending_upload') {
      throw AssetIssue.unavailable;
    }
    _pending[asset] = (file: file, id: id);
    await _transfer(intent['uploadUrl'] as String, file);
    _check(true);
    final saved = await work.client
        .runCommand('complete-school-issuance-asset-upload', {
          ...metadata,
          'id': id,
          'schoolId': work.schoolId,
          'ownerKind': 'school',
          'ownerId': work.schoolId,
          'storageKey': key,
          'status': 'ready',
        });
    if (saved['id'] != id ||
        saved['schoolId'] != work.schoolId ||
        saved['purpose'] != asset.purpose) {
      throw AssetIssue.unavailable;
    }
    _pending.remove(asset);
  }

  Future<void> remove(SchoolAsset asset) async {
    _check(true);
    final school = await work.client.runCommand('clear-school-issuance-asset', {
      'purpose': asset.purpose,
    });
    if (school['id'] != work.schoolId || school[asset.slot] != null) {
      throw AssetIssue.unavailable;
    }
    _pending.remove(asset);
  }
}

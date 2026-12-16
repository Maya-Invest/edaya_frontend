import 'dart:convert';
import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'staff_session.dart';
import 'document_download_stub.dart'
    if (dart.library.js_interop) 'document_download_web.dart';

abstract final class DocumentDownload {
  static Uri location(String url, String origin) {
    final uri = Uri.parse(url);
    if (!uri.hasAuthority ||
        uri.origin != Uri.parse(origin).origin ||
        uri.userInfo.isNotEmpty ||
        !uri.path.startsWith('/core/files/memory/')) {
      throw const FormatException('Unexpected transfer location');
    }
    return uri;
  }

  static Future<void> save(
    StaffSession session,
    Workspace work,
    String id,
    String prefix,
    bool Function() active,
  ) async {
    if (!active()) return;
    final grant = await work.client.grantDocumentDownload({'id': id});
    if (!active()) return;
    final uri = location(grant['downloadUrl'], session.auth.baseUrl);
    final response = await session.auth.businessHttpClient.get(uri);
    if (!active()) return;
    final bytes = response.bodyBytes;
    if (response.statusCode != 200 ||
        bytes.length < 5 ||
        ascii.decode(bytes.sublist(0, 5)) != '%PDF-') {
      throw const FormatException('Invalid document');
    }
    savePdf(
      '$prefix-${id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '')}.pdf',
      bytes,
    );
  }
}

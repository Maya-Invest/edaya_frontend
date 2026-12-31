import 'dart:typed_data';

import 'package:edaya_api_client/edaya_api_client.dart';

import 'browser.dart' as browser;
import 'json.dart';
import 'session.dart';

/// Reads the bytes behind a grant the server has just issued.
///
/// The address is checked before anything is fetched: a file only ever comes
/// from the server this session is signed in to.
Future<Uint8List> fetchGranted(Session session, Object? address) async {
  final uri = Uri.parse('$address');
  final origin = Uri.parse(session.auth.baseUrl).origin;
  if (!uri.hasAuthority ||
      uri.origin != origin ||
      uri.userInfo.isNotEmpty ||
      !uri.path.startsWith('/core/files/memory/')) {
    throw const FormatException('Unexpected file location');
  }
  final response = await session.auth.businessHttpClient.get(uri);
  if (response.statusCode != 200) throw ApiError(response.statusCode, null);
  return response.bodyBytes;
}

/// An issued document: receipt, statement, report card.
Future<void> downloadIssuance(Session session, String issuanceId, String name) async {
  final grant = await session.desk.client.runQuery('grant-document-download', {'id': issuanceId});
  final bytes = await fetchGranted(session, grant['downloadUrl']);
  final pdf = bytes.length > 5 && String.fromCharCodes(bytes.take(5)) == '%PDF-';
  if (!pdf) throw const FormatException('Not a PDF');
  browser.saveFile(fileName(name, 'pdf'), 'application/pdf', bytes);
}

String fileName(String name, String extension) {
  final safe = plain(name).replaceAll(RegExp('[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
  return '${safe.isEmpty ? 'document' : safe}.$extension';
}

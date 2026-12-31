import 'dart:convert';
import 'dart:io';

import 'package:edaya_api_client/edaya_api_client.dart' hide AuthTerms;
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_staff_next/core/json.dart';

/// A disposable local API with the demo school. See README.md, "Check it
/// against the real API".
final api = Platform.environment['EDAYA_API_URL'] ?? '';
final mailbox = Platform.environment['EDAYA_TEST_OTP_FILE'] ?? '';

String? get skipReason {
  if (api.isEmpty || mailbox.isEmpty) return 'needs a local development API';
  // These tests change records. Never on a shared server.
  if (Uri.parse(api).host != '127.0.0.1') return 'runs only against 127.0.0.1';
  return null;
}

/// An ordinary Thursday of the demo school's first term, whatever the date is
/// when a test runs.
final ordinaryDay = DateTime.utc(2026, 11, 19, 10, 20);

/// People of the demo school.
String demo(String name) => '$name@ecole-ci.edaya.dev';
final owner = demo('a.kone');

Future<Json> mail(String to, String channel, DateTime since) async {
  final deadline = DateTime.now().add(const Duration(seconds: 15));
  while (DateTime.now().isBefore(deadline)) {
    for (final line in File(mailbox).readAsLinesSync().reversed) {
      final row = jsonDecode(line) as Json;
      if (row['destination'] == to &&
          row['channel'] == channel &&
          (row['deliveredAt'] as int) >= since.millisecondsSinceEpoch) {
        return row;
      }
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  throw StateError('No $channel message arrived');
}

/// Test files run side by side, and a new code replaces the one before it, so
/// one person signs in at a time.
Future<AuthClient> signIn(String email, {AuthClient? client}) async {
  final lock = await File('$mailbox.lock').open(mode: FileMode.append);
  await lock.lock(FileLock.blockingExclusive);
  try {
    return await _signIn(email, client ?? AuthClient(baseUrl: api));
  } finally {
    await lock.close();
  }
}

Future<AuthClient> _signIn(String email, AuthClient auth) async {
  final since = DateTime.now();
  final sent = await auth.sendEmailOtp(email: email);
  if (!sent.isSuccess) throw sent.error!;
  final result = await auth.verifyOtp((await mail(email, 'email', since))['code'] as String);
  if (!result.isSuccess) throw result.error!;
  return auth;
}

/// What a family app of the demo school talks to.
Future<SchoolClient> familyClient(
  String email, {
  required String school,
  required String guardian,
}) async {
  final auth = await signIn(email);
  return SchoolClient(
    HttpTransport(
      baseUrl: auth.baseUrl,
      client: auth.businessHttpClient,
      getAccessToken: auth.getAccessToken,
      invalidateAccessToken: auth.invalidateAccessToken,
      getSchoolId: () => school,
      getAcademicYearId: () => null,
      getActorId: () => guardian,
      getActorKind: () => 'guardian',
    ),
  );
}

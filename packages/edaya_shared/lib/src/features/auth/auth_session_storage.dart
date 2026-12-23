import 'package:edaya_auth/edaya_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Only the signed renewal credential is persisted, in the OS secure store.
class AuthSessionStorage {
  AuthSessionStorage({FlutterSecureStorage? secureStorage})
    : _secure =
          secureStorage ??
          const FlutterSecureStorage(
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.first_unlock_this_device,
            ),
          );
  final FlutterSecureStorage _secure;
  static const cookiesKey = 'edaya_auth_cookies';
  static const loggedOutKey = 'edaya_auth_logged_out';
  static const renewalKey = 'edaya_auth_renewal_v2';
  static const originKey = 'edaya_auth_renewal_origin_v2';
  static const _contextOrigin = 'edaya_school_context_origin_v2';

  Future<bool> isLoggedOut() async =>
      (await SharedPreferences.getInstance()).getBool(loggedOutKey) ?? false;
  Future<void> markLoggedOut() async =>
      (await SharedPreferences.getInstance()).setBool(loggedOutKey, true);
  Future<void> markLoggedIn() async =>
      (await SharedPreferences.getInstance()).remove(loggedOutKey);

  Future<void> persist(AuthClient client) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_contextOrigin, Uri.parse(client.baseUrl).origin);
    await prefs.remove(cookiesKey);
    if (kIsWeb) return;
    final credential = client.renewalCredential;
    if (credential == null) {
      await clearCookies();
      return;
    }
    await _secure.write(
      key: originKey,
      value: Uri.parse(client.baseUrl).origin,
    );
    await _secure.write(key: renewalKey, value: credential);
  }

  Future<void> restoreInto(AuthClient client) async {
    final prefs = await SharedPreferences.getInstance();
    final origin = Uri.parse(client.baseUrl).origin;
    client.clearCredentials();
    // A pre-cutover credential can belong to a different issuer even when
    // the public origin did not change. Keep offline drafts and demo data.
    if (prefs.getString(_contextOrigin) != origin ||
        prefs.containsKey(cookiesKey)) {
      if (!kIsWeb) {
        await _secure.delete(key: 'edaya_auth_renewal_v1');
        await _secure.delete(key: 'edaya_auth_renewal_origin_v1');
      }
      await clearCookies();
      await clearSchoolContext(prefs);
      await prefs.setString(_contextOrigin, origin);
      return;
    }
    if (kIsWeb) return;
    final savedOrigin = await _secure.read(key: originKey);
    if (savedOrigin != origin) {
      await clearCookies();
      await clearSchoolContext(prefs);
      return;
    }
    final credential = await _secure.read(key: renewalKey);
    if (credential != null) client.restoreRenewalCredential(credential);
  }

  Future<void> clearSchoolContext(SharedPreferences prefs) async {
    const keys = {
      'edaya_selected_actor_id',
      'edaya_selected_school_id',
      'edaya_selected_actor_kind',
    };
    for (final key in keys) {
      if (prefs.containsKey(key)) await prefs.remove(key);
    }
  }

  Future<void> clearCookies() async {
    await (await SharedPreferences.getInstance()).remove(cookiesKey);
    if (kIsWeb) return;
    await _secure.delete(key: renewalKey);
    await _secure.delete(key: originKey);
  }
}

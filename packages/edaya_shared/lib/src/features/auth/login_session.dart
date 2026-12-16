import 'package:edaya_auth/edaya_auth.dart';

/// The login form hands a verified account to its host for workspace admission.
abstract interface class LoginSession {
  Future<String?> completeSignIn(AuthUser signedInUser);
  Future<void> clearForApiUrlChange();
}

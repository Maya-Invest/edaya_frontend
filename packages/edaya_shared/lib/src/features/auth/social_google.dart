import 'package:flutter/material.dart';
import 'package:google_sign_in_android/google_sign_in_android.dart';
import 'package:google_sign_in_ios/google_sign_in_ios.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';

// Each native adapter owns one nonce. Never reinitialize the process-wide
// GoogleSignIn singleton or reuse a previous transaction's token.
Future<String?> googleCredential(
  BuildContext context,
  String clientId,
  String? ios,
  String nonce,
) => nativeCredential(
  ios == null ? GoogleSignInAndroid() : GoogleSignInIOS(),
  clientId,
  ios,
  nonce,
);

Future<String?> nativeCredential(
  GoogleSignInPlatform adapter,
  String clientId,
  String? ios,
  String nonce,
) async {
  await adapter.init(
    InitParameters(clientId: ios, serverClientId: clientId, nonce: nonce),
  );
  try {
    final result = await adapter.authenticate(const AuthenticateParameters());
    return result.authenticationTokens.idToken;
  } on GoogleSignInException catch (e) {
    if (e.code == GoogleSignInExceptionCode.canceled) return null;
    rethrow;
  }
}

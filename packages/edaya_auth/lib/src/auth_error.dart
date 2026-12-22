class AuthError {
  const AuthError({required this.message, this.code});

  factory AuthError.fromJson(Map<String, dynamic> json) {
    final rawMessage = json['message'] as String? ?? 'Authentication failed';
    return AuthError(
      message: normalizeAuthErrorMessage(rawMessage),
      code: json['code'] as String?,
    );
  }

  final String message;
  final String? code;

  @override
  String toString() => code == null ? message : '$code: $message';
}

/// The token endpoint rejected the current session, even if the body was empty.
class AuthSessionExpired extends AuthError {
  AuthSessionExpired(AuthError error)
    : super(message: error.message, code: error.code);
}

/// Maps low-level API/runtime failures to user-facing sign-in messages.
String normalizeAuthErrorMessage(String message) {
  final trimmed = message.trim();
  final lower = trimmed.toLowerCase().replaceAll('_', ' ').replaceAll('-', ' ');

  if (trimmed.contains('Aborted()') || trimmed.contains('ASSERTIONS')) {
    return 'Sign-in failed. For local dev, run `cargo xtask seed local` in edaya_backend_rust.';
  }

  if (lower.contains('invalid otp') ||
      lower.contains('invalid code') ||
      lower.contains('otp expired') ||
      lower.contains('invalid credentials')) {
    return 'Invalid or expired verification code.';
  }

  return trimmed.isEmpty ? 'Authentication failed' : trimmed;
}

const guardianLoginRoute = '/login';
const guardianHomeRoute = '/home';
const guardianWaitingRoute = '/waiting';

/// WhatsApp invitation buttons (approved by Meta) open `/account_linking/{role}/{token}`;
/// the apps redirect them to `/invite/{role}/{token}`.
bool isInvitationRoutePath(String matchedLocation) {
  return matchedLocation == '/invite' ||
      matchedLocation.startsWith('/invite/') ||
      matchedLocation.startsWith('/account_linking/');
}

/// Only accept a single binary hint. Never use a URL supplied by a message.
String? invitationBackend(Uri uri) {
  final parts = uri.pathSegments;
  if (parts.length != 3 ||
      !const {'invite', 'account_linking'}.contains(parts.first) ||
      !const {'teacher', 'guardian'}.contains(parts[1]) ||
      parts.last.isEmpty)
    return null;
  final values = uri.queryParametersAll['b'];
  if (values == null || values.length != 1) return null;
  return const {'0', '1'}.contains(values.single) ? values.single : null;
}

/// Preserve the issuer through WhatsApp redirects and a sign-in detour.
String accountLinkingInvitationRoute(String role, String token, [Uri? source]) {
  final backend = source == null ? null : invitationBackend(source);
  final query = backend == null ? '' : '?b=$backend';
  return '/invite/$role/${Uri.encodeComponent(token)}$query';
}

bool guardianHasLinkedChildren({
  required bool hasSchoolSession,
  required bool hasLinkedStudents,
}) {
  return hasSchoolSession && hasLinkedStudents;
}

String resolveGuardianPostAuthHome({
  required bool hasSchoolSession,
  required bool hasLinkedStudents,
}) {
  return guardianHasLinkedChildren(
        hasSchoolSession: hasSchoolSession,
        hasLinkedStudents: hasLinkedStudents,
      )
      ? guardianHomeRoute
      : guardianWaitingRoute;
}

bool _isGuardianIdentityOnlyRoute(String matchedLocation) {
  return matchedLocation == guardianWaitingRoute ||
      matchedLocation == '/profiles' ||
      matchedLocation == '/settings' ||
      matchedLocation == '/account' ||
      matchedLocation.startsWith('/account/');
}

String? resolveGuardianAuthRedirect({
  required bool isAuthenticated,
  required String matchedLocation,
  bool resumeInvitation = false,
  String? resumeInvitationRoute,
  bool hasSchoolSession = false,
  bool linkedStudentsResolved = false,
  bool hasLinkedStudents = false,
  bool needsProfileSelection = false,
}) {
  final isInviteRoute = isInvitationRoutePath(matchedLocation);
  final isLoginRoute = matchedLocation == guardianLoginRoute;

  if (!isAuthenticated) {
    if (isInviteRoute || isLoginRoute) {
      return null;
    }
    return guardianLoginRoute;
  }

  if (resumeInvitation && isLoginRoute && resumeInvitationRoute != null) {
    return resumeInvitationRoute;
  }

  if (needsProfileSelection && matchedLocation != '/profiles') {
    return '/profiles';
  }

  final readyForHome = guardianHasLinkedChildren(
    hasSchoolSession: hasSchoolSession,
    hasLinkedStudents: hasLinkedStudents,
  );
  final waitingForChildren =
      !readyForHome && (linkedStudentsResolved || !hasSchoolSession);

  if (isLoginRoute) {
    if (!linkedStudentsResolved && hasSchoolSession) {
      return null;
    }
    return resolveGuardianPostAuthHome(
      hasSchoolSession: hasSchoolSession,
      hasLinkedStudents: hasLinkedStudents,
    );
  }

  if (waitingForChildren &&
      !isInviteRoute &&
      !_isGuardianIdentityOnlyRoute(matchedLocation)) {
    return guardianWaitingRoute;
  }

  if (readyForHome && matchedLocation == guardianWaitingRoute) {
    return guardianHomeRoute;
  }

  return null;
}

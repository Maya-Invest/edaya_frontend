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

/// A link may carry a path token or an opaque token in a fragment. Never
/// promote a fragment secret into a path, where it would reach the web server.
String mobileInvitationToken(Uri source) {
  final parts = source.pathSegments;
  if (parts.length != 3 ||
      !const {'invite', 'account_linking'}.contains(parts.first) ||
      !const {'teacher', 'guardian'}.contains(parts[1])) {
    return '';
  }
  if (parts.last != 'link') return parts.last;
  try {
    final tokens = Uri(query: source.fragment).queryParametersAll['token'];
    return tokens != null && tokens.length == 1 ? tokens.single : '';
  } on FormatException {
    return '';
  }
}

String accountLinkingInvitationRoute(Uri source) {
  final token = mobileInvitationToken(source);
  final parts = source.pathSegments;
  if (parts.length != 3) return '/invite';
  return Uri(
    pathSegments: ['', 'invite', parts[1], parts.last],
    fragment: parts.last == 'link'
        ? 'token=${Uri.encodeQueryComponent(token)}'
        : null,
  ).toString();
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

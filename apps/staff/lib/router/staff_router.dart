import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:edaya_staff/features/demo_login/demo_login_controller.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:edaya_staff/router/destination.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/router/directory_query.dart';
import 'package:edaya_staff/router/workspace_navigation.dart';

import 'package:edaya_staff/features/school_notifications/school_event.dart';
import 'package:edaya_staff/features/grade_levels/grade_level_links.dart';
import 'package:edaya_staff/features/staff/staff_routes.dart';
import 'package:edaya_staff/features/subject_catalog/subject_compatibility.dart';

typedef Location = ({Uri uri, String? origin});

/// Only keep public login state. Never put identity, OTP or a password in history.
Uri canonicalLogin(Uri uri) {
  final q = uri.queryParameters;
  final portal = q['portal'];
  final safe = <String, String>{
    if (const {'teacher', 'guardian', 'student'}.contains(portal))
      'portal': portal!,
    if (q['error']?.trim().toUpperCase() == 'INVALID_TOKEN')
      'error': 'INVALID_TOKEN',
    if (q['panel'] == 'signup' || q['panel'] == 'signin') 'panel': q['panel']!,
    if (q['method'] == 'phone-otp' || q['method'] == 'email-otp')
      'method': q['method']!,
  };
  return Uri(path: uri.path, queryParameters: safe.isEmpty ? null : safe);
}

Uri? linkingTarget(Uri uri) {
  final parts = uri.pathSegments;
  if (parts.length != 3 || parts.first != 'account_linking') return null;
  final issuer = uri.queryParametersAll['b'];
  return Uri(
    pathSegments: ['', 'invite', parts[1], parts[2]],
    queryParameters: issuer == null ? null : {'b': issuer},
    fragment: uri.hasFragment ? uri.fragment : null,
  );
}

/// Only the router writes browser history. The delegate also reports Back,
/// Forward and platform deep links that bypass in-app actions.
class StaffRouter extends LevitController {
  StaffRouter(this.session, this.home, this.initial);
  final StaffSession session;
  final Widget home;
  final String? initial;
  late final GoRouter router;
  final _location = LxVar<Location>((
    uri: Uri(path: '/'),
    origin: null,
  ), isSensitive: true);
  late final location = _location.asReadable;
  final _exitChecks = <Future<bool> Function(Uri)>[];
  bool _checking = false;

  /// Editors own the returned disposer. Innermost scopes decide first.
  VoidCallback guardExit(Future<bool> Function(Uri next) check) {
    _exitChecks.add(check);
    return () => _exitChecks.remove(check);
  }

  Future<OnEnterResult> _checkExit(Uri next) async {
    if (_checking) return const Block.stop();
    _checking = true;
    try {
      for (final check in _exitChecks.reversed.toList()) {
        if (_exitChecks.contains(check) && !await check(next)) {
          return const Block.stop();
        }
        if (isClosed) return const Block.stop();
      }
      return const Allow();
    } finally {
      _checking = false;
    }
  }

  /// Context changes can replace a workspace without changing the URL.
  Future<bool> canLeave(Uri next) async => await _checkExit(next) is Allow;

  @override
  void onInit() {
    super.onInit();
    final refresh = lxValueListenable(session.admission);
    router = own(
      GoRouter(
        initialLocation: initial,
        refreshListenable: refresh,
        onEnter: (_, current, next, _) {
          if (_exitChecks.isEmpty ||
              current.uri == next.uri ||
              session.admission.value == Admission.loading) {
            return const Allow();
          }
          return _checkExit(next.uri);
        },
        redirect: (_, state) {
          final uri = state.uri;
          final admission = session.admission.value;
          if (uri.path == '/__design') return kDebugMode ? null : '/';
          if (uri.path == '/') {
            return switch (admission) {
              Admission.ready => '/dashboard',
              Admission.anonymous => '/login',
              Admission.onboarding => '/onboarding',
              _ => null,
            };
          }
          final invite = linkingTarget(uri);
          if (invite != null) return invite.toString();
          if (admission == Admission.anonymous &&
              WorkspaceNavigation.resolve(uri)?.isWorkspace == true) {
            return '/login';
          }
          if (uri.path == '/onboarding') {
            if (admission == Admission.anonymous) return '/login';
            if (admission == Admission.ready) return '/dashboard';
            if (admission == Admission.onboarding) {
              final draft = session.setup!;
              final requested = int.tryParse(uri.queryParameters['step'] ?? '');
              final step = draft.committed
                  ? 4
                  : (requested ?? draft.reached).clamp(1, draft.reached);
              final clean = '/onboarding?step=$step';
              if (uri.toString() != clean) return clean;
            }
          } else if (admission == Admission.onboarding &&
              uri.path != '/support' &&
              uri.path != '/account/security' &&
              uri.pathSegments.firstOrNull != 'invite') {
            return '/onboarding';
          }
          final work = session.work;
          if (admission == Admission.ready && work != null) {
            final routeId = WorkspaceNavigation.resolve(uri)?.id;
            if (routeId == 'R095') {
              return uri
                  .replace(
                    path: '/school/corrections',
                    queryParameters: {
                      ...uri.queryParametersAll,
                      'workflow': 'grades',
                    },
                  )
                  .toString();
            }
            if (routeId == 'R030' && WorkspaceLink.timetable.allows(work.can) ||
                routeId == 'R007' &&
                    WorkspaceLink.evaluations.allows(work.can)) {
              return uri
                  .replace(pathSegments: ['', ...uri.pathSegments, 'details'])
                  .toString();
            }
            if ((routeId == 'R010' || routeId == 'R010D') &&
                WorkspaceLink.evaluations.allows(work.can)) {
              return Uri(
                pathSegments: [
                  '',
                  'classes',
                  uri.pathSegments[1],
                  'evaluations',
                  if (routeId == 'R010D') ...[uri.pathSegments.last, 'details'],
                ],
              ).toString();
            }
            if (routeId == 'R081' && work.can('FINANCIAL_REPORT_READ')) {
              return uri
                  .replace(path: '/configuration/tools/finance-checks')
                  .toString();
            }
            if (routeId == 'R088' &&
                WorkspaceLink.familyFeedback.allows(work.can)) {
              return uri
                  .replace(pathSegments: ['', ...uri.pathSegments, 'setup'])
                  .toString();
            }
            if (routeId == 'R112' && WorkspaceLink.teachers.allows(work.can)) {
              return teacherHubAddress(uri).toString();
            }
            if ((routeId == 'R023' || routeId == 'R023D') &&
                WorkspaceLink.teaching.allows(work.can)) {
              return uri
                  .replace(
                    pathSegments: [
                      '',
                      ...uri.pathSegments.take(2),
                      'teaching',
                      if (routeId == 'R023D') ...[
                        uri.pathSegments.last,
                        'progression',
                      ],
                    ],
                  )
                  .toString();
            }
            if (routeId == 'R025' && WorkspaceLink.teaching.allows(work.can)) {
              return uri
                  .replace(
                    pathSegments: ['', ...uri.pathSegments, 'progression'],
                  )
                  .toString();
            }
            if (routeId == 'R003' &&
                WorkspaceLink.classStudents.allows(work.can)) {
              return WorkspaceLink.classStudents
                  .uri(classId: uri.pathSegments[1])
                  .toString();
            }
            if (routeId == 'R014' &&
                WorkspaceLink.classStudents.allows(work.can)) {
              return uri
                  .replace(pathSegments: ['', ...uri.pathSegments, 'profile'])
                  .toString();
            }
            if ((routeId == 'R106' && WorkspaceLink.students.allows(work.can) ||
                    routeId == 'R017' &&
                        WorkspaceLink.classStudents.allows(work.can)) &&
                uri.queryParameters['modal'] == 'enrollment-progression') {
              final params = Map<String, dynamic>.of(uri.queryParametersAll)
                ..remove('modal')
                ..remove('modalTarget');
              return uri.replace(queryParameters: params).toString();
            }
            if (routeId == 'R073' && WorkspaceLink.fees.allows(work.can)) {
              return '/finance/fees';
            }
            if (WorkspaceLink.staff.allows(work.can)) {
              final target = staffRedirect(uri);
              if (target != null) return target.toString();
            }
            if (WorkspaceLink.structure.allows(work.can)) {
              if (const {'R052', 'R052D', 'R062'}.contains(routeId) &&
                  work.can('REPORT_CARD_CONFIGURE')) {
                return reportSubjectLink(uri).toString();
              }
              if (routeId == 'R068' || routeId == 'R036') {
                return uri
                    .replace(
                      pathSegments: [
                        '',
                        'configuration',
                        'structure',
                        routeId == 'R068' ? 'subjects' : 'classes',
                        ...uri.pathSegments.skip(2),
                      ],
                    )
                    .toString();
              }
              if (const {'R034', 'R038', 'R056'}.contains(routeId)) {
                return gradeLevelRedirect(uri)?.toString();
              }
              if (routeId == 'R064' ||
                  routeId == 'R058' && _canOpenClass(work)) {
                return uri
                    .replace(
                      pathSegments: [
                        '',
                        ...uri.pathSegments.take(4),
                        routeId == 'R064' ? 'progression' : 'profile',
                      ],
                    )
                    .toString();
              }
            }
            if (routeId == 'R046' &&
                WorkspaceLink.gradeScales.allows(work.can)) {
              return uri
                  .replace(path: '/configuration/grade-scales')
                  .toString();
            }
            if (routeId == 'R042' &&
                WorkspaceLink.notificationTemplates.allows(work.can) &&
                SchoolEvent.fromKey(uri.pathSegments.elementAtOrNull(2)) ==
                    null) {
              final params = Map.of(uri.queryParametersAll);
              if (uri.queryParameters['modal'] == 'edit') {
                params.remove('modal');
              }
              return uri
                  .replace(
                    path: '/configuration/notifications',
                    queryParameters: params,
                  )
                  .toString();
            }
            final target = WorkspaceNavigation.otherSettings(uri, work.can);
            if (target != null) return target.toString();
          }
          if (uri.path == demoLoginPath && !demoLoginEnabled) return '/login';
          if (uri.path == '/login' || uri.path == demoLoginPath) {
            if (session.admission.value == Admission.ready) return '/dashboard';
            final clean = canonicalLogin(uri);
            if (clean.toString() != uri.toString()) return clean.toString();
          }
          if (uri.pathSegments.length == 3 &&
              uri.pathSegments.first == 'school' &&
              ['students', 'teachers'].contains(uri.pathSegments[1])) {
            return uri.replace(path: '${uri.path}/profile').toString();
          }
          return null;
        },
        routes: [
          GoRoute(
            path: '/:page(.*)',
            pageBuilder: (_, state) =>
                NoTransitionPage(key: const ValueKey('staff'), child: home),
          ),
        ],
      ),
      dispose: (router) => router.dispose(),
    );

    final delegate = router.routerDelegate;
    void sync() {
      final match = delegate.currentConfiguration;
      if (isClosed || match.isEmpty) return;
      final origin = match.extra;
      _location.value = (
        uri: match.uri,
        origin: origin is String ? origin : null,
      );
    }

    delegate.addListener(sync);
    own(() => delegate.removeListener(sync));
    sync();
    LxWorker.onChangeDistinct(session.admission, (state) {
      final portal = session.portal;
      if (state != Admission.restricted || portal == null || !_portalEntry) {
        return;
      }
      unawaited(_exitPortal(portal));
    });
  }

  Uri get address => location.value.uri;

  // Admission changes on public entry points, not on every workspace URL.
  late final admissionRoute = lxComputed(
    () => (
      design: showDesign ? address : null,
      invite: showInvite ? address : null,
      support: showSupport,
      security: showSecurity,
      demo: showDemo,
    ),
    eager: true,
    isSensitive: true,
  );
  bool get isLogin => address.path == '/login' || address.path == demoLoginPath;
  bool get _portalEntry =>
      isLogin ||
      address.path == '/' ||
      WorkspaceNavigation.resolve(address)?.isWorkspace == true;
  bool get showDemo => address.path == demoLoginPath && demoLoginEnabled;
  bool get showDesign => kDebugMode && address.path == '/__design';
  bool get showSupport => address.path == '/support';
  bool get showInvite =>
      address.path == '/invite' ||
      (address.pathSegments.length == 3 &&
          address.pathSegments.first == 'invite');
  bool get showSecurity =>
      session.account != null && address.path == '/account/security';

  Future<void> _exitPortal(String portal) async {
    await session.logout();
    if (!isClosed &&
        session.admission.value == Admission.anonymous &&
        _portalEntry) {
      replace('/login?portal=$portal');
    }
  }

  void replace(String path) {
    final context = router.routerDelegate.navigatorKey.currentContext;
    if (context == null) {
      router.go(path);
      return;
    }
    Router.neglect(context, () => router.go(path));
  }

  void go(Destination page) => router.go(page.path);
  void open(Uri uri, {Uri? from}) =>
      router.go(uri.toString(), extra: from?.toString());

  void replaceQuery(Uri uri) {
    final context = router.routerDelegate.navigatorKey.currentContext;
    if (context == null || location.value.uri.path != uri.path) return;
    Router.neglect(context, () => open(uri));
  }
}

Uri teacherHubAddress(Uri source) {
  final params = <String, String>{};
  for (final key in ['q', 'class', 'teacher']) {
    final value = source.queryParametersAll[key]?.firstOrNull?.trim();
    if (value != null && value.isNotEmpty) params[key] = value;
  }
  return Uri(
    path: '/configuration/tools/teacher-assignments',
    queryParameters: params.isEmpty ? null : params,
  );
}

bool _canOpenClass(Workspace work) =>
    work.can('SCHOOL_STRUCTURE_READ') || work.can('SCHOOL_CONFIGURE');

/// A linked guardian replaces the inspection while keeping the student list.
/// Validate both the local return address and the right to read that list.
class StaffRoute {
  StaffRoute(Location location, Workspace work)
    : uri = location.uri,
      milestone = WorkspaceNavigation.resolve(location.uri),
      destination = Destination.resolve(location.uri) {
    final target = destination;
    denied =
        milestone?.isWorkspace == true &&
        (!milestone!.allows(work.can) ||
            (const {'R071', 'R112'}.contains(milestone?.id) &&
                !WorkspaceLink.teachers.allows(work.can)) ||
            (const {'R058', 'R059', 'R060'}.contains(milestone?.id) &&
                !_canOpenClass(work)));
    allowed = !denied && target != null && work.can(target.permission);
    final candidate = Uri.tryParse(location.origin ?? '');
    if (allowed &&
        id != null &&
        target == Destination.guardians &&
        candidate != null &&
        !candidate.hasScheme &&
        !candidate.hasAuthority &&
        const {
          'R110',
          'R021',
        }.contains(WorkspaceNavigation.resolve(candidate)?.id) &&
        Destination.resolve(candidate) == Destination.students &&
        work.can(Destination.students.permission)) {
      final inClass = candidate.pathSegments.first == 'classes';
      from = DirectoryQuery(
        Destination.students,
        candidate.queryParameters,
        classId: inClass ? candidate.pathSegments[1] : null,
      ).address(id: candidate.pathSegments[inClass ? 3 : 2]);
    } else {
      from = null;
    }
  }
  final Uri uri;
  final WorkspaceRoute? milestone;
  late final bool denied;
  final Destination? destination;
  late final bool allowed;
  late final Uri? from;
  String? get classId {
    final source = from ?? uri;
    return source.pathSegments.firstOrNull == 'classes'
        ? source.pathSegments.elementAtOrNull(1)
        : null;
  }

  String? get id => uri.pathSegments.elementAtOrNull(
    uri.pathSegments.firstOrNull == 'classes' ? 3 : 2,
  );
  Destination? get collection =>
      from == null ? destination : Destination.students;
  Map<String, String> get fields => (from ?? uri).queryParameters;
}

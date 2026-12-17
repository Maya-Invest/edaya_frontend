import '../design/edaya.dart';
import 'package:edaya_shared/design.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:flutter/services.dart';
import 'navigation.dart';
import 'package:syncfusion_localizations/syncfusion_localizations.dart';
import '../session.dart';
import '../routing/routes.dart';
import '../features/login/login.dart';
import '../features/login/campus.dart';
import 'preferences.dart';
import 'workspace.dart';
import 'workspace_controller.dart';

class AdminApp extends LScopedView<AdminRouter> {
  const AdminApp({super.key, this.initialLocation});
  final String? initialLocation;
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<AdminRouter>(
      () => AdminRouter(scope.find<AdminSession>(), initialLocation),
    );
  }

  @override
  Widget buildView(BuildContext context, AdminRouter controller) {
    final s = controller.session;
    final router = controller.router;
    final branded = s.palette == 'edaya';
    return MaterialApp.router(
      title: 'EDaya Admin',
      debugShowCheckedModeBanner: false,
      locale: Locale(s.locale),
      supportedLocales: const [Locale('fr'), Locale('en')],
      localizationsDelegates: const [
        ...GlobalMaterialLocalizations.delegates,
        SfGlobalLocalizations.delegate,
      ],
      theme: edayaWebTheme(dark: false, branded: branded),
      darkTheme: edayaWebTheme(dark: true, branded: branded),
      themeMode: ThemeMode.values.byName(s.mode),
      themeAnimationDuration: Desk.motion(context, Desk.standard),
      routerConfig: router,
    );
  }
}

class AdminRouter extends LevitController {
  AdminRouter(this.session, this.initialLocation);
  final AdminSession session;
  final String? initialLocation;
  late final GoRouter router;
  @override
  void onInit() {
    super.onInit();
    final refresh = own(session.admission.asValueListenable());
    router = own(
      GoRouter(
        initialLocation: initialLocation,
        refreshListenable: refresh,
        onEnter: (_, current, next, _) =>
            session.status == Admission.ready &&
                current.uri != next.uri &&
                session.allowNavigation?.call() == false
            ? const Block.stop()
            : const Allow(),
        redirect: (_, state) {
          final uri = state.uri;
          if (session.status == Admission.anonymous && uri.path != '/login') {
            return Uri(
              path: '/login',
              queryParameters: {'returnTo': uri.toString()},
            ).toString();
          }
          if (session.status == Admission.ready && uri.path == '/login') {
            return safeReturn(uri.queryParameters['returnTo']);
          }
          return null;
        },
        routes: [
          GoRoute(
            name: 'login',
            path: '/login',
            pageBuilder: (_, state) =>
                NoTransitionPage(key: state.pageKey, child: Shell(state.uri)),
          ),
          ShellRoute(
            pageBuilder: (_, state, child) => NoTransitionPage(
              key: state.pageKey,
              child: Shell(state.uri, child: child),
            ),
            routes: [
              for (final item in menu)
                GoRoute(
                  name: item.$1 == '/' ? 'overview' : item.$1.substring(1),
                  path: item.$1,
                  pageBuilder: (_, state) => NoTransitionPage(
                    key: state.pageKey,
                    child: AuthorizedPage(item, state.uri),
                  ),
                ),
            ],
          ),
          GoRoute(path: '/billing', redirect: (_, _) => '/'),
          GoRoute(
            path: '/organizations',
            redirect: (_, s) => Uri(
              path: '/tenants',
              queryParameters: s.uri.queryParameters['detail'] == null
                  ? null
                  : {'organization': s.uri.queryParameters['detail']!},
            ).toString(),
          ),
        ],

        errorBuilder: (context, state) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => context.goNamed('overview'),
              child: Text(
                session.t(
                  'Page not found · Home',
                  'Page introuvable · Accueil',
                ),
              ),
            ),
          ),
        ),
      ),
      dispose: (r) => r.dispose(),
    );
  }
}

class AuthorizedPage extends LView<AdminWorkspaceController> {
  const AuthorizedPage(this.item, this.uri, {super.key});
  final MenuItem item;
  final Uri uri;
  @override
  Widget buildView(BuildContext context, AdminWorkspaceController controller) {
    final workspace = controller;
    if (!workspace.current) return const SizedBox.shrink();
    if (!allowed(item, workspace.user)) {
      return Center(
        child: Text(workspace.session.t('Access denied', 'Accès refusé')),
      );
    }
    return Workspace(AdminLocation(uri, workspace.user));
  }
}

class Shell extends StatelessWidget {
  const Shell(this.uri, {super.key, this.child});
  final Uri uri;
  final Widget? child;
  @override
  Widget build(BuildContext context) {
    final s = context.levit.find<AdminSession>();
    final theme = Theme.of(context), c = theme.colorScheme;
    final navigation = Desk.navigation(MediaQuery.sizeOf(context));
    final rail = navigation == DeskNavigation.rail;
    final persistent = navigation != DeskNavigation.drawer;
    final t = s.t;
    return LWatch(() {
      final user = s.actor, status = s.status;
      final login = uri.path == '/login';
      Future<void> logout() async {
        final messenger = ScaffoldMessenger.of(context);
        final result = s.logout();
        context.goNamed('login');
        if (!await result && context.mounted) {
          messenger.showSnackBar(
            SnackBar(
              content: Text(
                t(
                  'Sign-out could not be confirmed',
                  'Déconnexion non confirmée',
                ),
              ),
            ),
          );
        }
      }

      final ready = status == Admission.ready && user != null && !login;
      final logo = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const EdayaBrandLogo(),
          Text('Admin', style: theme.textTheme.titleMedium),
        ],
      );
      void findPage() {
        if (ready && ModalRoute.of(context)?.isCurrent == true) {
          openPageFinder(context, s, user);
        }
      }

      Widget body;
      if (ready) {
        body = LScope(
          name: 'workspace',
          key: ObjectKey(user),
          configure: (scope) {
            scope.put<AdminWorkspaceController>(
              () => AdminWorkspaceController(s, user),
            );
          },
          // The nested Navigator blocks earlier siblings in its semantics
          // container. Keep the persistent sidebar and header accessible.
          child: Semantics(
            container: true,
            explicitChildNodes: true,
            child: child!,
          ),
        );
      } else if (status == Admission.anonymous && login) {
        body = Login(key: ValueKey(s.locale));
      } else if (status == Admission.error || status == Admission.restricted) {
        body = Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Desk.section),
            child: Column(
              spacing: Desk.related,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  status == Admission.restricted
                      ? t(
                          'Platform access required',
                          'Accès à la plateforme requis',
                        )
                      : t('Unable to verify access', 'Vérification impossible'),
                  style: theme.textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                TextButton(
                  onPressed: s.restore,
                  child: Text(t('Retry', 'Réessayer')),
                ),
                ApiSettings(s),
                TextButton(
                  onPressed: logout,
                  child: Text(t('Sign out', 'Déconnexion')),
                ),
              ],
            ),
          ),
        );
      } else {
        body = const Center(child: CircularProgressIndicator());
      }
      if (status == Admission.anonymous && login) {
        final showCampus =
            MediaQuery.sizeOf(context).width >= 920 &&
            MediaQuery.sizeOf(context).height >= 500;
        return Scaffold(
          backgroundColor: c.surface,
          body: Row(
            children: [
              if (showCampus) const Expanded(flex: 9, child: Campus()),
              Expanded(
                flex: 11,
                child: SafeArea(
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Desk.group,
                          vertical: Desk.inset,
                        ),
                        child: Row(
                          children: [
                            if (!showCampus)
                              Expanded(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: FittedBox(child: logo),
                                ),
                              )
                            else
                              const Spacer(),
                            if (!showCampus)
                              const SizedBox(width: Desk.related),
                            ...preferences(s),
                          ],
                        ),
                      ),
                      Expanded(child: body),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      }
      final compact = MediaQuery.sizeOf(context).width < 680;
      return CallbackShortcuts(
        bindings: {
          if (ready) ...{
            const SingleActivator(LogicalKeyboardKey.keyK, control: true):
                findPage,
            const SingleActivator(LogicalKeyboardKey.keyK, meta: true):
                findPage,
          },
        },
        child: Scaffold(
          drawer: ready && !persistent
              ? Drawer(child: AdminNavigation(s, user, uri.path, drawer: true))
              : null,
          body: Row(
            children: [
              if (ready && persistent)
                SizedBox(
                  width: rail ? Desk.rail : Desk.sidebar,
                  child: AdminNavigation(
                    s,
                    user,
                    uri.path,
                    drawer: false,
                    rail: rail,
                    findPage: findPage,
                    logout: logout,
                  ),
                ),
              Expanded(
                child: Column(
                  children: [
                    if (!ready || !persistent)
                      Material(
                        color: c.surface,
                        shape: Border(
                          bottom: BorderSide(color: c.outlineVariant),
                        ),
                        child: SafeArea(
                          bottom: false,
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: compact ? 6 : 24,
                              vertical: compact ? 6 : 10,
                            ),
                            child: Row(
                              children: [
                                if (ready) const DrawerButton(),
                                if (ready &&
                                    compact &&
                                    MediaQuery.sizeOf(context).width >= 362)
                                  const EdayaBrandLogo(
                                    variant: EdayaLogoVariant.symbol,
                                  ),
                                if (!ready)
                                  Expanded(
                                    child: Align(
                                      alignment: Alignment.centerLeft,
                                      child: FittedBox(child: logo),
                                    ),
                                  )
                                else
                                  Expanded(
                                    child: Align(
                                      alignment: Alignment.centerLeft,
                                      child: PageFinderButton(
                                        findPage,
                                        t('Find a page', 'Trouver une page'),
                                      ),
                                    ),
                                  ),
                                ...preferences(s),
                                if (ready) ...[
                                  if (!compact)
                                    Container(
                                      height: 24,
                                      width: 1,
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                      ),
                                      color: c.outlineVariant,
                                    ),
                                  IconButton(
                                    tooltip: t('Sign out', 'Déconnexion'),
                                    onPressed: logout,
                                    icon: const Icon(Icons.logout, size: 21),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    Expanded(child: body),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    });
  }
}

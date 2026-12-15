import 'package:edaya_shared/design.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:url_launcher/link.dart';
import '../session.dart';
import '../routing/routes.dart';
import '../features/login/login.dart';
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
    ThemeData theme(bool dark) {
      final base = dark ? AppTheme.dark : AppTheme.light;
      final colors = branded
          ? base.colorScheme
          : ColorScheme.fromSeed(
              seedColor: Colors.deepPurple,
              brightness: base.brightness,
            );
      return base.copyWith(
        colorScheme: colors,
        // Poppins lacks symbols such as ● in dynamic dialog titles.
        textTheme: base.textTheme.apply(
          fontFamilyFallback: const [EdayaTokens.bodyFont],
        ),
        scaffoldBackgroundColor: branded
            ? base.scaffoldBackgroundColor
            : colors.surfaceContainerLow,
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: colors.surface,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          enabledBorder: OutlineInputBorder(
            borderSide: BorderSide(color: colors.outline),
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    }

    return MaterialApp.router(
      title: 'EDaya Admin',
      debugShowCheckedModeBanner: false,
      locale: Locale(s.locale),
      supportedLocales: const [Locale('fr'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: theme(false),
      darkTheme: theme(true),
      themeMode: ThemeMode.values.byName(s.mode),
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
    final wide = MediaQuery.sizeOf(context).width >= 1024;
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
      Widget nav(BuildContext ctx) => Material(
        color: c.surface,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 16),
            children: [
              Center(child: logo),
              const SizedBox(height: 18),
              for (final (index, i) in menu.indexed)
                if (user != null && allowed(i, user)) ...[
                  if (index == 0 ||
                      index >= 5 &&
                          index < 8 &&
                          !menu.sublist(5, index).any((m) => allowed(m, user)))
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 18, 16, 8),
                      child: Text(
                        (index == 0
                                ? t('Workspace', 'Espace de travail')
                                : t('Operations', 'Opérations'))
                            .toUpperCase(),
                        style: theme.textTheme.labelSmall?.copyWith(
                          letterSpacing: 1.4,
                          color: c.onSurfaceVariant,
                        ),
                      ),
                    ),
                  if (index == 8) const Divider(height: 36),
                  Link(
                    uri: Uri.parse(i.$1),
                    builder: (context, follow) => ListTile(
                      key: ValueKey(i.$1),
                      selected: uri.path == i.$1,
                      selectedTileColor: c.primary,
                      selectedColor: c.onPrimary,
                      leading: Icon(i.$4),
                      title: Text(t(i.$2, i.$3)),
                      onTap: () {
                        if (!wide) Navigator.of(ctx).pop();
                        context.go(i.$1);
                      },
                    ),
                  ),
                ],
            ],
          ),
        ),
      );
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
          child: Column(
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
        );
      } else {
        body = const Center(child: CircularProgressIndicator());
      }
      return Scaffold(
        drawer: ready && !wide ? Drawer(child: Builder(builder: nav)) : null,
        body: Row(
          children: [
            if (ready && wide) SizedBox(width: 258, child: nav(context)),
            Expanded(
              child: Column(
                children: [
                  Material(
                    color: c.surface,
                    child: SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            if (ready && !wide) const DrawerButton(),
                            if (!ready) Flexible(child: FittedBox(child: logo)),
                            if (ready && wide)
                              Expanded(
                                child: Text(
                                  user.email,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelLarge,
                                ),
                              )
                            else
                              const Spacer(),
                            ...preferences(s),
                            if (ready)
                              IconButton(
                                tooltip: t('Sign out', 'Déconnexion'),
                                onPressed: logout,
                                icon: const Icon(Icons.logout),
                              ),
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
      );
    });
  }
}

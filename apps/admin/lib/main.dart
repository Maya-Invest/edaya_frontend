import 'package:flutter/services.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_shared/design.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'session.dart';
import 'stub.dart' if (dart.library.js_interop) 'browser.dart' as browser;

part 'login.dart';
part 'widgets.dart';
part 'workspace.dart';
part 'directory.dart';
part 'settings.dart';
part 'operations.dart';
part 'overview.dart';
part 'integrations.dart';
part 'labels.dart';

void main() {
  LevitFlutter.ensureInitialized();
  usePathUrlStrategy();
  WidgetsFlutterBinding.ensureInitialized().ensureSemantics();
  GoRouter.optionURLReflectsImperativeAPIs = true;
  runApp(
    LScope(
      name: 'admin',
      configure: (scope) {
        final session = scope.put<AdminSession>(
          () => AdminSession(
            AuthClient(
              baseUrl: targets[target]!,
              client: createEdayaHttpClient(),
            ),
          ),
        );
        browser.language(session.locale);
        unawaited(session.restore());
      },
      child: const AdminApp(),
    ),
  );
}

typedef MenuItem = (String, String, String, IconData, List<String>);
const menu = <MenuItem>[
  ('/', 'Overview', 'Vue d’ensemble', Icons.dashboard_outlined, []),
  (
    '/tenants',
    'Schools & Organizations',
    'Écoles et organisations',
    Icons.domain_outlined,
    ['SCHOOL_READ', 'ORGANIZATION_READ', 'INVITATION_READ'],
  ),
  ('/users', 'Operators', 'Opérateurs', Icons.people_outline, ['USER_READ']),
  (
    '/integrations',
    'Integrations',
    'Intégrations',
    Icons.key_outlined,
    ['S2S_CLIENT_READ'],
  ),
  (
    '/settings',
    'Settings',
    'Paramètres',
    Icons.settings_outlined,
    ['SETTINGS_READ'],
  ),
  ('/support', 'Support', 'Assistance', Icons.support_agent, ['SUPPORT_READ']),
  (
    '/operations',
    'School Activities',
    'Activités des écoles',
    Icons.monitor_heart_outlined,
    ['NOTIFICATION_LOG_READ', 'OPERATIONS_READ', 'ACCOUNT_READ'],
  ),
  (
    '/activity',
    'Admin Activity',
    'Activité administrative',
    Icons.history,
    ['AUDIT_READ'],
  ),
  ('/account', 'My account', 'Mon compte', Icons.account_circle_outlined, []),
];
bool allowed(MenuItem item, Operator user) =>
    item.$5.isEmpty || item.$5.any(user.can);

class AdminApp extends StatefulWidget {
  const AdminApp({super.key, this.initialLocation});
  final String? initialLocation;
  @override
  State<AdminApp> createState() => _AppState();
}

class _AppState extends State<AdminApp> {
  late final router = GoRouter(
    initialLocation: widget.initialLocation,
    routes: [
      for (final path in ['/login', ...menu.map((i) => i.$1)])
        GoRoute(
          path: path,
          pageBuilder: (context, state) =>
              NoTransitionPage(key: state.pageKey, child: Shell(state.uri)),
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
          onPressed: () => context.go('/'),
          child: const Text('EDaya Admin'),
        ),
      ),
    ),
  );
  @override
  void dispose() {
    router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.levit.find<AdminSession>();
    return LWatch(() {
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
    });
  }
}

class Shell extends StatelessWidget {
  const Shell(this.uri, {super.key});
  final Uri uri;
  @override
  Widget build(BuildContext context) {
    final s = context.levit.find<AdminSession>();
    final theme = Theme.of(context), c = theme.colorScheme;
    final wide = MediaQuery.sizeOf(context).width >= 1024;
    final t = s.t;
    return LWatch(() {
      final user = s.actor, status = s.status;
      final login = uri.path == '/login';
      if ((status == Admission.anonymous && !login) ||
          (status == Admission.ready && login)) {
        final destination = login
            ? safeReturn(uri.queryParameters['returnTo'])
            : Uri(
                path: '/login',
                queryParameters: {'returnTo': uri.toString()},
              ).toString();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted &&
              s.status == status &&
              GoRouterState.of(context).uri == uri) {
            context.go(destination);
          }
        });
      }
      Future<void> logout() async {
        final messenger = ScaffoldMessenger.of(context);
        context.go('/login');
        if (!await s.logout() && context.mounted) {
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
                  ListTile(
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
                ],
            ],
          ),
        ),
      );
      Widget body;
      if (ready) {
        final item = menu.firstWhere((m) => m.$1 == uri.path);
        body = allowed(item, user)
            ? Workspace(
                key: ValueKey((user, uri.path)),
                uri: uri,
                user: user,
                session: s,
              )
            : Center(child: Text(t('Access denied', 'Accès refusé')));
      } else if (status == Admission.anonymous && login) {
        body = Login(s);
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

List<Widget> preferences(AdminSession s) {
  final t = s.t;
  Widget picker(
    String key,
    String title,
    Widget icon,
    String value,
    Map<String, String> choices,
  ) => PopupMenuButton<String>(
    tooltip: title,
    icon: icon,
    initialValue: value,
    onSelected: (v) => s.select(key, v),
    itemBuilder: (_) => [
      for (final e in choices.entries)
        CheckedPopupMenuItem(
          value: e.key,
          checked: value == e.key,
          child: Text(e.value),
        ),
    ],
  );
  return [
    picker(
      'locale',
      t('Language', 'Langue'),
      Text(s.locale.toUpperCase()),
      s.locale,
      {'fr': 'Français', 'en': 'English'},
    ),
    picker(
      'palette',
      t('Theme', 'Thème'),
      const Icon(Icons.palette_outlined),
      s.palette,
      {'edaya': 'EDaya', 'default': t('Default', 'Par défaut')},
    ),
    picker(
      'theme',
      t('Color mode', 'Mode de couleur'),
      Icon(
        s.mode == 'dark'
            ? Icons.dark_mode_outlined
            : s.mode == 'light'
            ? Icons.light_mode_outlined
            : Icons.brightness_auto_outlined,
      ),
      s.mode,
      {
        'system': t('System', 'Système'),
        'light': t('Light', 'Clair'),
        'dark': t('Dark', 'Sombre'),
      },
    ),
  ];
}

class ApiSettings extends StatelessWidget {
  const ApiSettings(this.s, {super.key});
  final AdminSession s;
  @override
  Widget build(BuildContext context) {
    if (production) return const SizedBox.shrink();
    final t = s.t;
    return TextButton.icon(
      icon: const Icon(Icons.dns_outlined),
      label: Text(t('API settings', 'Paramètres API')),
      onPressed: () {
        String selected = target;
        String? error;
        showLevitDialog<void>(
          context: context,
          builder: (ctx) => StatefulBuilder(
            builder: (ctx, update) => AlertDialog(
              title: Text(t('API server', 'Serveur API')),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  choice(t('Server', 'Serveur'), selected, {
                    for (final e in targets.entries) e.key: e.value,
                  }, (v) => update(() => selected = v)),
                  if (error != null) Text(error!),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(t('Cancel', 'Annuler')),
                ),
                FilledButton(
                  onPressed: () {
                    try {
                      browser.writePreference(
                        targetKey,
                        selected == 'configured' ? null : selected,
                      );
                    } catch (_) {
                      update(
                        () => error = t(
                          'Could not save your choice',
                          'Impossible d’enregistrer votre choix',
                        ),
                      );
                      return;
                    }
                    s.auth.clearCredentials();
                    browser.reload();
                  },
                  child: Text(t('Switch API', 'Changer d’API')),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

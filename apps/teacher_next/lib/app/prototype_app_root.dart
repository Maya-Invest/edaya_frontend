import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../design/theme.dart';
import '../di/prototype_module.dart';

/// Root widget: app-lifetime [LScope] + MaterialApp.router.
class PrototypeAppRoot extends StatelessWidget {
  const PrototypeAppRoot({super.key, this.demo});

  final DemoStore? demo;

  @override
  Widget build(BuildContext context) {
    final mode = DemoAccess.of(context);
    return LScope(
      lifecycle: mode?.lifecycle,
      error: mode?.buildFailure,
      name: 'teacher',
      configure: (scope) => registerPrototypeDependencies(scope, demo: demo),
      child: const _PrototypeMaterialApp(),
    );
  }
}

class _PrototypeMaterialApp extends StatelessWidget {
  const _PrototypeMaterialApp();

  static const _localizationDelegates = [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ];

  @override
  Widget build(BuildContext context) {
    final settings = context.levit.find<AppSettingsController>();
    return LWatch(() {
      settings.theme.value;
      settings.language.value;
      settings.timezone.value;
      settings.dateFormat.value;
      settings.timeFormat.value;
      final ready = context.levit.find<AppBootstrapController>().isReady.value;
      return MaterialApp.router(
        title: systemL10n().appTitleTeacher,
        theme: PrototypeTheme.light,
        darkTheme: PrototypeTheme.dark,
        themeMode: settings.themeMode,
        locale: settings.locale,
        localeResolutionCallback: settings.resolveLocale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: _localizationDelegates,
        routerConfig: context.levit.find<GoRouter>(),
        debugShowCheckedModeBanner: false,
        builder: (context, child) {
          if (!ready) {
            return const EdayaStartupScreen();
          }
          return DemoFrame(child: child ?? const SizedBox.shrink());
        },
      );
    });
  }
}

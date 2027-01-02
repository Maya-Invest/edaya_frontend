import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../core/browser.dart' as browser;
import '../core/scope.dart';
import 'router.dart';

/// The application below its service scope.
class StaffApp extends StatefulWidget {
  const StaffApp({super.key, this.initialLocation});

  final String? initialLocation;

  @override
  State<StaffApp> createState() => _StaffAppState();
}

class _StaffAppState extends State<StaffApp> with LevitStateMixin {
  GoRouter? _router;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_router != null) return;
    final drafts = context.drafts;
    browser.guardUnload(drafts.shouldWarnOnUnload);
    _router = own(
      buildRouter(
        session: context.session,
        nav: context.nav,
        drafts: drafts,
        admission: lxValueListenable(context.session.admission),
        initialLocation: widget.initialLocation,
      ),
      dispose: (router) => router?.dispose(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final preferences = context.preferences;
    return LWatch(() {
      final code = preferences.locale;
      return MaterialApp.router(
        title: 'EDAYA',
        debugShowCheckedModeBanner: false,
        theme: edayaTheme(Brightness.light, fonts: 'edaya_shared'),
        darkTheme: edayaTheme(Brightness.dark, fonts: 'edaya_shared'),
        themeMode: preferences.themeMode,
        locale: Locale(code),
        supportedLocales: const [Locale('fr'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: _router,
        builder: (context, child) => Lang(code: code, child: child!),
      );
    });
  }
}

import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../core/browser.dart' as browser;
import '../core/scope.dart';
import 'router.dart';

/// The application below its service scope.
class AdminApp extends StatefulWidget {
  const AdminApp({super.key, this.initialLocation, this.banner});

  final String? initialLocation;

  /// Labels builds that do not talk to a real server.
  final String? banner;

  @override
  State<AdminApp> createState() => _AdminAppState();
}

class _AdminAppState extends State<AdminApp> with LevitStateMixin {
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
        title: 'EDAYA Admin',
        debugShowCheckedModeBanner: false,
        theme: edayaTheme(Brightness.light),
        darkTheme: edayaTheme(Brightness.dark),
        themeMode: preferences.themeMode,
        locale: Locale(code),
        supportedLocales: const [Locale('fr'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: _router,
        builder: (context, child) {
          final page = Lang(code: code, child: child!);
          if (widget.banner == null) return page;
          // Hangs from the frame, where no page puts a control.
          return Stack(
            children: [
              page,
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(10, 2, 10, 3),
                      decoration: const BoxDecoration(
                        color: Ed.amber,
                        borderRadius: BorderRadius.vertical(bottom: Radius.circular(6)),
                      ),
                      child: Text(
                        widget.banner!,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: .8,
                          height: 1.2,
                          color: Color(0xFF0F172A),
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      );
    });
  }
}

import 'dart:async';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_shared/passwordless.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:syncfusion_localizations/syncfusion_localizations.dart';
import 'package:edaya_staff/services/settings_controller.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/rust_api.dart';
import 'package:edaya_staff/app_shell/admission_gate.dart';

void configureStaff(
  LevitScope scope, {
  AuthClient Function()? createAuth,
  String? initialLocation,
}) {
  scope.put<SettingsController>(SettingsController.new);
  final session = scope.put<StaffSession>(
    () => StaffSession(
      createAuth?.call() ??
          AuthClient(
            baseUrl: rustOrigin(apiUrl),
            client: createEdayaHttpClient(),
          ),
    ),
  );
  scope.put<StaffRouter>(
    () => StaffRouter(session, const AdmissionGate(), initialLocation),
  );
  unawaited(session.restore());
}

class StaffApp extends LView<SettingsController> {
  const StaffApp({super.key});

  @override
  Widget buildView(BuildContext context, SettingsController controller) {
    return MaterialApp.router(
      title: 'EDAYA Staff',
      debugShowCheckedModeBanner: false,
      locale: Locale(controller.language),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        ...AppLocalizations.localizationsDelegates,
        SfGlobalLocalizations.delegate,
      ],
      theme: edayaWebTheme(dark: false),
      darkTheme: edayaWebTheme(dark: true),
      themeMode: ThemeMode.values.byName(controller.appearance),
      themeAnimationDuration: Desk.quick,
      routerConfig: context.levit.find<StaffRouter>().router,
    );
  }
}

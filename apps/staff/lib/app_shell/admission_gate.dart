import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/features/invite/invite_page.dart';
import 'package:edaya_staff/features/account_security/account_security_page.dart';
import 'package:edaya_staff/features/demo_login/demo_login_page.dart';
import 'package:edaya_staff/features/design_specimens/design_specimens_page.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_shared/design.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/widgets/preferences.dart';
import 'package:edaya_staff/services/rust_api.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:edaya_staff/app_shell/app_shell_page.dart';
import 'package:edaya_staff/features/login/login_page.dart';
import 'package:edaya_staff/features/support/support_page.dart';
import 'package:edaya_staff/features/onboarding/onboarding_page.dart';

class AdmissionGate extends LView<StaffSession> {
  const AdmissionGate({super.key});
  @override
  Widget buildView(BuildContext context, StaffSession controller) {
    final session = controller;
    final state = session.admission.value;
    final router = context.levit.find<StaffRouter>();
    final work = session.work;
    final setup = session.setup;
    return LWatch.value(router.admissionRoute, (entry) {
      if (entry.design case final uri?) return DesignSpecimensPage(uri);
      if (entry.invite case final uri?) return InvitePage(uri);
      if (entry.support &&
          state != Admission.loading &&
          state != Admission.logoutFailed) {
        return const SupportPage();
      }
      if (entry.security) return const AccountSecurityPage();
      if (state == Admission.onboarding) {
        return OnboardingPage(key: ObjectKey(setup));
      }
      if (state == Admission.anonymous) {
        if (entry.demo) return const DemoLoginPage();
        return const LoginPage();
      }
      if (state == Admission.ready && work != null) {
        return AppShellPage(work);
      }
      final failedLogout = state == Admission.logoutFailed;
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: state == Admission.loading
                ? const CircularProgressIndicator()
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 16,
                      children: [
                        const EdayaBrandLogo(width: 144),
                        Text(switch (state) {
                          Admission.restricted => context.t(
                            'Aucun accès au personnel de cet établissement.',
                            'No staff access for this school.',
                          ),
                          Admission.logoutFailed => context.t(
                            'Déconnexion non confirmée.',
                            'Sign-out is unconfirmed.',
                          ),
                          _ => context.t(
                            'Espace indisponible.',
                            'Workspace unavailable.',
                          ),
                        }),
                        FilledButton(
                          onPressed: session.retry,
                          child: Text(context.t('Réessayer', 'Retry')),
                        ),
                        if (state == Admission.error &&
                            staffApi.targets.length > 1)
                          const StaffApiSettings(),
                        if (!failedLogout)
                          TextButton(
                            onPressed: session.logout,
                            child: Text(
                              context.t('Se déconnecter', 'Sign out'),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ),
      );
    });
  }
}

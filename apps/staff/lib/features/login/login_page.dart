import 'package:edaya_shared/web_api_settings.dart';
import 'package:edaya_staff/services/preferences.dart';
import 'package:edaya_staff/services/rust_api.dart';
import 'package:edaya_staff/services/settings_controller.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/features/demo_login/demo_login_controller.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_shared/passwordless.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:edaya_shared/design.dart';
import 'package:edaya_web_design/campus.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:edaya_staff/common/widgets/preferences.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/features/login/login_controller.dart';

class LoginPage extends LScopedView<StaffLoginController> {
  const LoginPage({super.key});
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<StaffLoginController>(
      () => StaffLoginController(
        scope.find<StaffSession>(),
        router: scope.find<StaffRouter>(),
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, StaffLoginController controller) {
    final t = context.t;
    final signup = controller.signup;
    final enabled = controller.canNavigate;
    return StaffLoginFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const LoginConnectionNotice(),
          PasswordlessLoginForm(
            controller: controller,
            keyboardSubmit: true,
            entryTitle: signup
                ? t('Créer un compte', 'Create an account')
                : null,
            subtitle: signup
                ? t(
                    'Inscrivez-vous pour configurer votre école.',
                    'Register to set up your school.',
                  )
                : t(
                    'Accédez à votre espace établissement.',
                    'Access your school workspace.',
                  ),
          ),
          WebApiSettings(
            enabled: !controller.isBusy.value,
            api: staffApi,
            translate: (en, fr) => t(fr, en),
            apply: switchStaffApi,
          ),
          if (controller.entering) ...[
            if (controller.canSwitch)
              TextButton(
                onPressed: enabled ? controller.togglePanel : null,
                child: Text(
                  signup
                      ? t('Se connecter', 'Sign in')
                      : t('Créer un compte', 'Create an account'),
                ),
              ),
            const SizedBox(height: Desk.inset),
            const Divider(height: 1),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: enabled ? controller.openSupport : null,
                  icon: const Icon(Icons.help_outline, size: Desk.icon),
                  label: Text(t('Assistance', 'Support')),
                ),
                if (demoLoginEnabled)
                  TextButton(
                    onPressed: enabled ? controller.openDemo : null,
                    child: Text(t('Compte démo', 'Try a demo account')),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class LoginConnectionNotice extends LView<StaffLoginController> {
  const LoginConnectionNotice({super.key});
  @override
  Widget buildView(BuildContext context, StaffLoginController controller) {
    final t = context.t;
    final message = controller.invalidLink
        ? t(
            'Lien de vérification invalide. Demandez un nouveau code.',
            'Invalid verification link. Request a new code.',
          )
        : switch (controller.portal) {
            'teacher' => t(
              'Utilisez votre adresse habituelle dans l’application Enseignant.',
              'Use your usual email in the Teacher app.',
            ),
            'guardian' => t(
              'Utilisez votre adresse habituelle dans l’application Parent.',
              'Use your usual email in the Guardian app.',
            ),
            'student' => t(
              'Connectez-vous à votre espace élève.',
              'Sign in to the student portal.',
            ),
            _ => null,
          };
    if (message == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: Desk.group),
      child: Semantics(
        liveRegion: true,
        child: Text(
          message,
          style: context.type.bodyMedium!.copyWith(
            color: controller.invalidLink
                ? context.colors.error
                : context.colors.primary,
          ),
        ),
      ),
    );
  }
}

/// Use the same Admin campus art, breakpoints and account controls throughout entry.
class StaffLoginFrame extends LView<SettingsController> {
  const StaffLoginFrame({super.key, required this.child});
  final Widget child;
  @override
  Widget buildView(BuildContext context, SettingsController controller) {
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 920 && size.height >= 500;
    return Scaffold(
      body: Row(
        children: [
          if (wide)
            Expanded(
              flex: 9,
              child: Campus(label: context.t('Personnel', 'Staff')),
            ),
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
                        if (!wide)
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: FittedBox(
                                child: EdayaBrandLogo(
                                  width: 144,
                                  white:
                                      Theme.of(context).brightness ==
                                      Brightness.dark,
                                ),
                              ),
                            ),
                          )
                        else
                          const Spacer(),
                        const Preferences(),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.all(context.inset),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 420),
                          child: Theme(
                            data: Theme.of(context).copyWith(
                              inputDecorationTheme: Theme.of(
                                context,
                              ).inputDecorationTheme.copyWith(isDense: false),
                            ),
                            child: child,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

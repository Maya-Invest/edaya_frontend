import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_shared/edaya_shared.dart' hide LoginPage;
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../config/api_config.dart';
import '../../design/spacing.dart';
import '../../di/prototype_module.dart';

class LoginPage extends LScopedView<LoginController> {
  const LoginPage({super.key});

  @override
  void onConfigureScope(LevitScope scope) {
    final pending = scope.find<PendingInvitationStore>();
    scope.put<LoginController>(
      () => LoginController(
        authClient: scope.find<AuthClient>(),
        session: scope.find<AppSessionController>(),
        defaultEmail: ApiConfig.devTeacherEmail,
        clearInvitation: pending.clear,
        resumeInvitationAfterSignIn: () {
          if (!pending.resumeAfterLogin ||
              pending.review == null ||
              pending.routePath == null) {
            return false;
          }
          pending.review!['action'] = 'accept';
          scope.find<GoRouter>().go(pending.routePath!);
          return true;
        },
        onSignInSuccess: () => initializeTeacherAuthenticatedContext(scope),
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, LoginController controller) {
    return _LoginChrome(
      child: PasswordlessLoginForm(
        controller: controller,
        teacherQuickLogin: !context.levit
            .find<PendingInvitationStore>()
            .resumeAfterLogin,
        showApiSwitcher: true,
      ),
    );
  }
}

class _LoginChrome extends StatelessWidget {
  const _LoginChrome({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = MobileColors.of(context);
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      backgroundColor: colors.frame,
      appBar: buildLoginLanguageAppBar(context),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!typing) ...[
            const Center(
              child: EdayaBrandLogo(
                variant: EdayaLogoVariant.vertical,
                width: 104,
                white: true,
              ),
            ),
            Text(
              context.tr.teacherSpace,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: colors.onFrameMuted),
            ),
          ],
          const SizedBox(height: PrototypeSpacing.md),
          Expanded(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(MobileCorner.sheet),
              ),
              child: Material(
                color: Theme.of(context).scaffoldBackgroundColor,
                child: SafeArea(
                  top: false,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            child,
                            const SizedBox(height: PrototypeSpacing.xs),
                            const DemoButton(),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

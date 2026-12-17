import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_shared/edaya_shared.dart' hide LoginPage, PersonAvatar;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../config/api_config.dart';
import '../../design/components/components.dart';
import '../../design/spacing.dart';
import '../../di/prototype_module.dart';
import '../../live/runtime.dart';
import '../../mock/mock_store.dart';

class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  @override
  Widget build(BuildContext context) {
    if (prototypeIsLive(context)) {
      return const _LiveLoginPage();
    }
    return const _MockLoginPage();
  }
}

class _MockLoginPage extends StatefulWidget {
  const _MockLoginPage();

  @override
  State<_MockLoginPage> createState() => _MockLoginPageState();
}

class _MockLoginPageDraft {
  var codeSent = false;
}

class _MockLoginPageState
    extends ScopedEditorState<_MockLoginPage, _MockLoginPageDraft> {
  @override
  bool get boundToSelection => false;
  @override
  _MockLoginPageDraft createDraft() => _MockLoginPageDraft();

  @override
  Widget buildEditor(BuildContext context) {
    final store = context.levit.find<MockStore>();

    return _LoginChrome(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            draft.codeSent
                ? context.tr.verifyContactTitle
                : context.tr.signInTitle,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: PrototypeSpacing.sm),
          Text(
            draft.codeSent
                ? context.tr.teacherMockVerifyHint
                : context.tr.teacherMockSignInHint,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: PrototypeSpacing.md),
          if (!draft.codeSent) ...[
            TextField(
              decoration: InputDecoration(
                labelText: context.tr.emailLabel,
                border: const OutlineInputBorder(),
              ),
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: PrototypeSpacing.lg),
            FilledButton(
              onPressed: () => editor.edit((draft) => draft.codeSent = true),
              child: Text(context.tr.sendCodeButton),
            ),
          ] else ...[
            TextField(
              decoration: InputDecoration(
                labelText: context.tr.otpLabel,
                border: const OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: PrototypeSpacing.lg),
            FilledButton(
              onPressed: () {
                store.signIn();
                context.go('/home');
              },
              child: Text(context.tr.verifyCodeButton),
            ),
          ],
        ],
      ),
    );
  }
}

class _LiveLoginPage extends LScopedView<LoginController> {
  const _LiveLoginPage();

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
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: buildLoginLanguageAppBar(context),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(PrototypeSpacing.screenPadding),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const EdayaBrandLogo(
                    variant: EdayaLogoVariant.vertical,
                    width: 160,
                  ),
                  const SizedBox(height: PrototypeSpacing.sm),
                  Text(
                    context.tr.teacherSpace,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: PrototypeSpacing.xl),
                  SurfaceCard(child: child),
                  const DemoButton(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_shared/edaya_shared.dart' hide LoginPage;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../design/components/components.dart';
import '../../design/spacing.dart';
import '../../live/runtime.dart';
import '../../mock/mock_store.dart';

/// guardian login. Real auth via shared [LoginController];
/// mock harnesses sign in through [MockStore].
class LoginPage extends StatelessWidget {
  const LoginPage({
    super.key,
    required this.defaultEmail,
    required this.onSignInSuccess,
    this.mockStore,
  });

  final String defaultEmail;
  final Future<void> Function() onSignInSuccess;
  final MockStore? mockStore;

  @override
  Widget build(BuildContext context) {
    if (prototypeIsLive(context)) {
      return _LiveLoginPage(
        defaultEmail: defaultEmail,
        onSignInSuccess: onSignInSuccess,
      );
    }
    return _MockLoginPage(defaultEmail: defaultEmail);
  }
}

class _LiveLoginPage extends LScopedView<LoginController> {
  const _LiveLoginPage({
    required this.defaultEmail,
    required this.onSignInSuccess,
  });

  final String defaultEmail;
  final Future<void> Function() onSignInSuccess;

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<LoginController>(
      () => LoginController(
        authClient: scope.find<AuthClient>(),
        session: scope.find<AppSessionController>(),
        clearInvitation: scope.find<PendingInvitationStore>().clear,
        defaultEmail: defaultEmail,
        onSignInSuccess: onSignInSuccess,
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, LoginController controller) {
    return _LoginChrome(
      child: PasswordlessLoginForm(
        controller: controller,
        social: SocialMethods(
          application: 'guardian',
          invitation: context.levit.find<PendingInvitationStore>(),
          auth: context.levit.find<AuthClient>(),
          login: controller,
        ),
        showApiSwitcher: true,
      ),
    );
  }
}

class _MockLoginPage extends StatelessWidget {
  const _MockLoginPage({required this.defaultEmail});

  final String defaultEmail;

  @override
  Widget build(BuildContext context) {
    return _LoginChrome(
      child: _MockLogin(
        defaultEmail: defaultEmail,
        mockStore: context.levit.find<MockStore>(),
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
              context.tr.guardianSpace,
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

class _MockLogin extends StatefulWidget {
  const _MockLogin({required this.defaultEmail, required this.mockStore});

  final String defaultEmail;
  final MockStore mockStore;

  @override
  State<_MockLogin> createState() => _MockLoginState();
}

class _MockLoginDraft {
  var codeSent = false;
}

class _MockLoginState extends ScopedEditorState<_MockLogin, _MockLoginDraft> {
  @override
  bool get boundToSelection => false;
  @override
  _MockLoginDraft createDraft() => _MockLoginDraft();

  @override
  Widget buildEditor(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          draft.codeSent ? context.tr.verifyEmailTitle : context.tr.signInTitle,
          style: Theme.of(context).textTheme.headlineSmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: PrototypeSpacing.xs),
        Text(
          draft.codeSent
              ? context.tr.enterTheCodeSentTo(widget.defaultEmail)
              : context.tr.seeYourChildrenSSchoolInformation,
          style: Theme.of(context).textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: PrototypeSpacing.xl),
        if (!draft.codeSent) ...[
          TextFormField(
            initialValue: widget.defaultEmail,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              labelText: context.tr.emailLabel,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: PrototypeSpacing.xl),
          FilledButton(
            onPressed: () => editor.edit((draft) => draft.codeSent = true),
            child: Text(context.tr.sendCodeButton),
          ),
        ] else ...[
          TextField(
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: context.tr.code,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: PrototypeSpacing.xl),
          FilledButton(
            onPressed: () {
              widget.mockStore.signIn();
              context.go('/home');
            },
            child: Text(context.tr.verifyCode),
          ),
        ],
      ],
    );
  }
}

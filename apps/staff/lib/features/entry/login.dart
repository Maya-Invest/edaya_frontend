import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/rust_api.dart';
import '../../core/scope.dart';
import 'entry_frame.dart';
import 'sign_in_controller.dart';
import 'sign_in_form.dart';

/// Ready-made people of the demo school. They exist only on a server running
/// on this computer, and signing in as one still needs its code.
bool get demoLogin {
  final uri = Uri.tryParse(apiUrl);
  return kDebugMode &&
      uri != null &&
      uri.scheme == 'http' &&
      const {'127.0.0.1', 'localhost'}.contains(uri.host);
}

const _people = [
  ('Aminata Koné', 'a.kone', ('Owner', 'Propriétaire')),
  ('Jean-Baptiste Aka', 'j.aka', ('Principal', 'Directeur')),
  ('Mme Assi', 'f.assi', ('Deputy principal', 'Directrice adjointe')),
  ('Mme Zongo', 'm.zongo', ('Student supervisor', 'Éducatrice')),
];

class LoginPage extends StatelessWidget {
  const LoginPage({super.key, this.demo = false});
  final bool demo;

  @override
  Widget build(BuildContext context) => EntryFrame(
    child: LScopedView<SignIn>.put(
      () => SignIn(
        context.session.auth,
        context.preferences,
        onSignedIn: (user) async {
          final session = context.session;
          if (user != null) await session.completeSignIn(user);
          await session.restore();
        },
      ),
      builder: (context, signIn) {
        final query = context.nav.location.queryParameters;
        final signup = signIn.publicSignup && query['panel'] == 'signup';
        final portal = switch (query['portal']) {
          'teacher' => context.t(
            'Sign in with your usual contact in the EDAYA Prof app.',
            'Connectez-vous avec votre contact habituel dans l’application EDAYA Prof.',
          ),
          'guardian' => context.t(
            'Sign in with your usual contact in the EDAYA family app.',
            'Connectez-vous avec votre contact habituel dans l’application EDAYA des familles.',
          ),
          'student' => context.t(
            'Sign in to the student space.',
            'Connectez-vous à l’espace élève.',
          ),
          _ when query['error'] == 'INVALID_TOKEN' => context.t(
            'That link no longer works. Ask for a new code below.',
            'Ce lien ne fonctionne plus. Demandez un nouveau code ci-dessous.',
          ),
          _ => null,
        };
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (portal != null) ...[Notice(portal, live: true), const SizedBox(height: Gap.xl)],
            SignInForm(
              signIn,
              title: signup
                  ? context.t('Create your account', 'Créez votre compte')
                  : context.t('Sign in to your school', 'Connexion à votre école'),
              detail: signup
                  ? context.t(
                      'We send you a code, then you set up your school.',
                      'Nous vous envoyons un code, puis vous configurez votre école.',
                    )
                  : context.t(
                      'Enter the contact your school knows. We send you a code.',
                      'Saisissez le contact connu de votre école. Nous vous envoyons un code.',
                    ),
              after: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (demo && demoLogin) ...[
                    SectionTitle(context.t('Demo school', 'École de démonstration')),
                    for (final (name, address, role) in _people)
                      InkWell(
                        borderRadius: BorderRadius.circular(Corner.control),
                        onTap: () {
                          signIn.channel = 'email';
                          signIn.contact.text = '$address@ecole-ci.edaya.dev';
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(Gap.sm),
                          child: Row(
                            children: [
                              Avatar(label: name),
                              const SizedBox(width: Gap.md),
                              Expanded(child: TwoLine(name, context.t(role.$1, role.$2))),
                            ],
                          ),
                        ),
                      ),
                  ],
                  Wrap(
                    children: [
                      if (signIn.publicSignup)
                        TextButton(
                          onPressed: () => context.nav.set({'panel': signup ? null : 'signup'}),
                          child: Text(
                            signup
                                ? context.t('I have an account', 'J’ai déjà un compte')
                                : context.t('Create an account', 'Créer un compte'),
                          ),
                        ),
                      TextButton(
                        onPressed: () => context.nav.open('/support'),
                        child: Text(context.t('Get help', 'Obtenir de l’aide')),
                      ),
                      if (demoLogin && !demo)
                        TextButton(
                          onPressed: () =>
                              context.nav.open('/login/demo', {'returnTo': query['returnTo']}),
                          child: Text(context.t('Demo school', 'École de démonstration')),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );
}

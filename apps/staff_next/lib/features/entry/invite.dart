import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/scope.dart';
import 'entry_frame.dart';
import 'invite_controller.dart';
import 'problem.dart';
import 'sign_in_controller.dart';
import 'sign_in_form.dart';

/// An invitation to join, own or create a school.
class InvitePage extends StatelessWidget {
  const InvitePage(this.address, {super.key});
  final Uri address;

  @override
  Widget build(BuildContext context) => EntryFrame(
    child: LScopedView<InviteController>.put(
      () => InviteController(
        InviteAddress(address),
        context.session,
        context.preferences,
        (path) => context.nav.go(path),
      ),
      args: [InviteAddress(address)],
      builder: (context, invite) => invite.signIn
          ? LScopedView<SignIn>.put(
              invite.createLogin,
              builder: (context, signIn) => SignInForm(
                signIn,
                title: context.t('Sign in to accept', 'Connectez-vous pour accepter'),
                detail: context.t(
                  'Use ${invite.contact ?? 'the contact you were invited with'}. You then come back here.',
                  'Utilisez ${invite.contact ?? 'le contact invité'}. Vous reviendrez ensuite ici.',
                ),
              ),
            )
          : _Invitation(invite),
    ),
  );
}

class _Invitation extends StatelessWidget {
  const _Invitation(this.c);
  final InviteController c;

  String _error(BuildContext context, InviteError error) => switch (error) {
    InviteError.invalid => context.t(
      'This link is wrong or has expired. Ask your school for a new one.',
      'Ce lien est incorrect ou expiré. Demandez-en un nouveau à votre école.',
    ),
    InviteError.retry => context.t(
      'The server cannot be reached. Try again in a moment.',
      'Le serveur est injoignable. Réessayez dans un instant.',
    ),
    InviteError.rate => context.t(
      'Too many attempts. Wait a minute, then try again.',
      'Trop de tentatives. Patientez une minute, puis réessayez.',
    ),
    InviteError.expired => context.t(
      'You stayed here too long and the invitation closed. Open it again.',
      'L’invitation s’est fermée après un délai. Ouvrez-la de nouveau.',
    ),
    InviteError.termsChanged => context.t(
      'The terms have just changed. Read them again before you accept.',
      'Les conditions viennent de changer. Relisez-les avant d’accepter.',
    ),
    InviteError.enrollment => context.t(
      'This access requires an authenticator app. Set it up to continue.',
      'Cet accès exige une application d’authentification. Configurez-la pour continuer.',
    ),
    InviteError.workspace => context.t(
      'Your invitation is accepted, but the school did not open. Try again: you will not accept twice.',
      'L’invitation est acceptée, mais l’école ne s’est pas ouverte. Réessayez, sans accepter de nouveau.',
    ),
    InviteError.badFactor => context.t(
      'This six-digit code is wrong. Check your app and enter the current one.',
      'Ce code à six chiffres est incorrect. Saisissez celui affiché par votre application.',
    ),
    InviteError.clipboard => context.t(
      'The link could not be copied. Copy it from the address bar.',
      'Le lien n’a pas pu être copié. Copiez-le depuis la barre d’adresse.',
    ),
  };

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final school = c.school;
    final codes = c.codes;
    final (title, detail) = c.entry
        ? (
            t('Open your invitation', 'Ouvrez votre invitation'),
            t(
              'Use the link you received by email or WhatsApp.',
              'Utilisez le lien reçu par courriel ou WhatsApp.',
            ),
          )
        : codes != null
        ? (
            t('Welcome', 'Bienvenue'),
            codes.isEmpty
                ? t('Your school is opening.', 'Votre école s’ouvre.')
                : t(
                    'Save these recovery codes first. They let you in if you lose your authenticator, and are shown only now.',
                    'Conservez d’abord ces codes de récupération. Ils servent si vous perdez votre application et ne s’affichent que maintenant.',
                  ),
          )
        : school == null
        ? (
            t('Your invitation', 'Votre invitation'),
            c.error == null ? t('Checking the link…', 'Vérification du lien…') : '',
          )
        : (
            switch (c.role) {
              InviteRole.creation => t('Create your school', 'Créez votre école'),
              InviteRole.ownership => t('Take over $school', 'Devenez propriétaire de $school'),
              _ => t('Join $school', 'Rejoignez $school'),
            },
            switch (c.role) {
              InviteRole.creation => t(
                'You are invited to set up a school on EDAYA.',
                'Vous êtes invité à configurer une école sur EDAYA.',
              ),
              InviteRole.ownership => t(
                'The owner gives you full responsibility for this school.',
                'Le propriétaire vous confie toute la responsabilité de cette école.',
              ),
              InviteRole.teacher => t(
                'Teachers work in the EDAYA Prof app. Install it, then open this link again on your phone.',
                'Les enseignants utilisent l’application EDAYA Prof. Installez-la, puis rouvrez ce lien sur votre téléphone.',
              ),
              InviteRole.guardian => t(
                'Families use the EDAYA app. Install it, then open this link again on your phone.',
                'Les familles utilisent l’application EDAYA. Installez-la, puis rouvrez ce lien sur votre téléphone.',
              ),
              _ => t(
                'You are invited as a member of the staff.',
                'Vous êtes invité comme membre du personnel.',
              ),
            },
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Focus(
          focusNode: c.headingFocus,
          child: Semantics(header: true, child: Text(title, style: context.type.headlineMedium)),
        ),
        if (detail.isNotEmpty) ...[
          const SizedBox(height: Gap.sm),
          Text(detail, style: context.type.bodyMedium!.copyWith(color: context.ed.muted)),
        ],
        const SizedBox(height: Gap.xl),
        if (c.error case final error?) ...[
          Notice(_error(context, error), tone: Tone.danger, live: true),
          const SizedBox(height: Gap.lg),
        ],
        if (codes != null && codes.isNotEmpty) ...[
          SecretValues(codes),
          const SizedBox(height: Gap.lg),
        ],
        if (codes != null)
          BusyButton(
            label: codes.isEmpty
                ? t('Open my school', 'Ouvrir mon école')
                : t('I saved my codes', 'J’ai conservé mes codes'),
            busy: c.busy,
            onPressed: c.open,
          )
        else if (c.entry)
          FilledButton(
            onPressed: c.goToLogin,
            child: Text(t('Go to sign-in', 'Aller à la connexion')),
          )
        else if (school == null)
          c.busy
              ? const SizedBox(height: 80, child: LoadingState())
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (c.canRetry)
                      FilledButton(
                        onPressed: c.verify,
                        child: Text(t('Check the link again', 'Vérifier à nouveau le lien')),
                      ),
                    TextButton(
                      onPressed: c.goToLogin,
                      child: Text(t('Go to sign-in', 'Aller à la connexion')),
                    ),
                  ],
                )
        else if (c.handoff) ...[
          FilledButton(
            onPressed: c.reopen,
            child: Text(t('Open in the app', 'Ouvrir dans l’application')),
          ),
          const SizedBox(height: Gap.sm),
          StoreLinks(c.role == InviteRole.teacher ? 'teacher' : 'guardian'),
          TextButton(
            onPressed: c.copyLink,
            child: Text(
              c.copied ? t('Link copied', 'Lien copié') : t('Copy the link', 'Copier le lien'),
            ),
          ),
        ] else
          ..._decision(context),
      ],
    );
  });

  List<Widget> _decision(BuildContext context) {
    final t = context.t;
    return [
      Facts([(t('Invited contact', 'Contact invité'), c.contact)]),
      const SizedBox(height: Gap.lg),
      if (c.action == InviteAction.switchAccount) ...[
        Notice(
          t(
            'You are signed in as ${c.otherAccount ?? 'someone else'}. Sign out to use the invited contact.',
            'Vous êtes connecté avec ${c.otherAccount ?? 'un autre compte'}. Déconnectez-vous pour utiliser le contact invité.',
          ),
          tone: Tone.warn,
        ),
        const SizedBox(height: Gap.lg),
      ],
      if (c.registering) ...[
        Row(
          children: [
            Checkbox(
              value: c.confirmed,
              semanticLabel: t('This contact is mine', 'Ce contact est le mien'),
              onChanged: c.busy ? null : c.confirm,
            ),
            Expanded(
              child: Text(
                t('${c.contact} is my own contact.', '${c.contact} est bien mon contact.'),
              ),
            ),
          ],
        ),
        switch (c.terms) {
          LxSuccess<AuthTerms>(:final value) when value.enforced => TermsConsent(
            accepted: c.agreed,
            terms: value,
            enabled: !c.busy,
            onChanged: c.agree,
          ),
          LxSuccess<AuthTerms>() => const SizedBox.shrink(),
          LxError<AuthTerms>() => FailedState(
            message: t(
              'The terms could not be loaded. You need them to accept.',
              'Les conditions n’ont pas pu être chargées. Elles sont nécessaires pour accepter.',
            ),
            retry: c.loadTerms,
          ),
          _ => const Padding(padding: EdgeInsets.all(Gap.md), child: Loader(size: 20)),
        },
        const SizedBox(height: Gap.lg),
      ],
      if (c.secret case final secret?) ...[
        Text(
          t(
            'This role needs an authenticator app. Add this key to yours, then enter the code it shows.',
            'Ce rôle exige une application d’authentification. Ajoutez-y cette clé, puis saisissez le code affiché.',
          ),
        ),
        const SizedBox(height: Gap.md),
        SecretValues([secret]),
        const SizedBox(height: Gap.md),
        Labelled(
          label: t('Six-digit code', 'Code à six chiffres'),
          child: TextField(
            controller: c.factor,
            keyboardType: TextInputType.number,
            maxLength: 6,
            onChanged: c.enterFactor,
            onSubmitted: (_) => c.authorize(),
            decoration: const InputDecoration(counterText: ''),
          ),
        ),
        const SizedBox(height: Gap.lg),
      ],
      BusyButton(
        label: switch (c.action) {
          InviteAction.signIn => t('Sign in to accept', 'Se connecter pour accepter'),
          InviteAction.switchAccount => t('Sign out', 'Se déconnecter'),
          InviteAction.register => t(
            'Create my account and accept',
            'Créer mon compte et accepter',
          ),
          _ => t('Accept', 'Accepter'),
        },
        busy: c.busy,
        onPressed: c.canSubmit ? c.authorize : null,
      ),
    ];
  }
}

import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/browser.dart' as browser;
import '../../core/scope.dart';
import '../../core/session.dart';
import 'entry_frame.dart';

/// Signed in, but nothing to open: says which case it is and what to do.
class AdmissionProblem extends StatelessWidget {
  const AdmissionProblem({super.key});

  @override
  Widget build(BuildContext context) => LWatch(() {
    final session = context.session;
    final t = context.t;
    final (title, detail) = switch (session.admission.value) {
      Admission.logoutFailed => (
        t('You are not signed out yet', 'Vous n’êtes pas encore déconnecté'),
        t(
          'The server did not confirm. Try again before you leave this computer.',
          'Le serveur n’a pas confirmé. Réessayez avant de quitter cet ordinateur.',
        ),
      ),
      Admission.error => (
        t('EDAYA cannot be reached', 'EDAYA est injoignable'),
        t(
          'Check your connection, then try again. Nothing was changed.',
          'Vérifiez votre connexion, puis réessayez. Rien n’a été modifié.',
        ),
      ),
      _ => switch (session.portal) {
        'teacher' => (
          t('Your space is in EDAYA Prof', 'Votre espace est dans EDAYA Prof'),
          t(
            'This account is a teacher’s. Open the EDAYA Prof app on your phone.',
            'Ce compte est celui d’un enseignant. Ouvrez l’application EDAYA Prof sur votre téléphone.',
          ),
        ),
        'guardian' || 'student' => (
          t('Your space is in the EDAYA app', 'Votre espace est dans l’application EDAYA'),
          t(
            'This account belongs to a family. Open the EDAYA app on your phone.',
            'Ce compte est celui d’une famille. Ouvrez l’application EDAYA sur votre téléphone.',
          ),
        ),
        _ => (
          t('No school is open to this account', 'Aucune école n’est ouverte à ce compte'),
          t(
            'Your access may have ended or been suspended. Ask the person who manages access at your school.',
            'Votre accès est peut-être terminé ou suspendu. Contactez la personne qui gère les accès de votre école.',
          ),
        ),
      },
    };
    final store = switch (session.portal) {
      'teacher' => 'teacher',
      'guardian' || 'student' => 'guardian',
      _ => null,
    };
    return EntryFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            liveRegion: true,
            child: Text(title, style: context.type.headlineMedium),
          ),
          const SizedBox(height: Gap.sm),
          Text(detail, style: context.type.bodyMedium!.copyWith(color: context.ed.muted)),
          const SizedBox(height: Gap.xl),
          if (store != null) StoreLinks(store),
          FilledButton(onPressed: session.retry, child: Text(t('Try again', 'Réessayer'))),
          const SizedBox(height: Gap.sm),
          Wrap(
            spacing: Gap.sm,
            children: [
              TextButton(
                onPressed: () => context.nav.open('/support'),
                child: Text(t('Get help', 'Obtenir de l’aide')),
              ),
              if (session.admission.value != Admission.logoutFailed)
                TextButton(onPressed: session.logout, child: Text(t('Sign out', 'Se déconnecter'))),
            ],
          ),
        ],
      ),
    );
  });
}

/// Where teachers and families find their own app.
class StoreLinks extends StatelessWidget {
  const StoreLinks(this.app, {super.key});
  final String app;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Gap.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton(
          onPressed: () => browser.openTab(
            app == 'teacher'
                ? 'https://apps.apple.com/ca/app/edaya-prof/id6834696139?l=fr-CA'
                : 'https://apps.apple.com/ca/app/edaya/id6834685070?l=fr-CA',
          ),
          child: Text(context.t('Download on the App Store', 'Télécharger sur l’App Store')),
        ),
        const SizedBox(height: Gap.sm),
        OutlinedButton(
          onPressed: () => browser.openTab(
            'https://play.google.com/store/apps/details?id=ca.mayainvest.edaya.$app',
          ),
          child: Text(context.t('Get it on Google Play', 'Disponible sur Google Play')),
        ),
      ],
    ),
  );
}

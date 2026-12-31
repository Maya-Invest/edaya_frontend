import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/shell.dart' show PreferenceControls;
import '../../core/rust_api.dart';
import 'sign_in_controller.dart';

String deliveryWord(BuildContext context, String word) => switch (word) {
  'email' => context.t('Email', 'Courriel'),
  'phone' => context.t('Phone', 'Téléphone'),
  'whatsapp' => 'WhatsApp',
  'pending' => context.t('on its way', 'en cours d’envoi'),
  'accepted' || 'sent' => context.t('sent', 'envoyé'),
  'delivered' => context.t('delivered', 'reçu'),
  'failed' => context.t('not delivered', 'non remis'),
  'uncertain' => context.t('delivery not confirmed', 'réception non confirmée'),
  _ => word,
};

/// Every step of proving who you are, one at a time.
class SignInForm extends StatelessWidget {
  const SignInForm(this.c, {super.key, required this.title, required this.detail, this.after});
  final SignIn c;

  /// What the first step says. The later ones explain themselves.
  final String title, detail;

  /// Shown under the first step only.
  final Widget? after;

  @override
  Widget build(BuildContext context) => LWatch(() => _content(context));

  Widget _content(BuildContext context) {
    final step = c.step;
    final failure = c.failure;
    final (heading, explanation) = _heading(context, step);
    return AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            liveRegion: true,
            child: Text(heading, style: context.type.headlineMedium),
          ),
          const SizedBox(height: Gap.sm),
          Text(explanation, style: context.type.bodyMedium!.copyWith(color: context.ed.muted)),
          const SizedBox(height: Gap.xl),
          if (!c.ready && failure == null)
            const SizedBox(height: 120, child: LoadingState())
          else if (!c.ready)
            FailedState(message: c.describe(failure!, context.t), retry: c.load)
          else ...[
            ..._fields(context, step),
            if (failure != null) ...[
              const SizedBox(height: Gap.lg),
              Notice(
                c.describe(failure, context.t),
                tone: Tone.danger,
                live: true,
                action: c.canRetry
                    ? TextButton(
                        onPressed: c.busy ? null : c.retry,
                        child: Text(context.t('Send again', 'Réessayer l’envoi')),
                      )
                    : null,
              ),
            ],
          ],
          if (after != null && step == LoginStep.contact) ...[
            const SizedBox(height: Gap.lg),
            after!,
          ],
        ],
      ),
    );
  }

  (String, String) _heading(BuildContext context, LoginStep step) => switch (step) {
    LoginStep.contact => (title, detail),
    LoginStep.code => (
      context.t('Enter your code', 'Saisissez votre code'),
      context.t('Sent to ${c.contact.text.trim()}.', 'Envoyé à ${c.contact.text.trim()}.'),
    ),
    LoginStep.registration =>
      c.eligible
          ? (
              context.t('Create your account', 'Créez votre compte'),
              context.t(
                'No account uses this contact yet. Create it to continue.',
                'Aucun compte n’utilise encore ce contact. Créez-le pour continuer.',
              ),
            )
          : (
              context.t('No account found', 'Aucun compte trouvé'),
              context.t(
                'Check the address or number, or ask your school to invite you.',
                'Vérifiez l’adresse ou le numéro, ou demandez une invitation à votre école.',
              ),
            ),
    LoginStep.authenticator =>
      c.recovery
          ? (
              context.t('Use a recovery code', 'Utilisez un code de récupération'),
              context.t(
                'Enter one of the codes you saved. Each works once.',
                'Saisissez l’un des codes conservés. Chacun ne sert qu’une fois.',
              ),
            )
          : (
              context.t('Open your authenticator', 'Ouvrez votre application d’authentification'),
              context.t(
                'Enter the 6-digit code it shows for EDAYA.',
                'Saisissez le code à 6 chiffres affiché pour EDAYA.',
              ),
            ),
    LoginStep.enrollment => (
      context.t('Protect your account', 'Protégez votre compte'),
      context.t(
        'Your school requires an authenticator app. Add this key to yours, then enter the code it shows.',
        'Votre école exige une application d’authentification. Ajoutez-y cette clé, puis saisissez le code affiché.',
      ),
    ),
    LoginStep.recoveryCodes => (
      context.t('Save your recovery codes', 'Conservez vos codes de récupération'),
      context.t(
        'They let you in if you lose your authenticator. Each works once, and they are shown only now.',
        'Ils vous donnent accès si vous perdez votre application. Chacun sert une fois et ils ne s’affichent que maintenant.',
      ),
    ),
  };

  List<Widget> _fields(BuildContext context, LoginStep step) {
    Widget submit(String label) =>
        BusyButton(label: label, busy: c.busy, onPressed: c.canSubmit ? c.submit : null);
    final again = TextButton(
      onPressed: c.busy ? null : c.restart,
      child: Text(context.t('Use another account', 'Utiliser un autre compte')),
    );
    switch (step) {
      case LoginStep.contact:
        final email = c.channel == 'email';
        return [
          if (c.channels.length > 1) ...[
            Segmented<String>(
              label: context.t('Sign-in method', 'Méthode de connexion'),
              value: c.channel,
              expand: true,
              options: {
                'email': context.t('Email', 'Courriel'),
                'phone': context.t('Phone', 'Téléphone'),
              },
              onChanged: (value) => c.channel = value,
            ),
            const SizedBox(height: Gap.lg),
          ],
          Labelled(
            label: email
                ? context.t('Email address', 'Adresse courriel')
                : context.t('Phone number', 'Numéro de téléphone'),
            child: TextField(
              key: ValueKey('contact-${c.channel}'),
              controller: c.contact,
              autofocus: true,
              enabled: !c.busy,
              keyboardType: email ? TextInputType.emailAddress : TextInputType.phone,
              autofillHints: [email ? AutofillHints.email : AutofillHints.telephoneNumber],
              decoration: InputDecoration(
                hintText: email
                    ? context.t('name@example.com', 'nom@exemple.com')
                    : '+224 620 00 00 00',
              ),
              onSubmitted: (_) => c.submit(),
            ),
          ),
          const SizedBox(height: Gap.lg),
          if (c.terms!.enforced) ...[
            TermsConsent(
              accepted: c.accepted,
              terms: c.terms!,
              enabled: !c.busy,
              onChanged: (value) => c.accepted = value,
            ),
            const SizedBox(height: Gap.lg),
          ],
          submit(context.t('Send me a code', 'Recevoir un code')),
        ];
      case LoginStep.code:
        final otp = c.otp;
        final waiting = otp != null && const ['pending', 'uncertain'].contains(otp.delivery);
        return [
          _Code(c),
          const SizedBox(height: Gap.lg),
          submit(context.t('Continue', 'Continuer')),
          if (otp != null) ...[
            const SizedBox(height: Gap.lg),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${deliveryWord(context, otp.channel)} · ${deliveryWord(context, otp.delivery)}',
                    style: context.type.bodySmall,
                  ),
                ),
                TextButton(
                  onPressed: c.busy ? null : c.check,
                  child: Text(context.t('Check delivery', 'Vérifier l’envoi')),
                ),
              ],
            ),
            Wrap(
              spacing: Gap.sm,
              children: [
                TextButton(
                  onPressed: c.busy || c.seconds > 0 || waiting || !otp.canResend ? null : c.resend,
                  child: Text(
                    c.seconds > 0
                        ? context.t(
                            'Send a new code in ${c.seconds} s',
                            'Nouveau code dans ${c.seconds} s',
                          )
                        : context.t('Send a new code', 'Envoyer un nouveau code'),
                  ),
                ),
                if (otp.canWhatsApp && c.seconds == 0)
                  TextButton(
                    onPressed: c.busy ? null : () => c.resendBy('whatsapp'),
                    child: Text(context.t('Send it by WhatsApp', 'L’envoyer par WhatsApp')),
                  ),
                again,
              ],
            ),
          ],
          if (c.testing)
            TextButton(
              onPressed: c.busy ? null : c.fillTestCode,
              child: Text(context.t('Fill in the test code', 'Saisir le code de test')),
            ),
        ];
      case LoginStep.registration:
        return [
          if (c.eligible) ...[
            if (c.terms!.enforced) ...[
              TermsConsent(
                accepted: c.accepted,
                terms: c.terms!,
                enabled: !c.busy,
                onChanged: (value) => c.accepted = value,
              ),
              const SizedBox(height: Gap.lg),
            ],
            submit(context.t('Create account', 'Créer le compte')),
            const SizedBox(height: Gap.sm),
          ],
          again,
        ];
      case LoginStep.authenticator:
        return [
          _Code(c, recovery: c.recovery),
          const SizedBox(height: Gap.lg),
          submit(context.t('Continue', 'Continuer')),
          const SizedBox(height: Gap.sm),
          Wrap(
            spacing: Gap.sm,
            children: [
              TextButton(
                onPressed: c.busy ? null : c.toggleRecovery,
                child: Text(
                  c.recovery
                      ? context.t('Use the authenticator', 'Utiliser l’application')
                      : context.t('Use a recovery code', 'Utiliser un code de récupération'),
                ),
              ),
              again,
            ],
          ),
        ];
      case LoginStep.enrollment:
        return [
          if (c.secret case final secret?) ...[
            SecretValues([secret]),
            const SizedBox(height: Gap.lg),
            _Code(c),
            const SizedBox(height: Gap.lg),
          ],
          submit(
            c.secret == null
                ? context.t('Show the setup key', 'Afficher la clé')
                : context.t('Turn on and continue', 'Activer et continuer'),
          ),
          const SizedBox(height: Gap.sm),
          again,
        ];
      case LoginStep.recoveryCodes:
        return [
          SecretValues(c.codes),
          const SizedBox(height: Gap.lg),
          FilledButton(
            onPressed: c.finish,
            child: Text(context.t('I saved my codes', 'J’ai conservé mes codes')),
          ),
        ];
    }
  }
}

class Labelled extends StatelessWidget {
  const Labelled({super.key, required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: label,
    explicitChildNodes: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(child: Text(label, style: context.type.labelMedium)),
        const SizedBox(height: 6),
        child,
      ],
    ),
  );
}

class _Code extends StatelessWidget {
  const _Code(this.c, {this.recovery = false});
  final SignIn c;
  final bool recovery;

  @override
  Widget build(BuildContext context) => LWatch(() => _content(context));

  Widget _content(BuildContext context) => Labelled(
    label: recovery
        ? context.t('Recovery code', 'Code de récupération')
        : context.t('Code', 'Code'),
    child: TextField(
      key: ValueKey((c.step, recovery)),
      controller: c.code,
      autofocus: true,
      enabled: !c.busy,
      keyboardType: recovery ? TextInputType.text : TextInputType.number,
      autofillHints: const [AutofillHints.oneTimeCode],
      style: context.type.headlineSmall!.copyWith(
        letterSpacing: recovery ? 0 : 6,
        fontFeatures: tabular,
      ),
      onSubmitted: (_) => c.submit(),
    ),
  );
}

class TermsConsent extends StatelessWidget {
  const TermsConsent({
    super.key,
    required this.accepted,
    required this.terms,
    required this.enabled,
    required this.onChanged,
  });
  final bool accepted, enabled;
  final AuthTerms terms;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Checkbox(
        value: accepted,
        semanticLabel: context.t('I accept the terms', 'J’accepte les conditions'),
        onChanged: enabled ? (value) => onChanged(value!) : null,
      ),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap: enabled ? () => onChanged(!accepted) : null,
                child: Text(
                  context.t(
                    'I accept the terms of use.',
                    'J’accepte les conditions d’utilisation.',
                  ),
                  style: context.type.bodyMedium,
                ),
              ),
              if (terms.document != null)
                TextButton(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  onPressed: () => _read(context, terms),
                  child: Text(context.t('Read the terms', 'Lire les conditions')),
                ),
            ],
          ),
        ),
      ),
    ],
  );

  void _read(BuildContext context, AuthTerms terms) => showLevitDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(terms.document!.title),
      scrollable: true,
      content: SizedBox(
        width: 560,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final section in terms.document!.sections) ...[
              Text(section.heading, style: context.type.titleSmall),
              const SizedBox(height: 4),
              for (final paragraph in section.paragraphs)
                Padding(
                  padding: const EdgeInsets.only(bottom: Gap.md),
                  child: Text(paragraph, style: context.type.bodyMedium),
                ),
            ],
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.t('Close', 'Fermer')),
        ),
      ],
    ),
  );
}

class SecretValues extends StatelessWidget {
  const SecretValues(this.values, {super.key});
  final List<String> values;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
    decoration: BoxDecoration(
      color: context.ed.surface,
      borderRadius: BorderRadius.circular(Corner.control),
      border: Border.all(color: context.ed.line),
    ),
    child: Row(
      crossAxisAlignment: values.length == 1 ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        Expanded(
          // Recovery codes are long enough to wrap, so space keeps them apart.
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              for (final value in values)
                SelectableText(
                  value,
                  style: (values.length == 1 ? context.type.bodyLarge : context.type.bodySmall)!
                      .copyWith(fontFeatures: tabular, height: 1.3, color: context.ed.ink),
                ),
            ],
          ),
        ),
        IconButton(
          tooltip: context.t('Copy', 'Copier'),
          onPressed: () async {
            final messenger = ScaffoldMessenger.of(context);
            final done = context.t('Copied', 'Copié');
            await Clipboard.setData(ClipboardData(text: values.join('\n')));
            showToast(messenger, done);
          },
          icon: const Icon(Icons.copy, size: 18),
        ),
      ],
    ),
  );
}

class EntryFooter extends StatelessWidget {
  const EntryFooter({super.key});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: staffApi.targets.length < 2
            ? const SizedBox.shrink()
            : Align(
                alignment: Alignment.centerLeft,
                child: Popover(
                  width: 300,
                  anchor: (context, toggle, open) => TextButton.icon(
                    onPressed: toggle,
                    icon: const Icon(Icons.dns_outlined, size: 17),
                    label: Text(Uri.parse(apiUrl).authority, overflow: TextOverflow.ellipsis),
                  ),
                  content: (context, close) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(height: 6),
                      for (final entry in staffApi.targets.entries)
                        PopoverOption(
                          label: Uri.parse(entry.value).authority,
                          selected: entry.key == staffApi.selected,
                          onTap: () {
                            close();
                            switchStaffApi(entry.key);
                          },
                        ),
                      const SizedBox(height: 6),
                    ],
                  ),
                ),
              ),
      ),
      Popover(
        width: 256,
        anchor: (context, toggle, open) => TextButton.icon(
          onPressed: toggle,
          icon: const Icon(Icons.tune, size: 17),
          label: Text(context.t('Language and appearance', 'Langue et apparence')),
        ),
        content: (_, _) =>
            const Padding(padding: EdgeInsets.all(Gap.md), child: PreferenceControls()),
      ),
    ],
  );
}

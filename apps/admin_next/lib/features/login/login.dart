import 'package:edaya_auth/edaya_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/shell.dart';
import '../../core/api_target.dart';
import '../../core/labels.dart';
import '../../core/scope.dart';
import '../../ui/controls.dart';
import '../../ui/lang.dart';
import '../../ui/theme.dart';
import 'login_controller.dart';

class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    final wide = MediaQuery.sizeOf(context).width >= desktopBreakpoint;
    final form = SafeArea(
      top: wide,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: Gap.xl, vertical: Gap.xxl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: LScopedView<LoginController>.put(
              () => LoginController(context.session, context.preferences),
              builder: (context, login) => _Form(login),
            ),
          ),
        ),
      ),
    );
    final sheet = Material(
      color: c.canvas,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.only(
        topLeft: const Radius.circular(Corner.sheet),
        topRight: wide ? Radius.zero : const Radius.circular(Corner.sheet),
        bottomLeft: wide ? const Radius.circular(Corner.sheet) : Radius.zero,
      ),
      child: form,
    );
    final logo = Image.asset(
      'assets/brand/edaya-horizontal-blanc.png',
      width: wide ? 168 : 136,
      semanticLabel: 'EDAYA',
      filterQuality: FilterQuality.medium,
    );
    return Scaffold(
      backgroundColor: c.frame,
      body: wide
          ? Row(
              children: [
                Expanded(
                  flex: 5,
                  child: ClipRect(
                    child: Stack(
                      children: [
                        // The brand symbol, large and quiet, cut by the frame.
                        Positioned(
                          left: -150,
                          bottom: -170,
                          child: ExcludeSemantics(
                            child: Opacity(
                              opacity: .07,
                              child: Image.asset(
                                'assets/brand/edaya-symbole-blanc.png',
                                width: 620,
                                filterQuality: FilterQuality.medium,
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(48),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              logo,
                              const Spacer(),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 420),
                                child: Text(
                                  context.t(
                                    'Every school, looked after from one place.',
                                    'Toutes les écoles, suivies depuis un seul endroit.',
                                  ),
                                  style: context.type.displaySmall!.copyWith(color: c.onFrame),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(flex: 6, child: sheet),
              ],
            )
          : SafeArea(
              bottom: false,
              child: Column(
                children: [
                  Padding(padding: const EdgeInsets.all(Gap.xl), child: logo),
                  Expanded(child: sheet),
                ],
              ),
            ),
    );
  }
}

class _Form extends StatelessWidget {
  const _Form(this.c);
  final LoginController c;

  @override
  Widget build(BuildContext context) => LWatch(() => _content(context));

  Widget _content(BuildContext context) {
    final step = c.step;
    final failure = c.failure;
    final (title, detail) = _heading(context, step);
    return AutofillGroup(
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
          const SizedBox(height: Gap.xxl),
          const Divider(height: 1),
          const SizedBox(height: Gap.md),
          const _Footer(),
        ],
      ),
    );
  }

  (String, String) _heading(BuildContext context, LoginStep step) => switch (step) {
    LoginStep.contact => (
      context.t('Sign in to EDAYA Admin', 'Connexion à EDAYA Admin'),
      context.t(
        'Use the account that has operator access. We send you a code.',
        'Utilisez le compte associé à votre accès opérateur. Nous vous envoyons un code.',
      ),
    ),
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
                'You need an existing EDAYA account. Ask an operator to set up your access.',
                'Vous devez avoir un compte EDAYA. Demandez à un opérateur de créer votre accès.',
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
        'Operators sign in with an authenticator app. Add this key to yours, then enter the code it shows.',
        'Les opérateurs utilisent une application d’authentification. Ajoutez-y cette clé, puis saisissez le code affiché.',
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
          _Labelled(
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
          if (c.terms!.enforced) ...[_Terms(c), const SizedBox(height: Gap.lg)],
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
                    '${context.word(otp.channel)} · ${context.word(otp.delivery)}',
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
            if (c.terms!.enforced) ...[_Terms(c), const SizedBox(height: Gap.lg)],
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
            _Secret([secret]),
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
          _Secret(c.codes),
          const SizedBox(height: Gap.lg),
          FilledButton(
            onPressed: c.finish,
            child: Text(context.t('I saved my codes', 'J’ai conservé mes codes')),
          ),
        ];
    }
  }
}

class _Labelled extends StatelessWidget {
  const _Labelled({required this.label, required this.child});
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
  final LoginController c;
  final bool recovery;

  @override
  Widget build(BuildContext context) => LWatch(() => _content(context));

  Widget _content(BuildContext context) => _Labelled(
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

class _Terms extends StatelessWidget {
  const _Terms(this.c);
  final LoginController c;

  @override
  Widget build(BuildContext context) => LWatch(() => _content(context));

  Widget _content(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Checkbox(
        value: c.accepted,
        semanticLabel: context.t('I accept the terms', 'J’accepte les conditions'),
        onChanged: c.busy ? null : (value) => c.accepted = value!,
      ),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap: c.busy ? null : () => c.accepted = !c.accepted,
                child: Text(
                  context.t(
                    'I accept the terms of use.',
                    'J’accepte les conditions d’utilisation.',
                  ),
                  style: context.type.bodyMedium,
                ),
              ),
              if (c.terms!.document != null)
                TextButton(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  onPressed: () => _read(context, c.terms!),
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

class _Secret extends StatelessWidget {
  const _Secret(this.values);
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

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: ApiTarget.choices.length < 2
            ? const SizedBox.shrink()
            : Align(
                alignment: Alignment.centerLeft,
                child: Popover(
                  width: 300,
                  anchor: (context, toggle, open) => TextButton.icon(
                    onPressed: toggle,
                    icon: const Icon(Icons.dns_outlined, size: 17),
                    label: Text(
                      Uri.parse(ApiTarget.origin).authority,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  content: (context, close) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(height: 6),
                      for (final entry in ApiTarget.choices.entries)
                        PopoverOption(
                          label: Uri.parse(entry.value).authority,
                          selected: entry.key == ApiTarget.selected,
                          onTap: () {
                            close();
                            ApiTarget.choose(entry.key);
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

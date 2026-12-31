import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/errors.dart';
import '../../core/scope.dart';
import '../entry/entry_frame.dart';
import '../entry/sign_in_controller.dart';
import '../entry/sign_in_form.dart';

typedef _Access = ({List<Json> methods, bool authenticator, bool required});

/// Reachable with no school open, so nobody is locked out of their account.
class SecurityPage extends StatelessWidget {
  const SecurityPage({super.key});

  @override
  Widget build(BuildContext context) => EntryFrame(
    width: 560,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  context.t('Sign-in and security', 'Connexion et sécurité'),
                  style: context.type.headlineMedium,
                ),
              ),
            ),
            TextButton(
              onPressed: () {
                final back = context.nav.now.queryParameters['return'];
                context.nav.go(
                  back != null && back.startsWith('/onboarding') ? back : '/dashboard',
                );
              },
              child: Text(context.t('Done', 'Terminé')),
            ),
          ],
        ),
        const SizedBox(height: Gap.lg),
        LWatch(
          () => context.session.account == null
              ? const SizedBox(height: 120, child: LoadingState())
              : const SecurityPanel(),
        ),
      ],
    ),
  );
}

const _stale = {
  'reauthentication_required',
  'unauthorized',
  'session_expired',
  'not_authenticated',
};

/// The contacts and the authenticator that let this person in.
class SecurityPanel extends StatefulWidget {
  const SecurityPanel({super.key});

  @override
  State<SecurityPanel> createState() => _SecurityPanelState();
}

class _SecurityPanelState extends State<SecurityPanel> with LevitStateMixin {
  /// What is open: '', 'link', 'verify-link', 'enroll', 'confirm'.
  late final _step = own(LxVar('', isSensitive: true));
  late final _codes = own(LxVar<List<String>>(const [], isSensitive: true));

  /// A challenge of its own, so changing one contact never disturbs the
  /// session the page runs on.
  late AuthClient _challenge = _newChallenge();
  AuthClient _newChallenge() {
    final auth = context.session.auth;
    return AuthClient(baseUrl: auth.baseUrl, client: auth.httpClient);
  }

  String _after = '';

  Future<_Access> _load() async {
    final session = context.session;
    final auth = session.auth;
    final (current, security) = await (auth.getSession(), auth.security()).wait;
    if (current.error != null) throw current.error!;
    if (security.error != null) throw security.error!;
    final snapshot = current.data;
    if (snapshot == null || snapshot.user.id != session.account?.id) {
      throw const AuthError(message: '', code: 'not_authenticated');
    }
    return (
      methods: rows(snapshot.identifiers),
      authenticator: security.data!.totpEnabled,
      required: false,
    );
  }

  /// Runs a protected change. The server may first want fresh proof of who
  /// this is; the change then resumes by itself.
  Future<void> _guard<T>(Future<AuthResult<T>> Function() change, String resume) async {
    final result = await change();
    final error = result.error;
    if (error == null) return;
    if (_stale.contains(error.code)) {
      _after = resume;
      _step.value = 'confirm';
      return;
    }
    throw error;
  }

  void _reload() => context.session.touch(const ['account']);
  void _close() {
    _challenge = _newChallenge();
    _step.value = '';
  }

  @override
  Widget build(BuildContext context) => LWatch(() {
    final step = _step();
    final t = context.t;
    final codes = _codes();
    if (codes.isNotEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Notice(
            t(
              'Your authenticator is on. Save these recovery codes: they are shown only now.',
              'Votre application est activée. Conservez ces codes de récupération : ils ne s’affichent que maintenant.',
            ),
            tone: Tone.ok,
          ),
          const SizedBox(height: Gap.md),
          SecretValues(codes),
          const SizedBox(height: Gap.md),
          FilledButton(
            onPressed: () {
              _codes.value = const [];
              _close();
              _reload();
            },
            child: Text(t('I saved my codes', 'J’ai conservé mes codes')),
          ),
        ],
      );
    }
    return switch (step) {
      'confirm' => _confirm(context),
      'link' => _form(
        context,
        title: t('Add a contact', 'Ajouter un contact'),
        submit: t('Send the code', 'Envoyer le code'),
        items: [
          TextItem(
            'contact',
            t('Email or phone number', 'Courriel ou téléphone'),
            required: true,
            hint: '+224 620 00 00 00',
            check: (value) => LoginIdentifier.detect(value) == null
                ? t(
                    'Enter an email address, or a phone number with its country code.',
                    'Saisissez une adresse courriel ou un numéro avec son indicatif.',
                  )
                : null,
          ),
          ToggleItem(
            'recovery',
            t('I may recover my account with it', 'Il peut servir à récupérer mon compte'),
            initial: true,
          ),
        ],
        onSubmit: (values) {
          final locale = context.preferences.locale;
          final contact = LoginIdentifier.detect('${values['contact']}')!;
          return _guard(() async {
            var channel = 'email';
            if (contact.kind == 'phone') {
              final options = await _challenge.phoneDeliveryOptions();
              channel = options.preferred ?? 'phone';
            }
            return _challenge.linkIdentifier(
              value: contact.value,
              channel: channel,
              locale: locale,
              recoveryEligible: values['recovery'] == true,
            );
          }, 'link').then((_) {
            if (_step.value != 'confirm') _step.value = 'verify-link';
          });
        },
      ),
      'verify-link' => _form(
        context,
        title: t('Enter the code we sent', 'Saisissez le code envoyé'),
        submit: t('Confirm the contact', 'Confirmer le contact'),
        items: [TextItem('code', t('Code', 'Code'), required: true, kind: TextInputType.number)],
        onSubmit: (values) =>
            _guard(() => _challenge.verifyIdentifier('${values['code']}'), 'link').then((_) {
              if (_step.value == 'confirm') return;
              _close();
              _reload();
            }),
      ),
      'enroll' => _form(
        context,
        title: t('Turn on the authenticator', 'Activer l’application d’authentification'),
        submit: t('Turn on', 'Activer'),
        items: [
          NoteItem(
            t(
              'Add this key to your authenticator app, then enter the six digits it shows.',
              'Ajoutez cette clé à votre application, puis saisissez les six chiffres affichés.',
            ),
          ),
          ViewItem((_, _) => SecretValues([_challenge.enrollmentSecret ?? ''])),
          TextItem(
            'code',
            t('Six-digit code', 'Code à six chiffres'),
            required: true,
            kind: TextInputType.number,
          ),
        ],
        onSubmit: (values) =>
            _guard(() => _challenge.confirmTotp('${values['code']}'), 'enroll').then((_) {
              if (_step.value == 'confirm') return;
              _codes.value = List.of(_challenge.recoveryCodes);
              _challenge.recoveryCodes = [];
              if (_codes.value.isEmpty) {
                _close();
                _reload();
              }
            }),
      ),
      _ => Reads<_Access>(
        topics: const ['account'],
        load: _load,
        failed: (context, error, retry) => _stale.contains(errorCode(error))
            ? _confirm(context)
            : FailedState(message: describeRead(error, t), retry: retry),
        builder: _methods,
      ),
    };
  });

  Widget _confirm(BuildContext context) => LScopedView<SignIn>.put(
    () => SignIn(
      _newChallenge(),
      context.preferences,
      knownContact: context.session.account?.email,
      onSignedIn: (user) async {
        final session = context.session;
        if (user?.id != session.account?.id) {
          // Another account signed in. The page must not mix the two.
          await session.restore();
          return;
        }
        session.auth.clearCredentials();
        _step.value = _after == 'link' ? 'link' : '';
        _after = '';
        _reload();
      },
    ),
    builder: (context, signIn) => SignInForm(
      signIn,
      title: context.t('Confirm it is you', 'Confirmez votre identité'),
      detail: context.t(
        'Changing how you sign in needs a fresh code.',
        'La modification de vos accès demande un nouveau code.',
      ),
      after: TextButton(onPressed: _close, child: Text(context.t('Cancel', 'Annuler'))),
    ),
  );

  Widget _form(
    BuildContext context, {
    required String title,
    required String submit,
    required List<FormItem> items,
    required Future<void> Function(FormValues values) onSubmit,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(title, style: context.type.titleMedium),
      SizedBox(
        height: 330,
        child: PanelForm(
          key: ValueKey(title),
          items: items,
          submit: submit,
          onCancel: _close,
          // Each step chooses the next one itself.
          onDone: () {},
          onSubmit: (values) => context.attempt(() => onSubmit(values)),
        ),
      ),
    ],
  );

  Widget _methods(BuildContext context, _Access access) {
    final t = context.t;
    final auth = context.session.auth;
    Future<void> change(Future<void> Function() work, String done) async {
      final messenger = ScaffoldMessenger.of(context);
      final error = await context.attempt(work);
      if (_step.value == 'confirm') return;
      showToast(messenger, error ?? done, tone: error == null ? Tone.ok : Tone.danger);
      if (error == null) _reload();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          t('How you sign in', 'Vos moyens de connexion'),
          trailing: TextButton.icon(
            onPressed: () => _step.value = 'link',
            icon: const Icon(Icons.add, size: 18),
            label: Text(t('Add', 'Ajouter')),
          ),
        ),
        for (final method in access.methods)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Gap.sm),
            child: Row(
              children: [
                Icon(
                  method['kind'] == 'phone' ? Icons.phone_outlined : Icons.mail_outline,
                  color: context.ed.muted,
                  size: 20,
                ),
                const SizedBox(width: Gap.md),
                Expanded(
                  child: TwoLine(
                    method.s('value'),
                    [
                      if (method.on('messagingPrimary'))
                        t('receives your messages', 'reçoit vos messages'),
                      if (method.on('recoveryEligible'))
                        t('can recover the account', 'peut récupérer le compte'),
                    ].join(' · '),
                  ),
                ),
                Popover(
                  width: 240,
                  anchor: (context, toggle, _) => IconButton(
                    tooltip: t(
                      'Options for ${method.s('value')}',
                      'Options pour ${method.s('value')}',
                    ),
                    onPressed: toggle,
                    icon: const Icon(Icons.more_horiz),
                  ),
                  content: (context, close) {
                    final others = access.methods.where((m) => m.id != method.id);
                    final promote =
                        !method.on('messagingPrimary') &&
                        others.any((m) => m['kind'] == method['kind']);
                    final removable = others.any((m) => m.on('recoveryEligible'));
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (promote)
                          PopoverOption(
                            label: t('Send my messages here', 'Recevoir mes messages ici'),
                            onTap: () {
                              close();
                              change(
                                () => _guard(() => auth.selectMessagingPrimary(method.id), ''),
                                t('Saved.', 'Enregistré.'),
                              );
                            },
                          ),
                        PopoverOption(
                          label: t('Remove', 'Retirer'),
                          detail: removable
                              ? null
                              : t(
                                  'First add another recovery contact.',
                                  'Ajoutez d’abord un autre contact de récupération.',
                                ),
                          onTap: () async {
                            close();
                            if (!removable) return;
                            final session = this.context.session;
                            final sure = await confirm(
                              this.context,
                              title: t(
                                'Remove ${method.s('value')}?',
                                'Retirer ${method.s('value')} ?',
                              ),
                              detail: t(
                                'You will no longer sign in with it. You are signed out now to check your other contact.',
                                'Vous ne pourrez plus vous connecter avec ce contact. Vous serez déconnecté pour vérifier l’autre.',
                              ),
                              action: t('Remove', 'Retirer'),
                              danger: true,
                            );
                            if (!sure) return;
                            await change(() async {
                              await _guard(() => auth.unlinkIdentifier(method.id), '');
                              if (_step.value != 'confirm') await session.restore();
                            }, t('Contact removed.', 'Contact retiré.'));
                          },
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        SectionTitle(t('Authenticator app', 'Application d’authentification')),
        Row(
          children: [
            Expanded(
              child: Text(
                access.authenticator
                    ? t(
                        'On. Each sign-in also asks for its code.',
                        'Activée. Chaque connexion demande aussi son code.',
                      )
                    : t(
                        'Off. Turn it on so a stolen code is not enough to get in.',
                        'Désactivée. Activez-la pour qu’un code volé ne suffise pas.',
                      ),
              ),
            ),
            if (!access.authenticator)
              OutlinedButton(
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  _challenge = _newChallenge();
                  final error = await context.attempt(
                    () => _guard(_challenge.beginTotpEnrollment, 'enroll'),
                  );
                  if (error != null) return showToast(messenger, error, tone: Tone.danger);
                  if (_step.value != 'confirm') _step.value = 'enroll';
                },
                child: Text(t('Turn on', 'Activer')),
              ),
          ],
        ),
      ],
    );
  }
}

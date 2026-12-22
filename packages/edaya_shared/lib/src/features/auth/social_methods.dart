import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'account_security_page.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'login_controller.dart';
import '../invite/pending_invitation_store.dart';
import 'social_google.dart'
    if (dart.library.js_interop) 'social_google_web.dart';

/// Portals opt in explicitly. The API controls provider availability.
class SocialMethods extends StatefulWidget {
  const SocialMethods({
    super.key,
    required this.application,
    required this.auth,
    this.login,
    this.invitation,
    this.onSignOut,
    this.requestCredential,
  });
  final String application;
  final Future<String?> Function(String provider, String nonce)?
  requestCredential;
  final AuthClient auth;
  final LoginController? login;
  final PendingInvitationStore? invitation;
  final Future<void> Function()? onSignOut;
  @override
  State<SocialMethods> createState() => _SocialMethodsState();
}

class _SocialMethodsState extends State<SocialMethods> {
  static const storage = FlutterSecureStorage();
  Map<String, dynamic> config = {};
  bool busy = false;
  String? pending;
  String? deviceKey;
  List<Map<String, dynamic>> contacts = [];
  Future<void> reloadContacts() async {
    final result = await widget.auth.identifiers();
    if (mounted && result.isSuccess) {
      setState(() => contacts = result.data ?? []);
    }
  }

  Future<void> manageContacts() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => const AccountSecurityPage()),
    );
    if (mounted) await reloadContacts();
  }

  bool get profile => widget.login == null;
  String tr(String en, String fr) =>
      Localizations.localeOf(context).languageCode == 'fr' ? fr : en;
  String get storageKey =>
      'edaya_social_${widget.application}_${Uri.parse(widget.auth.baseUrl).origin}';
  Future<Map<String, dynamic>> api(
    String action, [
    Map<String, dynamic> data = const {},
  ]) => widget.auth.social(widget.application, action, {
    ...data,
    'deviceKey': ?deviceKey,
  });

  @override
  void initState() {
    super.initState();
    unawaited(load());
  }

  Future<void> load() async {
    try {
      final next = await api('providers');
      if (!mounted) return;
      if ((next['providers'] as List).isEmpty) return;
      if (!kIsWeb) {
        final key = '${storageKey}_device';
        deviceKey = await storage.read(key: key);
        if (deviceKey == null) {
          final rng = Random.secure();
          deviceKey = base64Url
              .encode(List.generate(32, (_) => rng.nextInt(256)))
              .replaceAll('=', '');
          await storage.write(key: key, value: deviceKey);
        }
      }
      if (!mounted) return;
      setState(() => config = next);
      if (profile) await reloadContacts();
      if (!mounted) return;
      final saved = await storage.read(key: storageKey);
      if (saved == null || !mounted) return;
      final state = await api('resume', {'transaction': saved});
      if (!mounted) return;
      if (!profile &&
          state['invitation'] is String &&
          widget.invitation?.routePath == null) {
        final route = state['invitation'] as String;
        if (route.startsWith('/invite/guardian/')) {
          widget.invitation?.routePath = route;
          widget.invitation?.resumeAfterLogin = true;
        }
      }
      if ([
        'school_link_required',
        'identity_link_required',
      ].contains(state['state'])) {
        await run(() => finish(saved));
      } else if (!profile &&
          [
            'totp_required',
            'enrollment_required',
            'registration_required',
            'account_verified',
            'linked_login',
            'contact_verification_required',
          ].contains(state['state'])) {
        setState(() => pending = saved);
      }
    } on AuthError catch (e) {
      if (e.code == 'reauthentication_required' && mounted) {
        await storage.delete(key: storageKey);
      }
    } catch (_) {
      /* Provider discovery must leave OTP available. */
    }
  }

  Future<void> run(Future<void> Function() work) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await work();
    } catch (e) {
      if (!mounted) return;
      final code = e is AuthError ? e.code : null;
      if (code == 'reauthentication_required' ||
          code == 'identity_unavailable' ||
          code == 'attempts_exhausted') {
        setState(() => pending = null);
        await storage.delete(key: storageKey);
        if (!mounted) return;
      }
      final message = switch (code) {
        'attempts_exhausted' => tr(
          'Too many attempts. Start again later.',
          'Trop de tentatives. Réessayez plus tard.',
        ),
        'invitation_required' => tr(
          'A school invitation is required.',
          'Une invitation scolaire est nécessaire.',
        ),
        'identity_unavailable' => tr(
          'This sign-in method is already linked. Use the linked account or choose another method.',
          'Ce mode de connexion est déjà associé. Utilisez le compte associé ou une autre méthode.',
        ),
        'reauthentication_required' => tr(
          'Sign in again to continue.',
          'Reconnectez-vous pour continuer.',
        ),
        'invalid_code' => tr(
          'Incorrect or expired code.',
          'Code incorrect ou expiré.',
        ),
        _ => tr(
          'Unable to finish. Try again or use your phone or email.',
          'Réessayez ou utilisez votre téléphone ou courriel.',
        ),
      };
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<String?> ask(
    String title, {
    bool input = false,
    bool number = false,
    String? detail,
  }) async {
    if (!mounted) return null;
    String value = '';
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        scrollable: true,
        content: input
            ? TextField(
                autofocus: true,
                decoration: InputDecoration(
                  helperText: detail,
                  helperMaxLines: 4,
                ),
                keyboardType: number
                    ? TextInputType.number
                    : TextInputType.text,
                onChanged: (v) => value = v.trim(),
                onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
              )
            : detail == null
            ? null
            : Text(detail),
        actions: [
          if (number)
            TextButton(
              onPressed: () => Navigator.pop(ctx, '#edit'),
              child: Text(
                tr('Change phone or email', 'Changer de téléphone ou courriel'),
              ),
            ),
          if (number)
            TextButton(
              onPressed: () => Navigator.pop(ctx, '#resend'),
              child: Text(tr('Resend code', 'Renvoyer le code')),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, input ? value : 'yes'),
            child: Text(tr('Continue', 'Continuer')),
          ),
        ],
      ),
    );
  }

  Future<void> cancel(String tx) async {
    if (mounted) setState(() => pending = null);
    await storage.delete(key: storageKey);
    try {
      await api('cancel', {'transaction': tx});
    } on AuthError catch (e) {
      if (e.code != 'reauthentication_required') rethrow;
    }
  }

  Future<void> start(String provider) async {
    final controller = widget.login;
    if (controller != null && !controller.termsReady) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              'Please accept the terms first.',
              'Acceptez les conditions pour continuer.',
            ),
          ),
        ),
      );
      return;
    }
    final old = pending;
    if (old != null) {
      await cancel(old);
    }
    final start = await api('start', {
      'provider': provider,
      'link': profile,
      'invitation': ?widget.invitation?.routePath,
    });
    final tx = start['transaction'] as String;
    final nonce = start['nonce'] as String;
    await storage.write(key: storageKey, value: tx);
    if (!mounted) return;
    final ios = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    final payload = <String, dynamic>{
      'transaction': tx,
      'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
    };
    try {
      if (widget.requestCredential case final request?) {
        final value = await request(provider, nonce);
        if (value == null) return cancel(tx);
        payload[provider == 'google' ? 'idToken' : 'code'] = value;
      } else if (provider == 'google') {
        final token = await googleCredential(
          context,
          config['googleClientId'],
          ios ? config['iosClientId'] as String : null,
          nonce,
        );
        if (token == null) return cancel(tx);
        payload['idToken'] = token;
      } else {
        final state = '${widget.application}.$nonce';
        final apple = await SignInWithApple.getAppleIDCredential(
          scopes: [AppleIDAuthorizationScopes.email],
          nonce: nonce,
          state: state,
          webAuthenticationOptions: ios
              ? null
              : WebAuthenticationOptions(
                  clientId: config['appleClientId'],
                  redirectUri: Uri.parse(config['redirectUri']),
                ),
        );
        if (apple.state != state) return cancel(tx);
        payload['code'] = apple.authorizationCode;
      }
    } on SignInWithAppleAuthorizationException catch (e) {
      await cancel(tx);
      if (e.code == AuthorizationErrorCode.canceled) return;
      rethrow;
    } catch (_) {
      await cancel(tx);
      rethrow;
    }
    final verified = await api('verify', payload);
    if (mounted && !profile) setState(() => pending = tx);
    await advance(tx, verified);
  }

  Future<void> advance(String tx, Map<String, dynamic> data) async {
    if (!mounted) return;
    if (profile) {
      await finish(tx);
      return;
    }
    final login = widget.login!;
    if (data['state'] == 'totp_required' ||
        data['state'] == 'enrollment_required') {
      widget.auth.pendingRecoveryEligible = data['recoveryEligible'] == true;
      widget.auth.pendingStep = data['state'];
      widget.auth.pendingChallenge = data['challenge'];
      await login.finishSocial(
        AuthResult.failure(AuthError(code: data['state'], message: 'MFA')),
        data['returning'] == true ? null : () => afterLogin(tx),
      );
      return;
    }
    if (data['state'] == 'contact_verification_required') {
      String? challenge = data['challenge'];
      String? error;
      while (mounted) {
        if (challenge == null) {
          final value = await ask(
            tr(
              error ?? 'Existing or invited phone or email',
              error ??
                  'Téléphone ou courriel associé au compte ou à l’invitation',
            ),
            input: true,
          );
          if (value == null) return cancel(tx);
          final contact = LoginIdentifier.detect(value);
          if (contact == null) {
            error = tr(
              'Enter a valid email or phone with country code.',
              'Saisissez un courriel ou un numéro avec indicatif.',
            );
            continue;
          }
          error = null;
          final otp = await api('contact/start', {
            'transaction': tx,
            'kind': contact.kind,
            'value': contact.value,
            'locale': tr('en', 'fr'),
          });
          challenge = otp['challenge'] as String;
        }
        final code = await ask(
          tr(
            'Enter the verification code',
            'Saisissez le code de vérification',
          ),
          input: true,
          number: true,
          detail: error,
        );
        if (code == null) return cancel(tx);
        if (code == '#edit') {
          challenge = null;
          error = null;
          continue;
        }
        if (code == '#resend') {
          try {
            final resent = await api('contact/start', {
              'transaction': tx,
              'challenge': challenge,
              'resend': true,
              'locale': tr('en', 'fr'),
            });
            challenge = resent['challenge'] as String;
            error = tr('New code sent.', 'Nouveau code envoyé.');
          } on AuthError catch (e) {
            if (e.code != 'resend_too_soon') rethrow;
            error = tr(
              'Please wait before requesting another code.',
              'Patientez avant de demander un autre code.',
            );
          }
          continue;
        }
        if (code.isEmpty) continue;
        try {
          data = await api('contact/verify', {
            'transaction': tx,
            'challenge': challenge,
            'code': code,
          });
          break;
        } on AuthError catch (e) {
          if (e.code != 'invalid_code') rethrow;
          error = tr(
            'Incorrect or expired code. Try again or resend.',
            'Code incorrect ou expiré. Réessayez ou renvoyez le code.',
          );
        }
      }
    }
    if (!mounted) return;
    final register = data['state'] == 'registration_required';
    if (register &&
        await ask(
              tr('Create your Edaya account?', 'Créer votre compte Edaya ?'),
            ) ==
            null) {
      return cancel(tx);
    }
    if (!mounted || !login.termsReady) return;
    final doc = login.terms.value?.document;
    final result = await widget.auth.socialLogin(
      widget.application,
      tx,
      register: register,
      deviceKey: deviceKey,
      acceptance: login.terms.value?.enforced == true && doc != null
          ? {'version': doc.version, 'locale': doc.locale, 'accepted': true}
          : null,
    );
    if (!mounted) return;
    if (result.error?.code == 'invitation_required') {
      await cancel(tx);
      throw result.error!;
    }
    if (data['state'] == 'linked_login' && result.isSuccess) {
      await storage.delete(key: storageKey);
    }
    await login.finishSocial(
      result,
      data['state'] == 'linked_login' ? null : () => afterLogin(tx),
    );
  }

  Future<void> afterLogin(String tx) async {
    if (!mounted) return;
    try {
      await finish(tx);
    } catch (e) {
      final conflict = e is AuthError && e.code == 'identity_unavailable';
      if (conflict) {
        await storage.delete(key: storageKey);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              conflict
                  ? tr(
                      'Signed in. This method is already linked. Manage your sign-in methods in Profile.',
                      'Connexion réussie. Cette méthode est déjà associée. Gérez vos modes de connexion dans Profil.',
                    )
                  : tr(
                      'Finish linking in Profile.',
                      'Terminez l’association dans Profil.',
                    ),
            ),
          ),
        );
      }
    }
  }

  Future<void> finish(String tx) async {
    final state = await api('resume', {'transaction': tx});
    if (!mounted) return;
    if (state['state'] == 'school_link_required') {
      String? selection = state['selected'];
      if (selection == null) {
        final invitations = state['invitations'] as List;
        if (invitations.isEmpty) {
          throw const AuthError(
            message: 'Invitation',
            code: 'invitation_required',
          );
        }
        final selected = await showDialog<Map>(
          context: context,
          builder: (ctx) => SimpleDialog(
            title: Text(
              tr(
                'Accept a school invitation',
                'Accepter une invitation scolaire',
              ),
            ),
            children: [
              for (final row in invitations)
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(ctx, row),
                  child: Text('${row['schoolName']} · ${row['inviteeName']}'),
                ),
            ],
          ),
        );
        if (selected == null) return cancel(tx);
        selection = selected['id'] as String;
      }
      await api('school', {'transaction': tx, 'invitationId': selection});
      await widget.invitation?.clear();
    } else if (state['state'] != 'identity_link_required') {
      return;
    }
    if (!mounted) return;
    final name = state['provider'] == 'google' ? 'Google' : 'Apple';
    if (await ask(
          tr('Link $name to your account?', 'Associer $name à votre compte ?'),
          detail: state['email'],
        ) ==
        null) {
      return cancel(tx);
    }
    await api('link', {'transaction': tx, 'confirm': true});
    await storage.delete(key: storageKey);
    if (profile && mounted) await load();
  }

  Future<void> remove(String provider, String label) async {
    if (await ask(
          tr(
            'Unlink $label and sign out?',
            'Dissocier $label et se déconnecter ?',
          ),
        ) ==
        null) {
      return;
    }
    await api('unlink', {'provider': provider});
    await widget.onSignOut?.call();
  }

  @override
  Widget build(BuildContext context) {
    final providers = config['providers'] as List? ?? [];
    if (providers.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (profile)
          Text(
            tr('Sign-in methods', 'Modes de connexion'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        if (profile)
          ListTile(
            title: Text(tr('Phone and email', 'Téléphone et courriel')),
            subtitle: Text(
              [
                ...contacts.map((e) => e['value']),
                tr(
                  'Add or manage contacts',
                  'Ajouter ou gérer les coordonnées',
                ),
              ].join('\n'),
            ),
            onTap: busy ? null : manageContacts,
            trailing: const Icon(Icons.chevron_right),
          ),
        if (pending case final String saved)
          TextButton(
            onPressed: busy
                ? null
                : () => run(() async {
                    if (widget.login?.termsReady != true) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            tr(
                              'Please accept the terms first.',
                              'Acceptez les conditions pour continuer.',
                            ),
                          ),
                        ),
                      );
                      return;
                    }
                    await advance(
                      saved,
                      await api('resume', {'transaction': saved}),
                    );
                  }),
            child: Text(tr('Resume sign-in', 'Reprendre la connexion')),
          ),
        for (final p in providers)
          if (p == 'google' || p == 'apple') control(p),
        if (busy) const LinearProgressIndicator(),
        if (!profile) Center(child: Text(tr('or', 'ou'))),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget control(String p) {
    final name = p == 'google' ? 'Google' : 'Apple';
    final link = config['links']?[p];
    if (profile) {
      return ListTile(
        title: Text(name),
        subtitle: link == null
            ? null
            : Text(link['displayEmail'] ?? tr('Linked', 'Associé')),
        trailing: TextButton(
          onPressed: busy
              ? null
              : () => run(() => link == null ? start(p) : remove(p, name)),
          child: Text(
            link == null ? tr('Link', 'Associer') : tr('Unlink', 'Dissocier'),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: OutlinedButton(
        onPressed: busy ? null : () => run(() => start(p)),
        child: Text(tr('Continue with $name', 'Continuer avec $name')),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/errors.dart';
import '../../core/labels.dart';
import '../../core/scope.dart';
import '../../core/session.dart';
import '../../ui/controls.dart';
import '../../ui/crest.dart';
import '../../ui/form.dart';
import '../../ui/lang.dart';
import '../../ui/theme.dart';
import '../../ui/workbench.dart';
import '../shared/people.dart';

/// Every lookup is audited, so nothing here loads by itself and the email never
/// reaches the URL.
class AccountsController extends LevitController with LevitTasksMixin {
  AccountsController(this.session);
  final Session session;

  late final _account = own(LxVar<Json?>(null, isSensitive: true));
  late final _searched = own(LxVar<String?>(null, isSensitive: true));
  late final busy = own(false.lx);
  late final error = own(LxVar<Object?>(null));
  late final revoking = own(false.lx);

  Json? get account => session.can('ACCOUNT_READ') ? _account() : null;
  String? get searched => _searched();

  Future<void> inspect(String email) async {
    if (busy.value) return;
    Levit.batch(() {
      busy.value = true;
      error.value = null;
      _account.value = null;
      _searched.value = null;
      revoking.value = false;
    });
    try {
      final Json? result = await session.change('account.inspect', {
        'email': email,
      }, session.inspectAccount);
      if (isClosed) return;
      Levit.batch(() {
        _account.value = result;
        _searched.value = email;
      });
    } catch (problem) {
      if (!isClosed) error.value = problem;
    } finally {
      if (!isClosed) busy.value = false;
    }
  }

  /// Returns whether the audit entry is still being synchronized.
  Future<bool> revoke(String reason) async {
    final target = _account.value!;
    final Json result = await session.change('account.revoke', {
      'subjectId': target['subjectId'],
      'reason': reason,
    }, session.api.revokeAccountSessions);
    if (!isClosed) _account.value = {...target, 'activeSessions': 0};
    return result['auditProjectionPending'] == true;
  }
}

class AccountsPage extends StatefulWidget {
  const AccountsPage({super.key});

  @override
  State<AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends State<AccountsPage> with LevitStateMixin {
  late final _email = own(TextEditingController());
  late final _invalid = own(false.lx);

  void _submit(AccountsController c) {
    final email = _email.text.trim();
    _invalid.value = !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email);
    if (!_invalid.value) c.inspect(email);
  }

  @override
  Widget build(BuildContext context) => LScopedView<AccountsController>.put(
    () => AccountsController(context.session),
    builder: (context, c) {
      final account = c.account;
      final searched = c.searched;
      final error = c.error();
      final busy = c.busy();
      return Workbench(
        title: context.t('Account lookup', 'Recherche de compte'),
        description: context.t(
          'Check why someone cannot sign in. Every lookup is recorded.',
          'Vérifiez pourquoi une personne ne peut pas se connecter. Chaque recherche est consignée.',
        ),
        scroll: true,
        body: Align(
          alignment: Alignment.topLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _email,
                        autofocus: true,
                        keyboardType: TextInputType.emailAddress,
                        onSubmitted: (_) => _submit(c),
                        decoration: InputDecoration(
                          hintText: context.t(
                            'Verified account email',
                            'Courriel vérifié du compte',
                          ),
                          prefixIcon: const Icon(Icons.alternate_email, size: 19),
                          errorText: _invalid()
                              ? context.t(
                                  'Enter an email address like name@school.org.',
                                  'Saisissez une adresse comme nom@ecole.org.',
                                )
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: Gap.sm),
                    BusyButton(
                      label: context.t('Look up', 'Rechercher'),
                      busy: busy,
                      onPressed: () => _submit(c),
                    ),
                  ],
                ),
                const SizedBox(height: Gap.xl),
                if (error != null)
                  Notice(describeError(error, context.t), tone: Tone.danger, live: true)
                else if (account != null)
                  _AccountCard(c, account)
                else if (searched != null)
                  EmptyState(
                    icon: Icons.person_off_outlined,
                    title: context.t(
                      'No account uses this email',
                      'Aucun compte n’utilise ce courriel',
                    ),
                    detail: context.t(
                      'Check the spelling. The person may sign in with a phone number or another email.',
                      'Vérifiez l’orthographe. La personne utilise peut-être un téléphone ou un autre courriel.',
                    ),
                  ),
              ],
            ),
          ),
        ),
        panel: c.revoking() && account != null
            ? Inspector(
                title: context.t('Sign out everywhere', 'Déconnecter partout'),
                subtitle: Text(account['email'] as String, style: context.type.bodySmall),
                onClose: () async {
                  if (await context.drafts.confirmLeave(context)) c.revoking.value = false;
                },
                scroll: false,
                child: _RevokeForm(c),
              )
            : null,
      );
    },
  );
}

class _RevokeForm extends StatefulWidget {
  const _RevokeForm(this.c);
  final AccountsController c;

  @override
  State<_RevokeForm> createState() => _RevokeFormState();
}

class _RevokeFormState extends State<_RevokeForm> {
  bool _pending = false;

  @override
  Widget build(BuildContext context) => PanelForm(
    danger: true,
    submit: context.t('Sign out everywhere', 'Déconnecter partout'),
    items: [
      NoteItem(
        context.t(
          'Every device signed in to this account must sign in again, at every school it is linked to.',
          'Tous les appareils connectés à ce compte devront se reconnecter, pour toutes ses écoles.',
        ),
        tone: Tone.warn,
      ),
      TextItem.reason(context.t('Reason', 'Motif')),
    ],
    onSubmit: (v) async {
      final t = context.t;
      try {
        _pending = await widget.c.revoke(v['reason']! as String);
        return null;
      } catch (error) {
        return describeError(error, t);
      }
    },
    onCancel: () => widget.c.revoking.value = false,
    onDone: () {
      widget.c.revoking.value = false;
      showToast(
        ScaffoldMessenger.of(context),
        _pending
            ? context.t(
                'Signed out everywhere. The activity entry will appear shortly.',
                'Déconnecté partout. L’activité apparaîtra sous peu.',
              )
            : context.t('Signed out everywhere and recorded.', 'Déconnecté partout et consigné.'),
      );
    },
  );
}

class _AccountCard extends StatelessWidget {
  const _AccountCard(this.c, this.account);
  final AccountsController c;
  final Json account;

  @override
  Widget build(BuildContext context) {
    final sessions = (account['activeSessions'] as num).toInt();
    final totp = account['totpEnabled'] == true;
    final schools = (account['linkedSchoolIds'] as List).cast<String>();
    final status = account['status'] as String;
    return Surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Avatar(label: account['email'] as String, size: 44),
              const SizedBox(width: Gap.md),
              Expanded(child: Text(account['email'] as String, style: context.type.titleLarge)),
              context.status(status),
            ],
          ),
          const SizedBox(height: Gap.sm),
          Facts([
            (
              context.t('Signed-in devices', 'Appareils connectés'),
              sessions == 0 ? context.t('None', 'Aucun') : context.lang.number(sessions),
            ),
            (
              context.t('Authenticator', 'Application d’authentification'),
              totp ? context.t('On', 'Activée') : context.t('Off', 'Désactivée'),
            ),
            (
              context.t('Can sign in with', 'Peut se connecter avec'),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final Json item in (account['identifiers'] as List).cast<Json>())
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            item['kind'] == 'phone' ? Icons.phone_outlined : Icons.mail_outline,
                            size: 16,
                            color: context.ed.muted,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: SelectableText(
                              item['value'] as String,
                              style: context.type.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            (
              context.t('Schools', 'Écoles'),
              schools.isEmpty
                  ? context.t('None', 'Aucune')
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final id in schools)
                          Padding(padding: const EdgeInsets.only(bottom: 6), child: SchoolLink(id)),
                      ],
                    ),
            ),
          ]),
          if (context.session.can('ACCOUNT_SESSIONS_REVOKE')) ...[
            const SizedBox(height: Gap.md),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () => c.revoking.value = true,
                icon: const Icon(Icons.logout, size: 18),
                label: Text(context.t('Sign out everywhere', 'Déconnecter partout')),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

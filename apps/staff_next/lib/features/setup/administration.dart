import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/scope.dart';
import '../shared/list_bench.dart';
import 'setup_trail.dart';

const _touches = ['school-administration'];
const _channels = ['email', 'whatsapp', 'push'];

Future<Json> _ask(Workspace work, String path, [Json body = const {}]) =>
    work.client.requestRoute<Json>('POST', '/core/school-administration/$path', body: body);

String _channel(String key, Translate t) => switch (key) {
  'email' => t('Email', 'Courriel'),
  'whatsapp' => 'WhatsApp',
  'push' => t('Phone notifications', 'Notifications sur le téléphone'),
  _ => key,
};

typedef _Data = ({bool owner, bool active, Json? settings, List<Json> transfers});

/// Rules the school sets for itself, within what the platform allows, and who
/// owns the school.
class AdministrationPage extends StatelessWidget {
  const AdministrationPage({super.key});

  static Future<_Data> _read(Workspace work) async {
    final state = await _ask(work, 'support/context');
    final owner = state.on('isOwner'), active = state.on('active');
    final (settings, transfers) = await (
      active && work.canManageSchool ? _ask(work, 'preferences/get') : Future<Json?>.value(),
      active && owner
          ? _ask(work, 'ownership/list').then((r) => r.list('items'))
          : Future.value(const <Json>[]),
    ).wait;
    return (owner: owner, active: active, settings: settings, transfers: transfers);
  }

  @override
  Widget build(BuildContext context) => BenchScope(
    base: '/configuration/school-preferences',
    builder: (context, bench) {
      final t = context.t;
      final work = context.work;
      final title = t('Preferences and ownership', 'Préférences et propriété');
      return Reads<_Data>(
        topics: _touches,
        load: () => _read(work),
        waiting: Workbench(title: title, above: const SetupTrail(), body: const LoadingState()),
        builder: (context, data) {
          final settings = data.settings;
          return Workbench(
            title: title,
            above: const SetupTrail(),
            scroll: true,
            onClosePanel: bench.endAction,
            panel: switch (bench.action) {
              'preferences' when settings != null => _preferencesForm(context, bench, settings),
              'channels' when settings != null && data.owner => _channelsForm(
                context,
                bench,
                settings,
              ),
              'transfer' when data.owner && data.active => _transferForm(context, bench),
              _ => null,
            },
            body: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: Gap.lg,
                children: [
                  if (!data.active)
                    Notice(
                      t(
                        'Access to this school is suspended. Contact support.',
                        'L’accès à cette école est suspendu. Contactez l’assistance.',
                      ),
                      tone: Tone.warn,
                    ),
                  if (settings != null) ...[
                    _preferences(context, bench, settings),
                    _delivery(context, bench, settings, data.owner),
                  ],
                  if (data.active)
                    data.owner
                        ? _ownership(context, bench, data.transfers)
                        : Surface(
                            child: Text(
                              t(
                                'Only the owner can hand the school over.',
                                'Seul le propriétaire peut transférer l’école.',
                              ),
                            ),
                          ),
                ],
              ),
            ),
          );
        },
      );
    },
  );

  Widget _head(BuildContext context, String title, {String? action, VoidCallback? onTap}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: Gap.sm),
        child: Row(
          children: [
            Expanded(child: Text(title, style: context.type.titleMedium)),
            if (onTap != null) TextButton(onPressed: onTap, child: Text(action!)),
          ],
        ),
      );

  Widget _preferences(BuildContext context, Bench bench, Json settings) {
    final t = context.t;
    final now = settings.obj('effective');
    String on(String key) => now.on(key) ? t('On', 'Activé') : t('Off', 'Désactivé');
    return Surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _head(
            context,
            t('Accounts', 'Comptes'),
            action: t('Edit', 'Modifier'),
            onTap: () => bench.act('preferences'),
          ),
          Facts([
            (
              t('Invite people as soon as they are added', 'Inviter dès l’ajout d’une personne'),
              on('automaticInvitations'),
            ),
            (
              t('Quick sign-in codes for teachers', 'Codes de connexion rapide des enseignants'),
              on('teacherCodes'),
            ),
            if (now.n('profilePhotoMaxBytes') case final size?)
              (
                t('Largest photo', 'Taille maximale d’une photo'),
                t('${(size / 1024).round()} KB', '${(size / 1024).round()} Ko'),
              ),
          ], labelWidth: 300),
        ],
      ),
    );
  }

  Widget _delivery(BuildContext context, Bench bench, Json settings, bool owner) {
    final t = context.t;
    final now = settings.obj('effective');
    final allowed = (now['allowedChannels'] as List? ?? const []).toSet();
    final config = now['notifications'] as Json?;
    final on = (config?['enabled'] as List? ?? const []).toSet();
    return Surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _head(
            context,
            t('How messages leave the app', 'Comment les messages sortent de l’application'),
            action: t('Edit', 'Modifier'),
            onTap: owner ? () => bench.act('channels') : null,
          ),
          Text(
            settings.obj('preferences')['notifications'] == null
                ? t(
                    'The owner has not chosen yet, so the platform’s usual rules apply.',
                    'Le propriétaire n’a pas encore choisi : les règles habituelles de la plateforme s’appliquent.',
                  )
                : config?['preferred'] == null
                ? t(
                    'Messages stay in the app’s inbox.',
                    'Les messages restent dans la boîte de réception.',
                  )
                : t(
                    'When the usual way does not work, the message stays in the app’s inbox.',
                    'Si le canal habituel ne fonctionne pas, le message reste dans la boîte de réception.',
                  ),
            style: context.type.bodySmall,
          ),
          const SizedBox(height: Gap.sm),
          Facts([
            for (final key in _channels)
              (
                _channel(key, t),
                !allowed.contains(key)
                    ? t('Not offered by the platform', 'Non proposé par la plateforme')
                    : config == null
                    ? t('Allowed', 'Autorisé')
                    : config['preferred'] == key
                    ? t('Usual way', 'Canal habituel')
                    : on.contains(key)
                    ? t('Allowed', 'Autorisé')
                    : t('Off', 'Désactivé'),
              ),
          ], labelWidth: 300),
        ],
      ),
    );
  }

  Widget _ownership(BuildContext context, Bench bench, List<Json> transfers) {
    final t = context.t;
    final lang = context.lang;
    return Surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _head(
            context,
            t('Owner of the school', 'Propriétaire de l’école'),
            action: t('Hand the school over', 'Transférer l’école'),
            onTap: () => bench.act('transfer'),
          ),
          Text(t('You own this school.', 'Vous êtes propriétaire de cette école.')),
          for (final row in transfers) ...[
            const Divider(height: Gap.xl),
            Wrap(
              spacing: Gap.md,
              runSpacing: Gap.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 280,
                  child: TwoLine(
                    row.s('email'),
                    [
                      switch (row['delivery']) {
                        'sent' => t('email sent', 'courriel envoyé'),
                        'queued' => t('email on its way', 'courriel en route'),
                        'failed' => t('email not sent', 'courriel non envoyé'),
                        'uncertain' => t('email maybe not sent', 'envoi du courriel incertain'),
                        _ => '',
                      },
                      if (row['status'] == 'pending')
                        t(
                          'valid until ${lang.dateTime(row.opt('expiresAt'))}',
                          'valable jusqu’au ${lang.dateTime(row.opt('expiresAt'))}',
                        ),
                    ].where((part) => part.isNotEmpty).join(' · '),
                  ),
                ),
                switch (row['status']) {
                  'pending' => StatusPill(t('Waiting', 'En attente'), tone: Tone.warn),
                  'consumed' => StatusPill(t('Accepted', 'Acceptée'), tone: Tone.ok),
                  'expired' => StatusPill(t('Expired', 'Expirée')),
                  _ => StatusPill(t('Cancelled', 'Annulée')),
                },
                if (row['status'] == 'pending') ...[
                  TextButton(
                    onPressed: () => _act(context, row, 'resend'),
                    child: Text(t('Send again', 'Renvoyer')),
                  ),
                  TextButton(
                    onPressed: () => _act(context, row, 'revoke'),
                    child: Text(t('Cancel the invitation', 'Annuler l’invitation')),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _act(BuildContext context, Json row, String action) async {
    final t = context.t;
    final work = context.work;
    final session = context.session;
    final again = action == 'resend';
    final sure = await confirm(
      context,
      title: again
          ? t('Send the invitation again?', 'Renvoyer l’invitation ?')
          : t('Cancel the invitation?', 'Annuler l’invitation ?'),
      detail: again
          ? t(
              '${row['email']} gets a new link. The previous one stops working.',
              '${row['email']} reçoit un nouveau lien. Le précédent ne fonctionne plus.',
            )
          : t(
              'The link sent to ${row['email']} stops working at once.',
              'Le lien envoyé à ${row['email']} cesse aussitôt de fonctionner.',
            ),
      action: again
          ? t('Send again', 'Renvoyer')
          : t('Cancel the invitation', 'Annuler l’invitation'),
      danger: !again,
    );
    if (!sure || !context.mounted) return;
    await runNow(context, () async {
      await _ask(work, 'ownership/act', {
        'id': row.id,
        'revision': row['revision'],
        'action': action,
        'requestId': session.idFor('ownership-${row.id}-${row['revision']}-$action'),
      });
      session.touch(_touches);
    }, done: t('Done.', 'C’est fait.'));
  }

  Widget _preferencesForm(BuildContext context, Bench bench, Json settings) {
    final t = context.t;
    final work = context.work;
    final session = context.session;
    final held = settings.obj('preferences');
    final choices = {
      'inherit': t('As the platform decides', 'Selon la plateforme'),
      'true': t('On, when allowed', 'Activé, si autorisé'),
      'false': t('Off', 'Désactivé'),
    };
    return FormPanel.on(
      bench,
      title: t('Accounts', 'Comptes'),
      submit: t('Save', 'Enregistrer'),
      done: t('Saved.', 'Enregistré.'),
      allowUnchanged: false,
      items: [
        ChoiceItem(
          'automaticInvitations',
          t('Invite people as soon as they are added', 'Inviter dès l’ajout d’une personne'),
          initial: '${held['automaticInvitations'] ?? 'inherit'}',
          options: choices,
        ),
        ChoiceItem(
          'teacherCodes',
          t('Quick sign-in codes for teachers', 'Codes de connexion rapide des enseignants'),
          initial: '${held['teacherCodes'] ?? 'inherit'}',
          options: choices,
        ),
      ],
      onSubmit: (values) async {
        await _ask(work, 'preferences/update', {
          'revision': settings['revision'],
          'preferences': {
            for (final key in const ['automaticInvitations', 'teacherCodes'])
              key: bool.tryParse(values.s(key)),
          },
          'requestId': session.idFor('preferences-${values[PanelForm.identity]}-$values'),
        });
        session.touch(_touches);
      },
    );
  }

  Widget _channelsForm(BuildContext context, Bench bench, Json settings) {
    final t = context.t;
    final work = context.work;
    final session = context.session;
    final allowed = {
      for (final key in (settings.obj('effective')['allowedChannels'] as List? ?? const [])) '$key',
    };
    final held = settings.obj('preferences');
    final saved = held['notifications'] as Json?;
    // Nothing chosen yet means every channel. A channel this page does not
    // show keeps its value.
    final on =
        (saved?['enabled'] as List?)?.cast<String>() ??
        [..._channels, if (!allowed.contains('sms')) 'sms'];
    final locked = saved?.opt('preferred');
    final offered = [
      for (final key in _channels)
        if (allowed.contains(key)) key,
    ];
    return FormPanel.on(
      bench,
      title: t('How messages leave the app', 'Comment les messages sortent de l’application'),
      submit: t('Save', 'Enregistrer'),
      done: t('Saved.', 'Enregistré.'),
      allowUnchanged: false,
      items: [
        if (offered.isEmpty)
          NoteItem(
            t(
              'The platform offers no channel to this school yet.',
              'La plateforme ne propose encore aucun canal à cette école.',
            ),
          ),
        for (final key in offered) ToggleItem(key, _channel(key, t), initial: on.contains(key)),
        ChoiceItem(
          'preferred',
          t('Usual way', 'Canal habituel'),
          initial: locked ?? '',
          options: {
            '': t('Inbox only', 'Boîte de réception uniquement'),
            for (final key in offered) key: _channel(key, t),
            if (locked != null && !offered.contains(locked))
              locked: t(
                '${_channel(locked, t)} (not offered now)',
                '${_channel(locked, t)} (non proposé actuellement)',
              ),
          },
          help: t(
            'If it does not work for someone, the message stays in their inbox.',
            'S’il ne fonctionne pas pour une personne, le message reste dans sa boîte de réception.',
          ),
        ),
      ],
      onSubmit: (values) async {
        final preferred = values.opt('preferred');
        final usable = [
          for (final key in offered)
            if (values[key] == true) key,
        ];
        if (preferred != null && offered.contains(preferred) && !usable.contains(preferred)) {
          throw Refusal(
            t(
              'The usual way must be one of the channels that are on.',
              'Le canal habituel doit être l’un des canaux activés.',
            ),
          );
        }
        if (preferred == null && usable.isNotEmpty) {
          throw Refusal(
            t(
              'Choose the usual way, or turn every channel off.',
              'Choisissez le canal habituel, ou désactivez tous les canaux.',
            ),
          );
        }
        await _ask(work, 'preferences/update', {
          'revision': settings['revision'],
          'preferences': {
            for (final key in const ['automaticInvitations', 'teacherCodes']) key: held[key],
            'notifications': {
              'enabled': [
                for (final key in {...on, ..._channels})
                  if (offered.contains(key) ? values[key] == true : on.contains(key)) key,
              ],
              'preferred': preferred,
            },
          },
          'requestId': session.idFor('channels-${values[PanelForm.identity]}-$values'),
        });
        session.touch(_touches);
      },
    );
  }

  Widget _transferForm(BuildContext context, Bench bench) {
    final t = context.t;
    final work = context.work;
    final session = context.session;
    return FormPanel.on(
      bench,
      title: t('Hand the school over', 'Transférer l’école'),
      submit: t('Send the invitation', 'Envoyer l’invitation'),
      done: t('Invitation sent.', 'Invitation envoyée.'),
      danger: true,
      items: [
        NoteItem(
          t(
            'The new owner takes over when they accept the email. You then lose access to this school, unless you keep it below. A new invitation replaces one still waiting.',
            'Le nouveau propriétaire prend la main dès qu’il accepte le courriel. Vous perdez alors l’accès à cette école, sauf si vous le conservez ci-dessous. Une nouvelle invitation remplace celle en attente.',
          ),
          tone: Tone.warn,
        ),
        TextItem(
          'email',
          t('Email of the new owner', 'Courriel du nouveau propriétaire'),
          kind: TextInputType.emailAddress,
          check: (text) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text.trim())
              ? null
              : t('Check this address.', 'Vérifiez cette adresse.'),
        ),
        ChoiceItem(
          'locale',
          t('Language of the email', 'Langue du courriel'),
          initial: context.lang.code,
          options: const {'fr': 'Français', 'en': 'English'},
        ),
        ToggleItem(
          'keep',
          t('Keep my staff access afterwards', 'Conserver ensuite mon accès au personnel'),
        ),
      ],
      onSubmit: (values) async {
        await _ask(work, 'ownership/start', {
          'email': values.s('email'),
          'locale': values['locale'],
          'retainOutgoingStaff': values['keep'] == true,
          'requestId': session.idFor('ownership-${values[PanelForm.identity]}-$values'),
        });
        session.touch(_touches);
      },
    );
  }
}

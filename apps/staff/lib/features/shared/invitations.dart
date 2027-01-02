import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../core/clock.dart';
import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/school_today.dart';
import '../../core/scope.dart';
import 'list_bench.dart';
import 'people.dart';

bool invites(Workspace work) =>
    work.scopes('ACCESS_CONTROL_MANAGE').whereType<SchoolGrantScope>().isNotEmpty;

const _open = {'pending', 'reissue_required'};

/// How someone gets into the app: linked, invited or neither.
class AccountAccess extends StatelessWidget {
  const AccountAccess({super.key, required this.bench, required this.kind, required this.row});
  final Bench bench;
  final String kind;
  final Json row;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final work = context.work;
    final linked = row.opt('subjectId') != null;
    return SectionCard(
      t('App access', 'Accès à l’application'),
      children: [
        if (linked)
          Text(t('Uses their own account.', 'Utilise son propre compte.'))
        else if (!invites(work))
          Text(t('No account yet.', 'Pas encore de compte.'))
        else
          Reads<List<Json>>(
            key: ValueKey((kind, row.id)),
            topics: const ['invitations'],
            load: () => work.client.accountInvitations.listAll({'kind': kind, 'targetId': row.id}),
            builder: (context, all) {
              final waiting = all.where((i) => _open.contains(i['status'])).firstOrNull;
              if (waiting == null) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t(
                        'No account yet. An invitation lets them create one or use the one they have.',
                        'Pas encore de compte. Une invitation permet d’en créer un ou d’utiliser le sien.',
                      ),
                      style: context.type.bodySmall,
                    ),
                    const SizedBox(height: Gap.sm),
                    FilledButton.tonal(
                      onPressed: () => bench.act('invite'),
                      child: Text(t('Invite', 'Inviter')),
                    ),
                  ],
                );
              }
              final delivery = waiting.opt('deliveryStatus');
              final ends = waiting.at('expiresAt');
              final expired = ends != null && !ends.isAfter(now());
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Notice(
                    [
                      t(
                        'Invited at ${waiting['contactValue']}',
                        'Invitation envoyée à ${waiting['contactValue']}',
                      ),
                      if (waiting['lastSentAt'] != null)
                        context.lang.dateTime(schoolTime(work, waiting.opt('lastSentAt'))),
                      switch (delivery) {
                        'failed' => t('It did not arrive.', 'Elle n’est pas arrivée.'),
                        'uncertain' => t(
                          'We cannot tell whether it arrived.',
                          'Impossible de savoir si elle est arrivée.',
                        ),
                        _ when waiting['status'] == 'reissue_required' => t(
                          'It must be sent again.',
                          'Elle doit être renvoyée.',
                        ),
                        _ when expired => t(
                          'It expired on ${context.lang.date(waiting.day('expiresAt'))}. Send it again.',
                          'Elle a expiré le ${context.lang.date(waiting.day('expiresAt'))}. Renvoyez-la.',
                        ),
                        _ => t(
                          'Valid until ${context.lang.date(waiting.day('expiresAt'))}.',
                          'Valable jusqu’au ${context.lang.date(waiting.day('expiresAt'))}.',
                        ),
                      },
                    ].join(' · '),
                    tone:
                        delivery == 'failed' ||
                            delivery == 'uncertain' ||
                            expired ||
                            waiting['status'] == 'reissue_required'
                        ? Tone.warn
                        : Tone.info,
                  ),
                  const SizedBox(height: Gap.sm),
                  Wrap(
                    spacing: Gap.sm,
                    children: [
                      OutlinedButton(
                        onPressed: () => bench.act('invite', on: waiting.id),
                        child: Text(t('Send again', 'Renvoyer')),
                      ),
                      TextButton(
                        onPressed: () => _revoke(context, waiting),
                        child: Text(t('Withdraw', 'Retirer l’invitation')),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
      ],
    );
  }

  Future<void> _revoke(BuildContext context, Json invitation) async {
    final t = context.t;
    final sure = await confirm(
      context,
      title: t('Withdraw this invitation?', 'Retirer cette invitation ?'),
      detail: t(
        'The link already sent stops working.',
        'Le lien déjà envoyé cesse de fonctionner.',
      ),
      action: t('Withdraw', 'Retirer'),
      danger: true,
    );
    if (!sure || !context.mounted) return;
    await runNow(
      context,
      () => context.session.run(
        'revoke-account-invitation',
        {'invitationId': invitation.id},
        touches: const ['invitations'],
      ),
      done: t('Invitation withdrawn.', 'Invitation retirée.'),
    );
  }
}

/// Sends an invitation, or the same one again to another contact.
class InviteForm extends StatelessWidget {
  const InviteForm({super.key, required this.bench, required this.kind, required this.row});
  final Bench bench;
  final String kind;
  final Json row;

  @override
  Widget build(BuildContext context) {
    final work = context.work;
    return FormRead<(Json, Json?)>(
      bench,
      load: () async {
        final (methods, sent) = await (
          work.client.runQuery('get-invitation-phone-options', const {}),
          bench.subject == null
              ? Future.value(const <Json>[])
              : work.client.accountInvitations.listAll({'kind': kind, 'targetId': row.id}),
        ).wait;
        return (methods, sent.where((i) => i.id == bench.subject).firstOrNull);
      },
      builder: (context, data) {
        final t = context.t;
        final (options, sent) = data;
        final whatsapp = options.strings('methods').contains('whatsapp');
        final channels = {
          if (options['email'] != false) 'email': t('Email', 'Courriel'),
          if (whatsapp) 'phone': 'WhatsApp',
        };
        final preferred =
            sent?.opt('contactChannel') ??
            (row.opt('email') != null || !whatsapp ? 'email' : 'phone');
        return FormPanel.on(
          bench,
          title: sent == null
              ? t('Invite to the app', 'Inviter dans l’application')
              : t('Send the invitation again', 'Renvoyer l’invitation'),
          subtitle: Text(personName(row)),
          submit: sent == null
              ? t('Send invitation', 'Envoyer l’invitation')
              : t('Send again', 'Renvoyer'),
          done: t('Invitation sent.', 'Invitation envoyée.'),
          items: [
            if (channels.isEmpty)
              NoteItem(
                t(
                  'This server cannot send invitations right now.',
                  'Ce serveur ne peut pas envoyer d’invitation pour le moment.',
                ),
                tone: Tone.warn,
              ),
            ChoiceItem(
              'channel',
              t('Send by', 'Envoyer par'),
              initial: channels.containsKey(preferred) ? preferred : channels.keys.firstOrNull,
              options: channels,
            ),
            TextItem(
              'email',
              t('Email address', 'Adresse courriel'),
              initial: sent?['contactChannel'] == 'email'
                  ? sent!.s('contactValue')
                  : row.s('email'),
              kind: TextInputType.emailAddress,
              check: checkEmail(t),
              when: (v) => v['channel'] == 'email',
            ),
            TextItem(
              'phone',
              t('Phone number', 'Numéro de téléphone'),
              initial: sent?['contactChannel'] == 'phone'
                  ? sent!.s('contactValue')
                  : row.s('phone'),
              kind: TextInputType.phone,
              hint: '+225 07 00 00 00 00',
              when: (v) => v['channel'] == 'phone',
            ),
            ChoiceItem(
              'locale',
              t('Language of the message', 'Langue du message'),
              initial: context.lang.code,
              options: const {'fr': 'Français', 'en': 'English'},
            ),
          ],
          onSubmit: (values) async {
            final phone = values['channel'] == 'phone';
            final contact = values.s(phone ? 'phone' : 'email');
            if (phone) {
              final allowed = await work.client.runQuery('get-invitation-phone-options', {
                'destination': contact,
              });
              if (!allowed.strings('methods').contains('whatsapp')) {
                throw Refusal(
                  t(
                    'WhatsApp cannot reach this number. Use an email address.',
                    'WhatsApp ne peut pas joindre ce numéro. Utilisez une adresse courriel.',
                  ),
                );
              }
            }
            if (!context.mounted) return;
            final body = {
              'locale': values['locale'],
              'contactChannel': values['channel'],
              if (phone) 'phoneMethod': 'whatsapp',
            };
            await (sent == null
                ? context.session.run(
                    'send-account-invitation',
                    {'kind': kind, 'targetId': row.id, ...body, 'contactValue': contact},
                    touches: const ['invitations'],
                  )
                : context.session.run(
                    'resend-account-invitation',
                    {
                      'invitationId': sent.id,
                      ...body,
                      if (contact != sent['contactValue']) 'contactValue': contact,
                    },
                    touches: const ['invitations'],
                  ));
          },
        );
      },
    );
  }
}

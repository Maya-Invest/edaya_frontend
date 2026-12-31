import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/shell.dart';
import '../../core/errors.dart';
import '../../core/scope.dart';
import '../../core/session.dart';
import '../shared/peeks.dart';
import '../shared/people.dart';
import 'security.dart';

/// Everything about the person signed in, on one page.
class AccountPage extends StatelessWidget {
  const AccountPage({super.key, this.section});

  /// The part an old link asked for.
  final String? section;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final security = Surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t('Sign-in and security', 'Connexion et sécurité'), style: context.type.titleMedium),
          const SizedBox(height: Gap.sm),
          const SecurityPanel(),
        ],
      ),
    );
    return Workbench(
      title: t('My account', 'Mon compte'),
      scroll: true,
      body: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Gap.lg,
            children: [
              if (section == 'security') security,
              const _Me(),
              const _MessageLanguage(),
              const Surface(child: PreferenceControls()),
              if (section != 'security') security,
            ],
          ),
        ),
      ),
    );
  }
}

/// Stops a change when the browser is now signed in as someone else.
Future<void> verifySameAccount(Session session) async {
  final work = session.desk;
  final found = await session.auth.getSession();
  if (found.error != null) throw found.error!;
  if (found.data?.user.id != work.account.id || !identical(session.work, work)) {
    await session.restore();
    throw const Refusal('Session changed');
  }
}

class _Me extends StatefulWidget {
  const _Me();
  @override
  State<_Me> createState() => _MeState();
}

class _MeState extends State<_Me> with LevitStateMixin {
  late final _editing = own(false.lx);

  @override
  Widget build(BuildContext context) {
    final work = context.work;
    final t = context.t;
    return Surface(
      child: Reads<Json>(
        topics: const ['me', 'staff'],
        load: () => work.client.staffMembers.get(work.member.actor),
        builder: (context, me) {
          final owner = me['subjectId'] != null && me['subjectId'] == work.school['ownerSubjectId'];
          final linked = me.opt('subjectId') != null;
          final photo =
              linked && work.scopes('STAFF_MANAGE').whereType<SchoolGrantScope>().isNotEmpty;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Portrait(me, size: 56),
                  const SizedBox(width: Gap.lg),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(personName(me), style: context.type.titleLarge),
                        Text(
                          '${roleName(owner ? 'owner' : me.opt('profileRole'), t)} · ${work.member.label}',
                          style: context.type.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (photo)
                    OutlinedButton(
                      onPressed: () {
                        final session = context.session;
                        changePhoto(
                          context,
                          kind: 'staff',
                          actor: me.id,
                          save: (path) async {
                            await verifySameAccount(session);
                            await session.run(
                              'update-staff-member-profile',
                              {'staffId': me.id, 'photoUrl': path},
                              touches: const ['me', 'staff'],
                            );
                          },
                        );
                      },
                      child: Text(t('Change photo', 'Changer la photo')),
                    ),
                ],
              ),
              SectionTitle(
                t('Where school alerts reach me', 'Où je reçois les alertes de l’école'),
              ),
              if (!linked)
                Text(
                  t(
                    'Your account is not linked to a staff record, so this school cannot send you alerts.',
                    'Votre compte n’est lié à aucune fiche du personnel. L’école ne peut pas vous envoyer d’alertes.',
                  ),
                )
              else
                LWatch(
                  () => _editing()
                      ? SizedBox(height: 290, child: _contactForm(context, me))
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Facts([
                              (
                                t('Email', 'Courriel'),
                                me.opt('notificationEmail') ??
                                    t(
                                      '${work.account.email.ifEmpty(me.s('email').ifEmpty('—'))} (sign-in address)',
                                      '${work.account.email.ifEmpty(me.s('email').ifEmpty('—'))} (adresse de connexion)',
                                    ),
                              ),
                              (
                                t('Phone', 'Téléphone'),
                                me.opt('notificationPhone') ?? t('None', 'Aucun'),
                              ),
                              (t('In the app', 'Dans l’application'), t('Always', 'Toujours')),
                            ]),
                            const SizedBox(height: Gap.md),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: OutlinedButton(
                                onPressed: () => _editing.value = true,
                                child: Text(t('Change', 'Modifier')),
                              ),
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

  Widget _contactForm(BuildContext context, Json me) {
    final t = context.t;
    final session = context.session;
    return PanelForm(
      submit: t('Save', 'Enregistrer'),
      onCancel: () => _editing.value = false,
      onDone: () => _editing.value = false,
      items: [
        TextItem(
          'email',
          t('Another email address', 'Autre adresse courriel'),
          initial: me.s('notificationEmail'),
          required: false,
          kind: TextInputType.emailAddress,
          help: t(
            'Leave it empty to use your sign-in address.',
            'Laissez vide pour utiliser votre adresse de connexion.',
          ),
          check: checkEmail(t),
        ),
        TextItem(
          'phone',
          t('Phone', 'Téléphone'),
          initial: me.s('notificationPhone'),
          required: false,
          kind: TextInputType.phone,
        ),
      ],
      onSubmit: (values) => context.attempt(() async {
        await verifySameAccount(session);
        await session.run(
          'update-notification-contact',
          {'notificationEmail': values.opt('email'), 'notificationPhone': values.opt('phone')},
          touches: const ['me'],
        );
      }),
    );
  }
}

class _MessageLanguage extends StatelessWidget {
  const _MessageLanguage();

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final session = context.session;
    return Surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t('Language of my messages', 'Langue de mes messages'),
            style: context.type.titleMedium,
          ),
          const SizedBox(height: 2),
          Text(
            t(
              'Emails and texts from EDAYA, for every school on this account.',
              'Courriels et SMS d’EDAYA, pour toutes les écoles de ce compte.',
            ),
            style: context.type.bodySmall,
          ),
          const SizedBox(height: Gap.md),
          Reads<(String?,)>(
            topics: const ['message-language'],
            load: () async {
              final found = await session.auth.notificationLanguage();
              if (found.error != null) throw found.error!;
              return (found.data,);
            },
            builder: (context, choice) => Segmented<String>(
              label: t('Language of my messages', 'Langue de mes messages'),
              value: choice.$1 ?? '',
              options: {'': t('As the school', 'Comme l’école'), 'fr': 'Français', 'en': 'English'},
              onChanged: (value) async {
                final messenger = ScaffoldMessenger.of(context);
                final error = await context.attempt(() async {
                  await verifySameAccount(session);
                  final saved = await session.auth.selectNotificationLanguage(
                    value.isEmpty ? null : value,
                  );
                  if (saved.error != null) throw saved.error!;
                  session.touch(const ['message-language']);
                });
                showToast(
                  messenger,
                  error ?? t('Language saved.', 'Langue enregistrée.'),
                  tone: error == null ? Tone.neutral : Tone.danger,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/labels.dart';
import '../../core/listing.dart';
import '../../core/models.dart';
import '../../core/scope.dart';
import '../../ui/controls.dart';
import '../../ui/form.dart';
import '../../ui/lang.dart';
import '../../ui/records.dart';
import '../../ui/theme.dart';
import '../../ui/workbench.dart';
import '../shared/listing_bench.dart';
import '../shared/people.dart';

class InvitationsController extends ListingController<Invitation> {
  InvitationsController(super.session, super.nav) : super(path: '/invitations');

  @override
  String idOf(Invitation item) => item.id;

  @override
  Future<ListPage<Invitation>> load(Map<String, String> query, int offset) async {
    final result = await session.api.listCreationInvitations({
      'offset': offset,
      'limit': pageSize + 1,
      if (query['q'] case final q? when q.isNotEmpty) 'search': q,
    });
    return probe([for (final row in result.items) Invitation(row)], offset);
  }

  Future<void> issue(String email, String locale) => session.change('invitation.issue', {
    'email': email,
    'locale': locale,
  }, session.api.issueCreationInvitation);

  Future<void> transition(Invitation row, String action) => session.change('invitation.$action', {
    'id': row.id,
    'revision': row.revision,
    'action': action,
  }, session.api.actCreationInvitation);
}

class InvitationsPage extends StatelessWidget {
  const InvitationsPage({super.key});

  @override
  Widget build(BuildContext context) => LScopedView<InvitationsController>.put(
    () => InvitationsController(context.session, context.nav),
    autoWatch: false,
    builder: (context, c) => ListingBench<Invitation>(
      controller: c,
      title: context.t('Creation invitations', 'Invitations de création'),
      description: context.t(
        'Each invitation lets one person create one school in the school app.',
        'Chaque invitation permet à une personne de créer une école dans l’application école.',
      ),
      actions: (context, _) => [
        if (context.session.can('INVITATION_MANAGE'))
          FilledButton.icon(
            onPressed: c.create,
            icon: const Icon(Icons.forward_to_inbox_outlined, size: 18),
            label: Text(context.t('Invite by email', 'Inviter par courriel')),
          ),
      ],
      filters: (context) => [
        SearchField(
          hint: context.t('Recipient email', 'Courriel du destinataire'),
          value: c.filter('q'),
          onChanged: (value) => c.setFilter({'q': value}),
        ),
      ],
      emptyTitle: context.t('No invitations sent yet', 'Aucune invitation envoyée'),
      emptyDetail: context.t(
        'Invite someone by email to create their school.',
        'Invitez une personne par courriel à créer son école.',
      ),
      emptyIcon: Icons.forward_to_inbox_outlined,
      labelOf: (row) => '${row.email}, ${context.word(row.state)}',
      columns: [
        Col(
          label: context.t('Recipient', 'Destinataire'),
          flex: 4,
          cell: (context, row) => TwoLine(
            row.email,
            context.t(
              'Sent ${context.lang.ago(row.createdAt)}',
              'Envoyée ${context.lang.ago(row.createdAt)}',
            ),
          ),
        ),
        Col(
          label: context.t('Email delivery', 'Envoi du courriel'),
          width: 150,
          from: 680,
          cell: (context, row) => context.status(row.delivery),
        ),
        Col(
          label: context.t('Expires', 'Expiration'),
          width: 116,
          from: 560,
          cell: (context, row) => Cell(context.lang.date(row.expiresAt)),
        ),
        Col(
          label: context.t('Status', 'État'),
          width: 124,
          cell: (context, row) => context.status(row.state),
        ),
      ],
      panel: (context, row, action) {
        if (action == 'create') return _InviteForm(c);
        if (row == null) return null;
        if (action == 'resend' || action == 'revoke') return _ActForm(c, row, action!);
        return _InvitationProfile(c, row);
      },
    ),
  );
}

class _InvitationProfile extends StatelessWidget {
  const _InvitationProfile(this.c, this.row);
  final InvitationsController c;
  final Invitation row;

  @override
  Widget build(BuildContext context) => Inspector(
    key: ValueKey(row.id),
    title: row.email,
    status: [context.status(row.state)],
    onClose: c.close,
    actions: [
      if (row.status == 'pending' && context.session.can('INVITATION_MANAGE')) ...[
        OutlinedButton(
          onPressed: () => c.act('resend'),
          child: Text(context.t('Send again', 'Renvoyer')),
        ),
        TextButton(onPressed: () => c.act('revoke'), child: Text(context.t('Revoke', 'Révoquer'))),
      ],
    ],
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (row.failure != null)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.sm),
            child: Notice(
              context.t(
                'The email was not delivered: ${row.failure}',
                'Le courriel n’a pas été livré : ${row.failure}',
              ),
              tone: Tone.danger,
            ),
          ),
        Facts([
          (context.t('Email delivery', 'Envoi du courriel'), context.status(row.delivery)),
          (context.t('Language', 'Langue'), row.locale == 'fr' ? 'Français' : 'English'),
          (context.t('Sent', 'Envoi'), context.lang.dateTime(row.createdAt)),
          (context.t('Sent by', 'Envoyée par'), OperatorName(row.createdBy)),
          (context.t('Expires', 'Expiration'), context.lang.dateTime(row.expiresAt)),
          (
            context.t('School created', 'École créée'),
            row.schoolId == null ? context.t('Not yet', 'Pas encore') : SchoolLink(row.schoolId),
          ),
          (
            context.t('Setup complete', 'Configuration terminée'),
            row.setupDone ? context.t('Yes', 'Oui') : context.t('No', 'Non'),
          ),
        ]),
        const SizedBox(height: Gap.md),
        Text(
          context.t(
            'The link itself is only ever sent to the recipient.',
            'Le lien n’est envoyé qu’au destinataire.',
          ),
          style: context.type.bodySmall,
        ),
      ],
    ),
  );
}

class _InviteForm extends StatelessWidget {
  const _InviteForm(this.c);
  final InvitationsController c;

  @override
  Widget build(BuildContext context) => Inspector(
    title: context.t('Invite by email', 'Inviter par courriel'),
    onClose: () async {
      if (await context.drafts.confirmLeave(context)) c.endAction();
    },
    scroll: false,
    child: PanelForm(
      submit: context.t('Send invitation', 'Envoyer l’invitation'),
      items: [
        TextItem(
          'email',
          context.t('Recipient email', 'Courriel du destinataire'),
          kind: TextInputType.emailAddress,
          max: 254,
          help: context.t(
            'This person can create one school and becomes its owner.',
            'Cette personne pourra créer une école et en sera propriétaire.',
          ),
        ),
        ChoiceItem(
          'locale',
          context.t('Email language', 'Langue du courriel'),
          initial: 'fr',
          options: const {'fr': 'Français', 'en': 'English'},
        ),
      ],
      onSubmit: (values) => c.attempt(
        context.t,
        () => c.issue(values['email']! as String, values['locale']! as String),
      ),
      onCancel: c.endAction,
      onDone: () {
        c.endAction();
        showToast(
          ScaffoldMessenger.of(context),
          context.t('Invitation on its way', 'Invitation en cours d’envoi'),
        );
      },
    ),
  );
}

class _ActForm extends StatelessWidget {
  const _ActForm(this.c, this.row, this.action);
  final InvitationsController c;
  final Invitation row;
  final String action;

  @override
  Widget build(BuildContext context) {
    final resend = action == 'resend';
    return Inspector(
      title: resend
          ? context.t('Send again', 'Renvoyer l’invitation')
          : context.t('Revoke invitation', 'Révoquer l’invitation'),
      subtitle: Text(row.email, style: context.type.bodySmall),
      onClose: c.endAction,
      scroll: false,
      child: PanelForm(
        danger: !resend,
        submit: resend
            ? context.t('Send again', 'Renvoyer')
            : context.t('Revoke invitation', 'Révoquer l’invitation'),
        items: [
          NoteItem(
            resend
                ? context.t(
                    'A new email goes out, and the link in the previous one stops working.',
                    'Un nouveau courriel est envoyé et le lien du précédent ne fonctionne plus.',
                  )
                : context.t(
                    'The recipient will no longer be able to create a school with this invitation.',
                    'Le destinataire ne pourra plus créer une école avec cette invitation.',
                  ),
            tone: resend ? Tone.info : Tone.warn,
          ),
        ],
        onSubmit: (_) => c.attempt(context.t, () => c.transition(row, action)),
        onCancel: c.endAction,
        onDone: () {
          c.endAction();
          showToast(
            ScaffoldMessenger.of(context),
            resend
                ? context.t('Invitation sent again', 'Invitation renvoyée')
                : context.t('Invitation revoked', 'Invitation révoquée'),
          );
        },
      ),
    );
  }
}

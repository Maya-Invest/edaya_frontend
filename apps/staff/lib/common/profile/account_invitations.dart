import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/directory/directory_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'account_invitations_controller.dart';

class AccountInvitations extends LScopedView<AccountInvitationsController> {
  const AccountInvitations({
    super.key,
    required this.kind,
    required this.person,
  });
  final String kind;
  final Json person;
  @override
  List<Object?> get args => [kind, person['id'], person['subjectId']];
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<AccountInvitationsController>(
        () => AccountInvitationsController(
          scope.find<DirectoryController>(),
          kind,
          person,
        ),
      );
  @override
  Widget buildView(
    BuildContext context,
    AccountInvitationsController controller,
  ) {
    final c = controller;
    final t = context.t;
    final lang = context.labels.language;
    String method(String key) => switch (key) {
      'email' => t('Courriel', 'Email'),
      'whatsapp' => 'WhatsApp',
      _ => 'SMS',
    };
    String status(String key) => switch (key) {
      'linked' => t('Compte lié', 'Linked account'),
      'pending' => t('Invitation en attente', 'Invitation pending'),
      'reissue_required' => t('Invitation à renouveler', 'Reissue required'),
      'accepted' => t('Acceptée', 'Accepted'),
      'expired' => t('Expirée', 'Expired'),
      'revoked' => t('Révoquée', 'Revoked'),
      _ => t('Compte non lié', 'Unlinked account'),
    };
    if (!c.manage) return Text(status(c.status));
    return result(context, c, (data) {
      final pending = c.pending;
      final send = pending == null
          ? t('Inviter', 'Send invitation')
          : t('Renvoyer', 'Resend');
      final interactive = !c.linked && c.action == null;
      final revoke = t('Révoquer', 'Revoke');
      final cancel = TextButton(
        onPressed: c.busy ? null : c.cancel,
        child: Text(t('Annuler', 'Cancel')),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Desk.related,
        children: [
          DeskCollectionToolbar(
            heading: t('Historique des invitations', 'Invitation history'),
            expanded: c.history,
            onToggle: c.toggleHistory,
            summary: status(c.status),
            primary: !interactive
                ? null
                : data.unavailable
                ? TextButton(
                    onPressed: c.retry,
                    child: Text(t('Réessayer', 'Retry')),
                  )
                : c.methods.isEmpty
                ? null
                : OutlinedButton(
                    onPressed: () => c.open(InvitationAction.delivery),
                    child: Text(send),
                  ),
            menu: interactive && pending != null
                ? DeskCollectionMenu(
                    label: t('Actions des invitations', 'Invitation actions'),
                    commands: {revoke: () => c.open(InvitationAction.revoke)},
                  )
                : null,
          ),
          if (interactive && !data.unavailable && c.methods.isEmpty)
            Text(
              t(
                'Aucun mode d’envoi disponible.',
                'No delivery methods available.',
              ),
            ),
          if (c.action != null)
            StaffDialog(
              scroll: true,
              onDismiss: c.cancel,
              child: DeskPanel(
                children: [
                  Text(
                    c.action == InvitationAction.delivery ? send : revoke,
                    style: context.type.titleMedium,
                  ),
                  if (c.action == InvitationAction.delivery) ...[
                    DeskGroup([
                      for (final key in c.methods)
                        ChoiceChip(
                          label: Text(method(key)),
                          selected: c.method == key,
                          onSelected: c.busy ? null : (_) => c.choose(key),
                        ),
                    ]),
                    TextField(
                      autofocus: true,
                      readOnly: c.busy,
                      controller: c.address,
                      keyboardType: c.method == 'email'
                          ? TextInputType.emailAddress
                          : TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: method(c.method),
                        helperMaxLines: 4,
                        helperText: c.keep
                            ? t(
                                'Laissez vide pour conserver ${pending!['contactValue']}.',
                                'Leave blank to keep ${pending['contactValue']}.',
                              )
                            : null,
                      ),
                    ),
                    DeskGroup([
                      cancel,
                      FilledButton(
                        onPressed: c.busy ? null : () => c.submit(lang),
                        child: Text(send),
                      ),
                    ]),
                  ] else if (c.action == InvitationAction.revoke &&
                      pending != null) ...[
                    Text(
                      t(
                        'Révoquer l’invitation de ${pending['contactValue']} ?',
                        'Revoke the invitation to ${pending['contactValue']}?',
                      ),
                    ),
                    DeskGroup([
                      cancel,
                      FilledButton(
                        onPressed: c.busy ? null : () => c.submit(lang),
                        child: Text(t('Confirmer', 'Confirm')),
                      ),
                    ]),
                  ],
                  if (c.busy) const LinearProgressIndicator(),
                  if (c.issue case final issue?)
                    Text(switch (issue) {
                      InvitationIssue.invalid => t(
                        'Vérifiez le destinataire.',
                        'Check the destination.',
                      ),
                      InvitationIssue.unavailable => t(
                        'Mode indisponible pour ce numéro.',
                        'Method unavailable for this number.',
                      ),
                      InvitationIssue.failed => t(
                        'Échec de la demande. Réessayez.',
                        'Request failed. Try again.',
                      ),
                    }, style: TextStyle(color: context.colors.error)),
                ],
              ),
            )
          else ...[
            if (c.busy) const LinearProgressIndicator(),
            if (c.issue case final issue?)
              Text(switch (issue) {
                InvitationIssue.invalid => t(
                  'Vérifiez le destinataire.',
                  'Check the destination.',
                ),
                InvitationIssue.unavailable => t(
                  'Mode indisponible pour ce numéro.',
                  'Method unavailable for this number.',
                ),
                InvitationIssue.failed => t(
                  'Échec de la demande. Réessayez.',
                  'Request failed. Try again.',
                ),
              }, style: TextStyle(color: context.colors.error)),
          ],
          if (c.history) ...[
            if (data.history.isEmpty)
              Text(t('Aucune invitation.', 'No invitations.')),
            for (final row in data.history)
              Text(
                [
                  status(row['status'] ?? 'pending'),
                  [
                    method(row['phoneMethod'] ?? row['contactChannel']),
                    row['contactValue'],
                    row['deliveryStatus'],
                  ].whereType<String>().join(' · '),
                  [
                    t('Création', 'Created'),
                    row['createdAt'],
                    row['createdByStaffId'],
                  ].join(' · '),
                  [t('Expiration', 'Expires'), row['expiresAt']].join(' · '),
                  if (row['lastSentAt'] != null)
                    [
                      t('Dernier envoi', 'Last sent'),
                      row['lastSentAt'],
                    ].join(' · '),
                  if (row['acceptedAt'] != null)
                    [
                      t('Acceptée le', 'Accepted'),
                      row['acceptedAt'],
                    ].join(' · '),
                ].join('\n'),
                style: context.type.bodySmall,
              ),
          ],
        ],
      );
    });
  }
}

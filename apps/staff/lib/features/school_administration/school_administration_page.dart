import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/features/support/support_page.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'school_administration_controller.dart';

extension _Strings on StaffLabels {
  String label(String key) => switch (key) {
    'automaticInvitations' => t(
      'Invitations automatiques de compte',
      'Automatic account invitations',
    ),
    'teacherCodes' => t('Codes rapides des enseignants', 'Teacher quick codes'),
    'email' => t('Courriel', 'Email'),
    'sms' => 'SMS',
    'whatsapp' => 'WhatsApp',
    'push' => t('Notifications push', 'Push'),
    'notifications' => t('Canaux de notification', 'Notification channels'),
    'locked' => t('Bloqué par la plateforme', 'Locked by platform'),
    'allowed' => t('Autorisé', 'Allowed'),
    'preferred' => t('Canal préféré', 'Preferred channel'),
    'off' => t('Désactivé', 'Disabled'),
    'pending' => t('En attente', 'Pending'),
    'consumed' => t('Accepté', 'Accepted'),
    'revoked' => t('Révoqué', 'Revoked'),
    'sent' => t('Envoyé', 'Sent'),
    'queued' => t('En file', 'Queued'),
    'failed' => t('Échec', 'Failed'),
    'uncertain' => t('Envoi non confirmé', 'Delivery unconfirmed'),
    'expired' => t('Expiré', 'Expired'),
    _ => key,
  };
  String date(String iso) =>
      DateFormat.yMMMd(language).add_Hm().format(DateTime.parse(iso).toLocal());
  String get transferWarning => t(
    'Le transfert prend effet après acceptation du courriel. Par défaut, votre accès au personnel de l’école sera retiré. Votre rôle sur la plateforme reste inchangé.',
    'Ownership changes when the recipient accepts the email invitation. By default you lose staff access to this school. Your platform role stays the same.',
  );
}

class SchoolAdministrationPage
    extends LScopedView<SchoolAdministrationController> {
  const SchoolAdministrationPage({super.key});
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => SchoolAdministrationController(scope.find<AppShellController>()),
    );
  }

  @override
  Widget buildView(
    BuildContext context,
    SchoolAdministrationController controller,
  ) {
    final c = controller;
    final t = context.t;
    if (!c.canLoad) {
      return Center(child: Text(t('Accès refusé', 'Access denied')));
    }

    return SingleChildScrollView(
      key: const PageStorageKey('administration'),
      child: DeskPage(
        reading: true,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Desk.group,
          children: [
            if (c.editing case final target?)
              AdminEditor(target, key: ValueKey(target)),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: DeskTabs(
                    values: {
                      'preferences': t('Préférences', 'Preferences'),
                      if (c.showOwnershipTab)
                        'ownership': t('Propriété', 'Ownership'),
                      'support': t('Assistance', 'Support'),
                    },
                    selected: c.tab,
                    onSelected: c.select,
                  ),
                ),
                if (c.tab == 'preferences' && c.data != null)
                  IconButton(
                    onPressed: c.refresh,
                    tooltip: t('Actualiser', 'Refresh'),
                    icon: const Icon(Icons.refresh, size: Desk.icon),
                  ),
              ],
            ),
            result(
              context,
              c,
              (data) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: Desk.group,
                children: [
                  if (c.saved)
                    Text(
                      t('Modification enregistrée.', 'Change saved.'),
                      style: context.type.labelLarge,
                    ),
                  if (c.tab == 'support')
                    SchoolSupport(c.work)
                  else if (!data.active)
                    Text(
                      t(
                        'Accès suspendu. Vous pouvez contacter l’assistance.',
                        'Access suspended. Support is available.',
                      ),
                    )
                  else if (c.tab == 'ownership' && !data.owner)
                    Text(
                      t(
                        'Accès réservé au propriétaire.',
                        'Only the owner can view ownership transfers.',
                      ),
                    )
                  else if (c.tab == 'ownership')
                    const _Ownership()
                  else
                    const _Preferences(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.title, this.value);
  final String title, value;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final label = Text(title, style: context.type.bodyMedium);
      final fact = Text(value, style: context.type.titleSmall);
      if (box.maxWidth < Desk.phone ||
          MediaQuery.textScalerOf(context).scale(14) > 16) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Desk.micro,
          children: [label, fact],
        );
      }
      return Row(
        children: [
          Expanded(child: label),
          Flexible(
            child: Align(alignment: Alignment.centerRight, child: fact),
          ),
        ],
      );
    },
  );
}

class _Preferences extends LView<SchoolAdministrationController> {
  const _Preferences();
  @override
  Widget buildView(
    BuildContext context,
    SchoolAdministrationController controller,
  ) {
    final c = controller;
    final t = context.t;
    final l = context.labels;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        Text(
          t('Préférences effectives', 'Effective preferences'),
          style: context.type.titleMedium,
        ),
        for (final key in policyKeys)
          _Fact(
            l.label(key),
            c.effective[key] == true
                ? t('Activées', 'Enabled')
                : t('Désactivées', 'Disabled'),
          ),
        _Fact(
          t('Taille maximale des portraits', 'Portrait size limit'),
          '${(c.effective['profilePhotoMaxBytes'] / 1024).round()} KiB',
        ),
        Text(
          t(
            'Les restrictions de la plateforme sont prioritaires. Les règles Spark ne sont pas encore modifiables.',
            'Platform restrictions take priority. Spark policy changes are unavailable.',
          ),
          style: context.type.bodySmall,
        ),
        DeskGroup([
          OutlinedButton(
            onPressed: () => c.edit(AdminAction.preferences),
            child: Text(t('Modifier les préférences', 'Edit preferences')),
          ),
        ]),
        const Divider(height: 1),
        Text(l.label('notifications'), style: context.type.titleMedium),
        if (c.preferences['notifications'] == null)
          Text(
            t(
              'Les règles actuelles restent en vigueur jusqu’au choix du propriétaire.',
              'Existing delivery rules apply until the owner chooses a default.',
            ),
          )
        else if (c.effective['notifications']?['preferred'] == null)
          Text(
            t(
              'Par défaut, les messages restent dans la boîte de réception.',
              'Default messages stay in the inbox.',
            ),
          ),
        for (final channel in channels)
          _Fact(l.label(channel), l.label(c.channelState(channel))),
        if (c.owner)
          DeskGroup([
            OutlinedButton(
              onPressed: () => c.edit(AdminAction.notifications),
              child: Text(t('Modifier les canaux', 'Edit channels')),
            ),
          ]),
      ],
    );
  }
}

class _Ownership extends LView<SchoolAdministrationController> {
  const _Ownership();
  @override
  Widget buildView(
    BuildContext context,
    SchoolAdministrationController controller,
  ) {
    final c = controller;
    final t = context.t;
    final l = context.labels;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        Text(l.transferWarning),
        DeskCollectionToolbar(
          summary: l.resultCount(c.data!.transfers.length),
          primary: FilledButton(
            onPressed: () => c.edit(AdminAction.transfer),
            child: Text(
              t('Inviter un nouveau propriétaire', 'Invite a new owner'),
            ),
          ),
          menu: DeskCollectionMenu(
            label: t('Actions du tableau', 'Table actions'),
            commands: {t('Actualiser', 'Refresh'): c.refresh},
          ),
        ),
        for (final row in c.data!.transfers) ...[
          const Divider(height: 1),
          Text(row['email'], style: context.type.titleMedium),
          DeskGroup([
            Text(l.label(row['status'])),
            Text('${t('Courriel', 'Email')} · ${l.label(row['delivery'])}'),
            Text('${t('Expiration', 'Expires')} · ${l.date(row['expiresAt'])}'),
          ]),
          if (row['status'] == 'pending')
            DeskGroup([
              OutlinedButton(
                onPressed: () => c.edit(AdminAction.resend, row),
                child: Text(t('Renvoyer', 'Resend')),
              ),
              TextButton(
                onPressed: () => c.edit(AdminAction.revoke, row),
                child: Text(
                  t('Révoquer', 'Revoke'),
                  style: TextStyle(color: context.colors.error),
                ),
              ),
            ]),
        ],
      ],
    );
  }
}

class AdminEditor extends LScopedView<AdminEditorController> {
  const AdminEditor(this.target, {super.key});
  final EditTarget target;
  @override
  List<Object?> get args => [target.action, target.row?['id']];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => AdminEditorController(
        scope.find<SchoolAdministrationController>(),
        target,
        confirmDiscard,
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, AdminEditorController controller) {
    final c = controller;
    final t = context.t;
    final l = context.labels;
    final title = switch (c.action) {
      AdminAction.preferences => t(
        'Modifier les préférences',
        'Edit preferences',
      ),
      AdminAction.notifications => l.label('notifications'),
      AdminAction.transfer => t(
        'Inviter un nouveau propriétaire',
        'Invite a new owner',
      ),
      AdminAction.resend => t('Renvoyer l’invitation ?', 'Resend invitation?'),
      AdminAction.revoke => t('Révoquer l’invitation ?', 'Revoke invitation?'),
    };
    final submit = switch (c.action) {
      AdminAction.transfer => t('Envoyer l’invitation', 'Send invitation'),
      AdminAction.resend => t('Renvoyer', 'Resend'),
      AdminAction.revoke => t('Révoquer', 'Revoke'),
      _ => t('Enregistrer', 'Save'),
    };
    final issue = switch (c.error) {
      AdminError.conflict => t(
        'Les données ont changé. Fermez le formulaire et actualisez la page.',
        'This record changed. Close the form and refresh the page.',
      ),
      AdminError.denied => t('Accès refusé.', 'Access denied.'),
      AdminError.invalid => t('Vérifiez vos choix.', 'Check your selection.'),
      AdminError.failed => t(
        'Échec de l’enregistrement. Réessayez.',
        'Could not save. Try again.',
      ),
      null => null,
    };
    Widget select(
      String label,
      String value,
      Map<String, String> options,
      ValueChanged<String?> change,
    ) => DropdownButtonFormField<String>(
      key: ValueKey((label, value)),
      decoration: InputDecoration(labelText: label),
      initialValue: value,
      isExpanded: true,
      itemHeight: null,
      items: [
        for (final e in options.entries)
          DropdownMenuItem(value: e.key, child: Text(e.value)),
      ],
      onChanged: c.saving ? null : change,
    );
    return StaffDialog(
      onDismiss: c.cancel,
      child: StaffScrollPage(
        child: DeskPage(
          title: title,
          reading: true,
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.inset,
            children: [
              if (c.action == AdminAction.preferences)
                for (final key in policyKeys)
                  select(l.label(key), c.policy(key), {
                    'inherit': t(
                      'Valeur de la plateforme',
                      'Use platform default',
                    ),
                    'true': t('Activer si autorisé', 'Enable when allowed'),
                    'false': t('Désactiver', 'Disable'),
                  }, (v) => c.choose(key, v)),
              if (c.action == AdminAction.notifications) ...[
                for (final key in channels)
                  if (c.page.allowed(key))
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l.label(key)),
                      value: c.enabled(key),
                      onChanged: c.saving
                          ? null
                          : (v) => c.toggle(key, v == true),
                    )
                  else
                    _Fact(l.label(key), l.label('locked')),
                if (c.preferred != null && !c.page.allowed(c.preferred!))
                  Text(
                    t(
                      'Le choix enregistré (${l.label(c.preferred!)}) est bloqué. Les messages restent dans la boîte de réception.',
                      'The saved choice (${l.label(c.preferred!)}) is locked. Messages stay in the inbox.',
                    ),
                  ),
                select(
                  l.label('preferred'),
                  c.preferred ?? '',
                  {
                    '': c.allowed.isEmpty
                        ? t('Boîte de réception uniquement', 'Inbox only')
                        : t('Choisir un canal', 'Choose a channel'),
                    if (c.preferred != null && !c.page.allowed(c.preferred!))
                      c.preferred!: t(
                        'Conserver la valeur bloquée',
                        'Keep locked choice',
                      ),
                    for (final key in c.allowed) key: l.label(key),
                  },
                  (v) => c.prefer(v == '' ? null : v),
                ),
                Text(
                  t(
                    'Si ce canal est indisponible ou refusé par le destinataire, le message reste dans l’application.',
                    'If that channel is unavailable or the recipient opts out, the message stays in the app.',
                  ),
                ),
              ],
              if (c.action == AdminAction.transfer) ...[
                Text(l.transferWarning),
                TextField(
                  enabled: !c.saving,
                  onChanged: c.emailChanged,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: t(
                      'Courriel du nouveau propriétaire',
                      'New owner email',
                    ),
                  ),
                ),
                select(t('Langue du courriel', 'Email language'), c.locale, {
                  'fr': 'Français',
                  'en': 'English',
                }, c.setLocale),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    t(
                      'Conserver mon accès personnel après le transfert',
                      'Keep my staff membership after transfer',
                    ),
                  ),
                  value: c.retain,
                  onChanged: c.saving ? null : c.setRetain,
                ),
                Text(
                  t(
                    'Une nouvelle invitation remplace tout transfert en attente.',
                    'A new invitation replaces any pending transfer.',
                  ),
                ),
              ],
              if (target.row case final row?) ...[
                Text(row['email'], style: context.type.titleMedium),
                Text(
                  c.action == AdminAction.resend
                      ? t(
                          'Le lien précédent ne fonctionnera plus.',
                          'The previous link will stop working.',
                        )
                      : t(
                          'Le lien sera immédiatement invalidé.',
                          'The link will stop working immediately.',
                        ),
                ),
              ],
              if (issue != null)
                Text(issue, style: TextStyle(color: context.colors.error)),
              DeskGroup([
                FilledButton(
                  onPressed: c.valid ? c.save : null,
                  child: Text(submit),
                ),
                OutlinedButton(
                  onPressed: c.saving ? null : c.cancel,
                  child: Text(t('Annuler', 'Cancel')),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

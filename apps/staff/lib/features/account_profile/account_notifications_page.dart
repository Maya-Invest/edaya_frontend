import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'account_notifications_controller.dart';
import 'account_profile_service.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';

class AccountNotificationsPage extends LView<StaffRouter> {
  const AccountNotificationsPage(this.work, {super.key, this.embedded = false});
  final Workspace work;
  final bool embedded;

  @override
  Widget buildView(BuildContext context, StaffRouter controller) {
    // The overlay can open over this same route. Keep only one live editor
    // after its exit guard has resolved and rehydrate it when returning.
    if (!embedded &&
        controller.address.queryParameters['modal'] == 'account-profile') {
      return SingleChildScrollView(
        child: DeskPage(
          reading: true,
          title: 'Notifications',
          body: Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: null,
              icon: const BackButtonIcon(),
              label: Text(
                controller.address.queryParameters['return'] == 'profile'
                    ? context.t('Mon profil', 'My profile')
                    : context.t('Tableau de bord', 'Dashboard'),
              ),
            ),
          ),
        ),
      );
    }
    return _NotificationsEditor(work, embedded);
  }
}

class _NotificationsEditor extends LScopedView<AccountNotificationsController> {
  const _NotificationsEditor(this.work, this.embedded);
  final Workspace work;
  final bool embedded;
  @override
  List<Object?> get args => [work, embedded];

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<AccountNotificationsController>(
      () => AccountNotificationsController(
        work,
        scope.find<StaffSession>(),
        scope.find<StaffRouter>(),
        scope.findOrNull<ShellDataController>(),
        confirmDiscard,
      ),
    );
  }

  @override
  Widget buildView(
    BuildContext context,
    AccountNotificationsController controller,
  ) {
    final c = controller;
    final t = context.t;
    const settings = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.group,
      children: [_Language(), Divider(height: 1), _Contacts()],
    );
    if (embedded) return settings;
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): c.back},
      child: Focus(
        autofocus: true,
        focusNode: c.heading,
        child: SingleChildScrollView(
          child: DeskPage(
            reading: true,

            primary: Align(
              alignment: Alignment.centerLeft,
              widthFactor: 1,
              child: TextButton.icon(
                onPressed: c.saving ? null : c.back,
                icon: const Icon(Icons.arrow_back, size: Desk.icon),
                label: Text(
                  c.returnToProfile
                      ? t('Mon profil', 'My profile')
                      : t('Tableau de bord', 'Dashboard'),
                ),
              ),
            ),
            body: settings,
          ),
        ),
      ),
    );
  }
}

class _Language extends LView<AccountNotificationsController> {
  const _Language();
  @override
  Widget buildView(
    BuildContext context,
    AccountNotificationsController controller,
  ) {
    final c = controller;
    final t = context.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.related,
      children: [
        Semantics(
          header: true,
          child: Text(
            t('Langue des messages', 'Message language'),
            style: context.type.titleMedium,
          ),
        ),
        Text(
          t(
            'Ce choix s’applique à tous vos établissements.',
            'Applies to every school on your account.',
          ),
          style: context.type.bodyMedium,
        ),
        if (c.languageReady)
          DeskGroup([
            for (final item in NotificationLocale.values)
              ChoiceChip(
                key: ValueKey('language-${item.name}'),
                selected: c.selection == item,
                label: Text(switch (item) {
                  NotificationLocale.school => t(
                    'Selon l’établissement',
                    'School default',
                  ),
                  NotificationLocale.french => 'Français',
                  NotificationLocale.english => 'English',
                }),
                onSelected: c.languageSaving ? null : (_) => c.select(item),
              ),
          ])
        else if (c.languageNotice == null)
          const LinearProgressIndicator(),
        if (c.languageNotice case final notice?)
          _notice(context, notice, c.loadLanguage),
        if (c.languageDirty)
          _actions(
            context,
            c.languageSaving,
            c.discardLanguage,
            c.saveLanguage,
            t('Enregistrer la langue', 'Save language'),
          ),
      ],
    );
  }
}

class _Contacts extends LView<AccountNotificationsController> {
  const _Contacts();

  @override
  Widget buildView(
    BuildContext context,
    AccountNotificationsController controller,
  ) {
    final c = controller;
    final t = context.t;
    final staff = c.staff;
    final busy = c.contactSaving;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        Semantics(
          header: true,
          child: Text(
            t('Alertes de l’établissement', 'School alerts'),
            style: context.type.titleMedium,
          ),
        ),
        if (staff == null && c.contactNotice == null)
          const LinearProgressIndicator()
        else if (staff != null && !staff.linked)
          Text(
            t(
              'Associez votre compte à cet établissement pour recevoir les alertes.',
              'Link your account to this school to receive alerts.',
            ),
          )
        else if (staff != null) ...[
          Text(
            t(
              'Vos coordonnées de connexion restent inchangées.',
              'Your sign-in details stay the same.',
            ),
            style: context.type.bodyMedium,
          ),
          RadioGroup<bool>(
            groupValue: !c.customEmail,
            onChanged: c.changeDefault,
            child: Column(
              children: [
                RadioListTile<bool>(
                  value: true,
                  enabled: !busy,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    staff.loginEmail
                        ? t('E-mail de connexion', 'Sign-in email')
                        : t('E-mail par défaut', 'Default email'),
                  ),
                  subtitle: Text(
                    staff.defaultEmail ?? t('Non renseigné', 'Not provided'),
                  ),
                ),
                RadioListTile<bool>(
                  value: false,
                  enabled: !busy,
                  contentPadding: EdgeInsets.zero,
                  title: Text(t('Autre adresse e-mail', 'Another email')),
                ),
              ],
            ),
          ),
          if (c.customEmail)
            TextField(
              key: const ValueKey('notification-email'),
              controller: c.email,
              focusNode: c.emailFocus,
              enabled: !busy,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              autocorrect: false,
              decoration: InputDecoration(
                labelText: t('E-mail de réception', 'Delivery email'),
                errorText: c.invalidEmail
                    ? t('Saisissez une adresse valide.', 'Enter a valid email.')
                    : null,
                errorMaxLines: 3,
              ),
              onChanged: c.edit,
            ),
          TextField(
            key: const ValueKey('notification-phone'),
            controller: c.phone,
            enabled: !busy,
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumber],
            decoration: InputDecoration(
              labelText: t('Téléphone', 'Phone'),
              hintText: t('Facultatif', 'Optional'),
              floatingLabelBehavior: FloatingLabelBehavior.always,
            ),
            onChanged: c.edit,
            onSubmitted: (_) => c.saveContact(),
          ),
          Row(
            spacing: Desk.related,
            children: [
              Icon(
                Icons.check_circle_outline,
                color: context.colors.primary,
                size: Desk.icon,
              ),
              Expanded(
                child: Text(
                  t(
                    'Alertes activées dans l’application',
                    'In-app alerts enabled',
                  ),
                  style: context.type.bodyMedium,
                ),
              ),
            ],
          ),
        ],
        if (c.contactNotice case final notice?)
          _notice(context, notice, c.loadContact),
        if (c.contactDirty)
          _actions(
            context,
            busy,
            c.discardContact,
            c.saveContact,
            t('Enregistrer les coordonnées', 'Save contacts'),
          ),
      ],
    );
  }
}

Widget _actions(
  BuildContext context,
  bool busy,
  VoidCallback discard,
  VoidCallback save,
  String label,
) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    if (busy) const LinearProgressIndicator(),
    Wrap(
      alignment: WrapAlignment.end,
      spacing: Desk.related,
      children: [
        TextButton(
          onPressed: busy ? null : discard,
          child: Text(context.t('Annuler', 'Discard')),
        ),
        FilledButton(onPressed: busy ? null : save, child: Text(label)),
      ],
    ),
  ],
);

Widget _notice(BuildContext context, Notice notice, VoidCallback retry) {
  final t = context.t;
  return Semantics(
    liveRegion: true,
    child: DeskGroup([
      Text(
        switch (notice) {
          Notice.saved => t('Modifications enregistrées.', 'Changes saved.'),
          Notice.expired => t(
            'Reconnectez-vous pour continuer.',
            'Sign in again to continue.',
          ),
          Notice.unavailable => t(
            'Chargement impossible.',
            'Could not load these settings.',
          ),
          Notice.failed => t(
            'Enregistrement impossible. Réessayez.',
            'Could not save changes. Try again.',
          ),
        },
        style: context.type.bodyMedium?.copyWith(
          color: notice == Notice.saved
              ? context.colors.primary
              : context.colors.error,
        ),
      ),
      if (notice == Notice.unavailable)
        OutlinedButton(onPressed: retry, child: Text(t('Réessayer', 'Retry'))),
    ]),
  );
}

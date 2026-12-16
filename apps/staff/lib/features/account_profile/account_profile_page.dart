import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/features/account_security/account_security_page.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'account_notifications_page.dart';
import 'account_profile_controller.dart';
import 'account_profile_service.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';

export 'account_notifications_page.dart' show AccountNotificationsPage;

/// Mounted above the current destination, without replacing its list or filters.
class AccountProfilePage extends LScopedView<AccountProfileController> {
  const AccountProfilePage(this.work, {super.key});
  final Workspace work;
  @override
  List<Object?> get args => [work];

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<AccountProfileController>(
      () => AccountProfileController(scope.find<StaffRouter>()),
    );
  }

  @override
  Widget buildView(BuildContext context, AccountProfileController controller) {
    final c = controller;
    final t = context.t;
    final title = t('Mon compte', 'My account');
    final tab = c.tab;
    final inset = MediaQuery.sizeOf(context).width < Desk.phone
        ? Desk.inset
        : Desk.section;
    final close = MaterialLocalizations.of(context).closeButtonTooltip;
    final body = switch (tab) {
      'security' => const AccountSecurityPage(embedded: true),
      'notifications' => AccountNotificationsPage(work, embedded: true),
      _ => _Identity(work),
    };
    return StaffReveal(
      kind: StaffPresentation.dialog,
      framed: true,
      onDismiss: c.close,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ModalBarrier(
            color: context.colors.scrim.withValues(alpha: .36),
            onDismiss: c.close,
            barrierSemanticsDismissible: false,
          ),
          SafeArea(
            minimum: EdgeInsets.fromLTRB(
              inset,
              inset,
              inset,
              inset + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Center(
              child: SizedBox(
                width: 720,
                height: MediaQuery.sizeOf(context).width >= 768
                    ? (MediaQuery.sizeOf(context).height * .8).clamp(0.0, 640.0)
                    : 640,
                // Keep the tabs under the pointer when switching between
                // the short profile and longer notification/security forms.
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Material(
                    color: context.colors.surface,
                    elevation: 5,
                    borderRadius: BorderRadius.circular(Desk.dialogRadius),
                    clipBehavior: Clip.antiAlias,
                    child: Semantics(
                      scopesRoute: true,
                      namesRoute: true,
                      label: title,
                      explicitChildNodes: true,
                      child: CallbackShortcuts(
                        bindings: {
                          const SingleActivator(LogicalKeyboardKey.escape):
                              c.close,
                        },
                        child: FocusScope(
                          autofocus: true,
                          child: Padding(
                            padding: EdgeInsets.all(inset),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: Desk.group,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Focus(
                                        focusNode: c.heading,
                                        child: Semantics(
                                          header: true,
                                          child: Text(
                                            title,
                                            style: context.type.headlineMedium,
                                          ),
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: close,
                                      onPressed: c.close,
                                      icon: const Icon(Icons.close),
                                    ),
                                  ],
                                ),
                                ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxHeight:
                                        MediaQuery.sizeOf(context).height * .25,
                                  ),
                                  child: SingleChildScrollView(
                                    primary: false,
                                    child: DeskTabs(
                                      values: {
                                        'profile': t('Profil', 'Profile'),
                                        'notifications': 'Notifications',
                                        'security': t('Sécurité', 'Security'),
                                      },
                                      selected: tab,
                                      onSelected: c.select,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: SingleChildScrollView(
                                    key: ValueKey(tab),
                                    child: body,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Identity extends LScopedView<AccountIdentityController> {
  const _Identity(this.work);
  final Workspace work;
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<AccountIdentityController>(
      () => AccountIdentityController(
        work,
        scope.find<StaffSession>(),
        scope.find<StaffRouter>(),
        scope.findOrNull<ShellDataController>(),
        confirmDiscard,
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, AccountIdentityController controller) {
    final t = context.t;
    final c = controller;
    final profile = c.profile;
    if (profile == null) {
      if (!c.failed) return const LinearProgressIndicator();
      return DeskGroup([
        Text(t('Profil indisponible.', 'Profile unavailable.')),
        OutlinedButton(onPressed: c.load, child: Text(t('Réessayer', 'Retry'))),
      ]);
    }
    final image = c.image;
    final fallback = ColoredBox(
      color: context.colors.primaryContainer,
      child: Center(
        child: Text(
          profile.initials,
          style: context.type.titleLarge?.copyWith(
            color: context.colors.onPrimaryContainer,
          ),
        ),
      ),
    );
    final side = c.dirty ? 200.0 : 72.0;
    final portrait = ClipRRect(
      borderRadius: BorderRadius.circular(Desk.panelRadius),
      child: SizedBox.square(
        dimension: side,
        child: image == null
            ? fallback
            : RotatedBox(
                quarterTurns: c.turns,
                child: Image.memory(
                  image,
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                  errorBuilder: (_, _, _) => fallback,
                ),
              ),
      ),
    );
    final department = switch (profile.department) {
      Department.leadership => t('Direction', 'Leadership'),
      Department.studentLife => t('Vie scolaire', 'Student life'),
      Department.administration => 'Administration',
      Department.science => t('Sciences', 'Sciences'),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.group,
      children: [
        if (c.dirty) ...[
          Text(
            t('Aperçu de la photo', 'Preview your photo'),
            style: context.type.titleMedium,
          ),
          Center(child: portrait),
          Align(
            alignment: Alignment.center,
            child: OutlinedButton.icon(
              focusNode: c.rotateButton,
              icon: const Icon(Icons.rotate_right, size: Desk.icon),
              onPressed: c.saving ? null : c.rotate,
              label: Text(t('Pivoter', 'Rotate')),
            ),
          ),
          if (c.preparing || c.saving) const LinearProgressIndicator(),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: Desk.related,
            children: [
              TextButton(
                onPressed: c.saving ? null : c.cancel,
                child: Text(t('Annuler', 'Cancel')),
              ),
              if (c.notice == PhotoNotice.policy)
                OutlinedButton(
                  onPressed: c.policy,
                  child: Text(t('Réessayer', 'Retry')),
                )
              else
                FilledButton(
                  onPressed: c.saving || c.preparing ? null : c.save,
                  child: Text(t('Enregistrer la photo', 'Save photo')),
                ),
            ],
          ),
        ] else ...[
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Desk.group,
            runSpacing: Desk.related,
            children: [
              portrait,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SelectionArea(
                    child: Text(
                      profile.displayName,
                      style: context.type.titleLarge,
                    ),
                  ),
                  if (c.canChange)
                    TextButton.icon(
                      focusNode: c.button,
                      onPressed: c.pick,
                      icon: const Icon(
                        Icons.photo_camera_outlined,
                        size: Desk.icon,
                      ),
                      label: Text(t('Changer la photo', 'Change photo')),
                    ),
                ],
              ),
            ],
          ),
          SelectionArea(
            child: Wrap(
              spacing: Desk.generous,
              runSpacing: Desk.group,
              children: [
                for (final (label, value) in [
                  (t('Rôle', 'Role'), context.roleName(profile.role)!),
                  (t('Service', 'Department'), department),
                ])
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: Desk.micro,
                    children: [
                      Text(label, style: context.type.bodySmall),
                      Text(value),
                    ],
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Text(
            t(
              'Votre établissement gère votre profil. Modifiez vos moyens de connexion dans Sécurité.',
              'Your school manages your profile. Manage sign-in methods in Security.',
            ),
            style: context.type.bodyMedium?.copyWith(
              color: context.colors.onSurfaceVariant,
            ),
          ),
        ],
        if (c.notice case final notice?)
          Semantics(
            liveRegion: true,
            child: DeskGroup([
              Text(
                switch (notice) {
                  PhotoNotice.saved => t('Photo enregistrée.', 'Photo saved.'),
                  PhotoNotice.unavailable => t(
                    'Photo indisponible.',
                    'Photo unavailable.',
                  ),
                  PhotoNotice.invalid => t(
                    'Sélectionnez une image JPEG, PNG ou WebP valide.',
                    'Choose a valid JPEG, PNG or WebP image.',
                  ),
                  PhotoNotice.policy => t(
                    'Impossible de vérifier la taille autorisée.',
                    'Could not check the school’s size limit.',
                  ),
                  PhotoNotice.tooLarge => t(
                    'Photo trop volumineuse. Choisissez une autre image.',
                    'Photo too large. Choose another image.',
                  ),
                  PhotoNotice.failed => t(
                    'Enregistrement impossible. Réessayez.',
                    'Could not save your photo. Try again.',
                  ),
                },
                style: context.type.bodyMedium?.copyWith(
                  color: notice == PhotoNotice.saved
                      ? context.colors.primary
                      : context.colors.error,
                ),
              ),
              if (notice == PhotoNotice.unavailable)
                OutlinedButton(
                  onPressed: c.load,
                  child: Text(t('Réessayer', 'Retry')),
                ),
            ]),
          ),
      ],
    );
  }
}

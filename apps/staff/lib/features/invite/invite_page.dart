import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_shared/passwordless.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/features/login/login_page.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/settings_controller.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'invite_controller.dart';

class InvitePage extends LScopedView<InviteController> {
  InvitePage(Uri address, {super.key}) : address = InviteAddress(address);
  final InviteAddress address;

  @override
  List<Object?> get args => [address];

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<InviteController>(
      () => InviteController(
        address,
        scope.find<StaffSession>(),
        scope.find<SettingsController>(),
        scope.find<StaffRouter>().replace,
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, InviteController controller) {
    final t = context.t;
    final tr = AppLocalizations.of(context)!;
    final error = controller.error;
    final role = switch (controller.role) {
      InviteRole.guardian => t('Responsable', 'Guardian'),
      InviteRole.teacher => t('Enseignant', 'Teacher'),
      InviteRole.staff => t('Membre du personnel', 'Staff member'),
      InviteRole.ownership => t('Transfert de propriété', 'Ownership transfer'),
      InviteRole.creation || null => null,
    };
    final title = controller.entry
        ? t('Votre invitation', 'Your invitation')
        : controller.accepted
        ? t('Invitation acceptée', 'Invitation accepted')
        : controller.handoff
        ? t('Invitation mobile', 'Mobile invitation')
        : controller.role == InviteRole.creation
        ? t('Créer un établissement', 'Create a school')
        : t('Rejoindre un établissement', 'Join a school');
    final login = FilledButton(
      onPressed: controller.goToLogin,
      child: Text(t('Se connecter', 'Sign in')),
    );
    return StaffLoginFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: Desk.group,
        children: [
          if (!controller.signIn)
            Focus(
              focusNode: controller.headingFocus,
              child: Semantics(
                header: true,
                child: Text(title, style: context.type.headlineMedium),
              ),
            ),
          if (error != null)
            Semantics(
              liveRegion: true,
              child: Text(
                switch (error) {
                  InviteError.invalid => t(
                    'Ce lien est invalide ou a expiré. Demandez un nouveau lien à votre établissement.',
                    'This link is invalid or expired. Ask your school for a new link.',
                  ),
                  InviteError.unsupportedIssuer => t(
                    'Cette invitation provient d’un autre service. Demandez un nouveau lien à votre établissement.',
                    'This invitation came from another service. Ask your school for a new link.',
                  ),
                  InviteError.retry => t(
                    'Le service est indisponible. Réessayez dans un instant.',
                    'The service is unavailable. Please try again shortly.',
                  ),
                  InviteError.rate => tr.invitationRateLimit,
                  InviteError.expired => tr.invitationExpired,
                  InviteError.termsChanged => tr.termsChanged,
                  InviteError.enrollment => t(
                    'Configurez votre application d’authentification pour continuer.',
                    'Set up your authenticator app to continue.',
                  ),
                  InviteError.workspace => t(
                    'Impossible d’ouvrir votre espace. Réessayez sans accepter à nouveau.',
                    'Could not open your workspace. Try again without accepting a second time.',
                  ),
                  InviteError.badFactor => t(
                    'Vérifiez le code à six chiffres et réessayez.',
                    'Check the six-digit code and try again.',
                  ),
                  InviteError.clipboard => t(
                    'Copiez le lien depuis la barre d’adresse.',
                    'Copy the link from the address bar.',
                  ),
                },
                style: context.type.bodyMedium!.copyWith(
                  color: context.colors.error,
                ),
              ),
            ),
          if (controller.busy) const LinearProgressIndicator(),
          if (controller.entry) ...[
            Text(
              t(
                'Ouvrez le lien reçu par e-mail, SMS ou WhatsApp pour rejoindre votre établissement.',
                'Open the link you received by email, SMS or WhatsApp to join your school.',
              ),
            ),
            login,
          ] else if (controller.accepted) ...[
            if (controller.codes!.isNotEmpty) ...[
              Text(tr.saveRecoveryCodes),
              SelectionArea(child: Text(controller.codes!.join('\n'))),
            ],
            FilledButton(
              onPressed: controller.busy ? null : controller.open,
              child: Text(error == null ? tr.invitationContinue : tr.retry),
            ),
          ] else if (controller.signIn)
            const _InviteSignIn()
          else if (controller.role != null) ...[
            if (role != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: Desk.micro,
                children: [
                  if (controller.school!.isNotEmpty)
                    Text(controller.school!, style: context.type.titleLarge),
                  Text(
                    role,
                    style: context.type.bodyMedium!.copyWith(
                      color: context.colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            if (!controller.registering) Text(controller.contact!),
            if (controller.handoff) const _MobileHandoff() else const _Review(),
          ] else if (!controller.busy) ...[
            if (controller.canRetry)
              OutlinedButton(
                onPressed: controller.verify,
                child: Text(tr.retry),
              ),
            login,
          ],
        ],
      ),
    );
  }
}

class _InviteSignIn extends LScopedView<LoginController> {
  const _InviteSignIn();
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<LoginController>(scope.find<InviteController>().createLogin);
  }

  @override
  Widget buildView(BuildContext context, LoginController controller) =>
      PasswordlessLoginForm(
        controller: controller,
        subtitle: context.t(
          'Connectez-vous pour retrouver cette invitation.',
          'Sign in to return to this invitation.',
        ),
      );
}

class _MobileHandoff extends LView<InviteController> {
  const _MobileHandoff();
  @override
  Widget buildView(BuildContext context, InviteController controller) {
    final t = context.t;
    final tr = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.related,
      children: [
        Text(
          controller.role == InviteRole.teacher
              ? tr.openTeacherInvitation
              : tr.openGuardianInvitation,
        ),
        Text(
          t(
            'Après installation, ouvrez à nouveau le lien reçu.',
            'After installing, open your invitation link again.',
          ),
        ),
        FilledButton(
          onPressed: controller.reopen,
          child: Text(t('Ouvrir dans l’application', 'Open in the app')),
        ),
        OutlinedButton(
          onPressed: () => controller.openStore(true),
          child: Text(
            t('Télécharger sur l’App Store', 'Download on the App Store'),
          ),
        ),
        OutlinedButton(
          onPressed: () => controller.openStore(false),
          child: Text(t('Disponible sur Google Play', 'Get it on Google Play')),
        ),
        TextButton(
          onPressed: controller.copyLink,
          child: Semantics(
            liveRegion: true,
            child: Text(
              controller.copied
                  ? t('Lien copié', 'Link copied')
                  : t('Copier le lien', 'Copy link'),
            ),
          ),
        ),
      ],
    );
  }
}

class _Review extends LView<InviteController> {
  const _Review();
  @override
  Widget buildView(BuildContext context, InviteController controller) {
    final tr = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        if (controller.action == InviteAction.switchAccount)
          Semantics(
            liveRegion: true,
            child: Text(
              controller.otherAccount == null
                  ? tr.invitationWrongAccount
                  : tr.invitationWrongAccountNamed(controller.otherAccount!),
            ),
          ),
        if (controller.registering) ...[
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(tr.invitationConfirmContact(controller.contact!)),
            value: controller.confirmed,
            onChanged: controller.busy ? null : controller.confirm,
          ),
          const _InvitationTerms(),
          if (controller.secret != null) ...[
            Text(tr.authenticatorSetup),
            SelectionArea(child: Text(controller.secret!)),
            TextField(
              controller: controller.factor,
              onChanged: controller.enterFactor,
              enabled: !controller.busy,
              decoration: InputDecoration(labelText: tr.authenticatorCode),
              keyboardType: TextInputType.number,
              autocorrect: false,
              enableSuggestions: false,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              onSubmitted: (_) => controller.authorize(),
            ),
          ],
        ],
        FilledButton(
          onPressed: controller.canSubmit ? controller.authorize : null,
          child: Text(switch (controller.action!) {
            InviteAction.register => tr.createAndAccept,
            InviteAction.accept => tr.invitationAcceptCta,
            InviteAction.signIn => context.t('Se connecter', 'Sign in'),
            InviteAction.switchAccount => tr.invitationSignOutSwitch,
          }, textAlign: TextAlign.center),
        ),
      ],
    );
  }
}

class _InvitationTerms extends LView<InviteController> {
  const _InvitationTerms();
  @override
  Widget buildView(BuildContext context, InviteController controller) {
    final tr = AppLocalizations.of(context)!;
    final terms = controller.terms;
    if (terms is LxError<AuthTerms>) {
      return Column(
        children: [
          Text(tr.termsUnavailable),
          TextButton(
            onPressed: controller.loadTerms,
            child: Text(tr.termsRetry),
          ),
        ],
      );
    }
    if (terms is! LxSuccess<AuthTerms>) return Text(tr.termsLoading);
    final document = terms.value.document;
    if (document == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextButton(
          onPressed: controller.busy
              ? null
              : () => showLevitDialog<void>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    constraints: const BoxConstraints(maxWidth: Desk.maxForm),
                    title: Text(document.title),
                    scrollable: true,
                    content: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: Desk.related,
                      children: [
                        if (document.status == 'draft') Text(tr.termsDraft),
                        for (final section in document.sections) ...[
                          Semantics(
                            header: true,
                            child: Text(
                              section.heading,
                              style: context.type.titleSmall,
                            ),
                          ),
                          for (final paragraph in section.paragraphs)
                            Text(paragraph),
                        ],
                      ],
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: Text(
                          MaterialLocalizations.of(ctx).closeButtonLabel,
                        ),
                      ),
                    ],
                  ),
                ),
          child: Text(tr.termsRead),
        ),
        if (terms.value.enforced)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(tr.termsAccept),
            value: controller.agreed,
            onChanged: controller.busy ? null : controller.agree,
          ),
      ],
    );
  }
}

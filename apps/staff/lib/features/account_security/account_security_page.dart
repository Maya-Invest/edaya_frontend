import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/widgets/scoped_dialog.dart';
import 'package:edaya_shared/passwordless.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/widgets/preferences.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'account_security_controller.dart';
import 'verification_form.dart';

class AccountSecurityPage extends LScopedView<AccountSecurityController> {
  const AccountSecurityPage({super.key, this.embedded = false});
  final bool embedded;

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<AccountSecurityController>(
      () => AccountSecurityController(
        scope.find<StaffSession>(),
        scope.find<StaffRouter>(),
        _discard,
      ),
    );
  }

  Future<bool> _discard(BuildContext context) async =>
      await showStaffDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          title: Text(
            ctx.t('Abandonner les modifications ?', 'Discard changes?'),
          ),
          content: Text(
            ctx.t(
              'La vérification en cours sera interrompue.',
              'The current verification will stop.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(ctx.t('Continuer', 'Keep editing')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(ctx.t('Abandonner', 'Discard')),
            ),
          ],
        ),
      ) ??
      false;

  @override
  Widget buildView(BuildContext context, AccountSecurityController controller) {
    final c = controller;
    final t = context.t;
    final tr = AppLocalizations.of(context)!;
    final busy = c.busy;
    final removal = c.removal;
    final editor = c.step != SecurityStep.methods;
    final access = c.access;
    final error = switch (c.error) {
      null => null,
      SecurityError.changed => t(
        'Le compte connecté a changé. Rechargez la page.',
        'The signed-in account changed. Reload to continue.',
      ),
      SecurityError.load => t(
        'Impossible de charger les paramètres de sécurité.',
        'Could not load your security settings.',
      ),
      SecurityError.saved => t(
        'Modification enregistrée. Actualisez la page pour voir les changements.',
        'Saved. Refresh to see your changes.',
      ),
      SecurityError.mutation => tr.accountActionFailed,
    };
    void guard(VoidCallback action) => c.guarded(context, action);
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.group,
      children: [
        if (busy) const LinearProgressIndicator(),
        if (error != null) ...[
          Semantics(
            liveRegion: true,
            child: Text(error, style: TextStyle(color: context.colors.error)),
          ),
          if (access == null)
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                onPressed: busy ? null : c.retry,
                child: Text(t('Actualiser', 'Refresh')),
              ),
            ),
        ],
        if (editor)
          Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: Desk.maxForm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: Desk.inset,
                children: [
                  if (c.step == SecurityStep.verify)
                    const ReauthenticationForm()
                  else
                    VerificationForm(key: ValueKey(c.step)),
                  TextButton(
                    onPressed: busy ? null : () => guard(c.cancel),
                    child: Text(
                      MaterialLocalizations.of(context).cancelButtonLabel,
                    ),
                  ),
                ],
              ),
            ),
          )
        else if (removal != null)
          StaffDialog(
            scroll: true,
            onDismiss: c.cancel,
            child: Align(
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: Desk.maxForm),
                child: DeskPanel(
                  children: [
                    Text(tr.unlinkIdentifier, style: context.type.titleMedium),
                    SelectionArea(child: Text(removal.value)),
                    Text(
                      c.canUnlink(removal)
                          ? t(
                              'Vous devrez vous reconnecter avec un autre moyen de connexion.',
                              'You will need to sign in again with another method.',
                            )
                          : t(
                              'Conservez un moyen de récupération.',
                              'Keep one recovery method.',
                            ),
                    ),
                    DeskGroup([
                      OutlinedButton(
                        autofocus: true,
                        onPressed: busy ? null : c.cancel,
                        child: Text(
                          MaterialLocalizations.of(context).cancelButtonLabel,
                        ),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: context.colors.error,
                          foregroundColor: context.colors.onError,
                        ),
                        onPressed: busy || !c.canUnlink(removal)
                            ? null
                            : c.unlink,
                        child: Text(t('Supprimer', 'Remove')),
                      ),
                    ]),
                  ],
                ),
              ),
            ),
          ),
        if (access != null && !editor) ...[
          DeskCollectionToolbar(
            heading: t('Moyens de connexion', 'Sign-in methods'),
            summary: context.labels.resultCount(access.methods.length),
            primary: OutlinedButton.icon(
              icon: const Icon(Icons.add, size: Desk.icon),
              onPressed: busy ? null : c.link,
              label: Text(t('Ajouter un moyen', 'Add method')),
            ),
          ),
          if (access.methods.isEmpty)
            Text(t('Aucun moyen de connexion.', 'No sign-in methods.')),
          for (final item in access.methods) ...[
            _MethodRow(item),
            const Divider(height: 1),
          ],
          _section(
            context,
            t('Application d’authentification', 'Authenticator app'),
            access.enrolled
                ? DeskStatus(t('Activée', 'Enabled'), tone: DeskTone.success)
                : OutlinedButton(
                    onPressed: busy ? null : c.enroll,
                    child: Text(t('Configurer', 'Set up')),
                  ),
            hint: access.enrolled
                ? null
                : t('Non configurée', 'Not configured'),
          ),
          Text(
            t(
              'Une vérification d’identité peut être demandée avant une modification.',
              'You may need to verify your identity before making changes.',
            ),
            style: context.type.bodySmall,
          ),
        ],
        if (!busy || access != null) ...[
          const Divider(height: 1),
          if (!editor && removal == null && c.showSessionEmail)
            SelectionArea(
              child: Text(c.account.email, style: context.type.bodyMedium),
            ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: Desk.related,
            runSpacing: Desk.related,
            children: [
              if (!embedded && !c.fromSupport)
                TextButton.icon(
                  onPressed: busy ? null : () => guard(c.support),
                  icon: const Icon(Icons.help_outline, size: Desk.icon),
                  label: Text(
                    t(
                      'Contacter l’assistance scolaire',
                      'Contact school support',
                    ),
                  ),
                ),
              TextButton.icon(
                onPressed: busy ? null : () => guard(c.signOut),
                icon: const Icon(Icons.logout, size: Desk.icon),
                label: Text(t('Se déconnecter', 'Sign out')),
              ),
            ],
          ),
        ],
      ],
    );
    final content = SingleChildScrollView(
      key: ValueKey((c.step, removal?.id)),
      child: embedded
          ? body
          : DeskPage(
              reading: true,
              title: t('Sécurité', 'Security'),
              body: body,
            ),
    );
    if (embedded) return content;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            guard(editor || removal != null ? c.cancel : c.close),
      },
      child: FocusScope(
        autofocus: true,
        child: Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Desk.related),
                  child: Row(
                    children: [
                      if (c.canClose)
                        CloseButton(onPressed: () => guard(c.close)),
                      const Spacer(),
                      const Preferences(),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(child: content),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _section(
    BuildContext context,
    String title,
    Widget trailing, {
    String? hint,
  }) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: Desk.inset,
    runSpacing: Desk.related,
    children: [
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        spacing: Desk.micro,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: context.type.titleMedium),
          ),
          if (hint != null) Text(hint, style: context.type.bodySmall),
        ],
      ),
      trailing,
    ],
  );
}

class _MethodRow extends LView<AccountSecurityController> {
  const _MethodRow(this.item);
  final SignInMethod item;
  @override
  Widget buildView(BuildContext context, AccountSecurityController controller) {
    final t = context.t;
    final c = controller;
    final promote = c.canPromote(item);
    final remove = c.canUnlink(item);
    final protections = [
      if (item.primary) t('Principal', 'Primary'),
      if (item.recovery) t('Récupération', 'Recovery'),
      if (c.isCurrentMethod(item)) t('Session actuelle', 'Current session'),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Desk.micro,
            children: [
              Text(
                item.phone ? t('Téléphone', 'Phone') : t('Courriel', 'Email'),
                style: context.type.bodySmall,
              ),
              SelectionArea(
                child: Text(item.value, style: context.type.titleSmall),
              ),
              if (protections.isNotEmpty)
                Text(
                  protections.join(' · '),
                  style: context.type.bodySmall?.copyWith(
                    color: context.colors.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
        PopupMenuButton<VoidCallback>(
          enabled: !c.busy,
          tooltip: t('Actions pour ${item.value}', 'Actions for ${item.value}'),
          onSelected: (action) => action(),
          itemBuilder: (_) => [
            if (promote)
              PopupMenuItem(
                value: () => c.promote(item),
                child: Text(t('Définir comme principal', 'Make primary')),
              ),
            PopupMenuItem(
              enabled: remove,
              value: () => c.requestRemoval(item),
              child: Text(
                remove
                    ? t('Supprimer', 'Remove')
                    : t(
                        'Ajoutez un autre moyen de récupération avant de supprimer celui-ci.',
                        'Add another recovery method before removing this one.',
                      ),
                style: remove ? TextStyle(color: context.colors.error) : null,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

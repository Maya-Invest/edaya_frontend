import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'school_event.dart';
import 'school_notifications_controller.dart';
import 'settings_editor_controller.dart';

String purposeTitle(BuildContext context, String purpose) =>
    purpose == 'business'
    ? context.t('Notifications scolaires', 'School alerts')
    : 'Invitations';

class SettingsEditor extends LScopedView<SettingsEditorController> {
  const SettingsEditor(this.mode, this.event, {super.key});
  final SettingsEdit mode;
  final SchoolEvent? event;

  @override
  List<Object?> get args => [mode, event];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => SettingsEditorController(
        scope.find<SchoolNotificationsController>(),
        mode,
        event,
        confirmDiscard,
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, SettingsEditorController controller) {
    final c = controller;
    final t = context.t;
    final issue = switch (c.error) {
      SettingsFailure.access => t('Accès refusé.', 'Access denied.'),
      SettingsFailure.stale => t(
        'Les réglages ont changé. Rechargez les données avant de reprendre.',
        'The settings have changed. Reload before editing again.',
      ),
      SettingsFailure.method => t(
        'Ce mode d’envoi n’est plus disponible.',
        'This delivery method is no longer available.',
      ),
      SettingsFailure.save => t(
        'Échec de l’enregistrement. Réessayez.',
        'Could not save. Try again.',
      ),
      null => null,
    };
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): c.cancel},
      child: FocusScope(
        node: c.focus,
        autofocus: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Desk.inset,
          children: [
            Text(switch (mode) {
              SettingsEdit.language => t(
                'Langue par défaut',
                'Default language',
              ),
              SettingsEdit.phone => t('Envois par téléphone', 'Phone delivery'),
              SettingsEdit.event => t(
                'Canaux de notification',
                'Notification channels',
              ),
            }, style: context.type.titleLarge),
            if (mode == SettingsEdit.language) ...[
              Text(
                t(
                  'Pour les invitations et les destinataires sans langue préférée.',
                  'For invitations and recipients without a preferred language.',
                ),
              ),
              DeskGroup([
                for (final locale in ['fr', 'en'])
                  ChoiceChip(
                    autofocus: locale == c.locale,
                    label: Text(locale == 'fr' ? 'Français' : 'English'),
                    selected: c.locale == locale,
                    onSelected: c.saving
                        ? null
                        : (_) => c.change('defaultLocale', locale),
                  ),
              ]),
            ] else if (mode == SettingsEdit.event) ...[
              Text(
                t(
                  'Les notifications intégrées restent actives.',
                  'In-app notifications always stay on.',
                ),
              ),
              for (final key in const ['email', 'push', 'sms'])
                CheckboxListTile(
                  autofocus: key == 'email',
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(channelName(key, context.labels)),
                  value: c.enabled(key),
                  onChanged: c.saving ? null : (value) => c.change(key, value),
                ),
            ] else if (c.failed) ...[
              Text(
                t(
                  'Modes d’envoi indisponibles.',
                  'Delivery methods unavailable.',
                ),
              ),
              TextButton(
                onPressed: c.loadMethods,
                child: Text(t('Réessayer', 'Retry')),
              ),
            ] else if (!c.ready)
              const LinearProgressIndicator()
            else
              for (final purpose in SettingsEditorController.purposes)
                _policy(context, c, purpose),
            if (issue != null)
              Semantics(
                liveRegion: true,
                child: Text(
                  issue,
                  style: TextStyle(color: context.colors.error),
                ),
              ),
            DeskGroup([
              if (c.error == SettingsFailure.stale)
                FilledButton(
                  onPressed: c.reload,
                  child: Text(t('Recharger', 'Reload')),
                )
              else
                FilledButton(
                  onPressed: c.canSave ? c.save : null,
                  child: Text(
                    c.saving
                        ? t('Enregistrement…', 'Saving…')
                        : t('Enregistrer', 'Save'),
                  ),
                ),
              TextButton(
                onPressed: c.saving ? null : c.cancel,
                child: Text(t('Annuler', 'Cancel')),
              ),
            ]),
            const Divider(height: 1),
          ],
        ),
      ),
    );
  }

  Widget _policy(
    BuildContext context,
    SettingsEditorController c,
    String purpose,
  ) {
    final t = context.t;
    final allowed = c.allowed(purpose);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(purposeTitle(context, purpose), style: context.type.titleSmall),
        for (final method in SettingsEditorController.methods)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(methodName(method, context.labels)),
            subtitle: !c.available(purpose, method)
                ? Text(t('Indisponible', 'Unavailable'))
                : c.reason(purpose, method) == null
                ? null
                : Text(
                    templateLabel(
                      'availabilityReason.${c.reason(purpose, method)}',
                      context.labels,
                    ),
                  ),
            value: allowed.contains(method),
            onChanged:
                c.saving ||
                    !allowed.contains(method) && !c.available(purpose, method)
                ? null
                : (value) => c.toggle(purpose, method, value == true),
          ),
        if (allowed.length > 1)
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Desk.related,
            children: [
              Text(t('Par défaut', 'Default')),
              for (final m in allowed)
                ChoiceChip(
                  label: Text(methodName(m, context.labels)),
                  selected: c.preferred(purpose) == m,
                  onSelected: c.saving || !c.available(purpose, m)
                      ? null
                      : (_) => c.change(purpose, m),
                ),
            ],
          ),
      ],
    );
  }
}

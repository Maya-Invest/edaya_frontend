import 'package:edaya_shared/passwordless.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/services/settings_controller.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'account_security_controller.dart';
import 'verification_controller.dart';

class ReauthenticationForm extends LScopedView<ReauthenticationController> {
  const ReauthenticationForm({super.key});
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<ReauthenticationController>(
      () => ReauthenticationController(scope.find<AccountSecurityController>()),
    );
  }

  @override
  Widget buildView(
    BuildContext context,
    ReauthenticationController controller,
  ) => PasswordlessLoginForm(
    controller: controller,
    keyboardSubmit: true,
    entryTitle: context.t('Confirmez votre identité', 'Confirm your identity'),
    subtitle: AppLocalizations.of(context)!.recentSignInHint,
  );
}

class VerificationForm extends LScopedView<VerificationController> {
  const VerificationForm({super.key});
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<VerificationController>(
      () => VerificationController(
        scope.find<AccountSecurityController>(),
        scope.find<SettingsController>(),
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, VerificationController controller) {
    final c = controller;
    final t = context.t;
    final tr = AppLocalizations.of(context)!;
    final busy = c.isBusy.value;
    final sent = c.sent;
    final enrollment = c.enrollment;
    final ready = c.ready;
    final message = switch (c.error) {
      null => null,
      VerificationError.invalid => tr.invalidContact,
      VerificationError.unavailable =>
        c.phone ? tr.phoneUnavailable : tr.messagingUnavailable,
      VerificationError.code => t(
        'Vérifiez le code ou recommencez la vérification.',
        'Check the code or restart verification.',
      ),
      VerificationError.delivery => tr.otpSendFailed,
      VerificationError.retry => tr.emailSendUnconfirmed,
      VerificationError.failed => tr.accountActionFailed,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        Text(
          enrollment ? tr.enableAuthenticator : tr.linkIdentifier,
          style: context.type.titleMedium,
        ),
        if (message != null)
          Semantics(
            liveRegion: true,
            child: Text(message, style: TextStyle(color: context.colors.error)),
          ),
        if (c.finished) ...[
          Text(tr.saveRecoveryCodes),
          if (c.codes != null) SelectionArea(child: Text(c.codes!)),
          OutlinedButton(
            onPressed: c.reveal,
            child: Text(
              c.codes == null
                  ? t('Afficher les codes', 'Show recovery codes')
                  : t('Masquer les codes', 'Hide recovery codes'),
            ),
          ),
          FilledButton(
            onPressed: c.codes == null ? null : c.submit,
            child: Text(tr.savedRecoveryCodes),
          ),
        ] else ...[
          if (enrollment) ...[
            if (sent) ...[
              Text(tr.authenticatorSetup),
              if (c.secret != null) SelectionArea(child: Text(c.secret!)),
              OutlinedButton(
                onPressed: c.reveal,
                child: Text(
                  c.secret == null
                      ? t('Afficher la clé', 'Show setup key')
                      : t('Masquer la clé', 'Hide setup key'),
                ),
              ),
            ] else
              Text(
                t(
                  'Utilisez une application pour générer un code à chaque connexion.',
                  'Use an authenticator app to generate a code when signing in.',
                ),
              ),
          ] else if (!sent) ...[
            if (c.delivery.retryable.value) ...[
              FilledButton(
                onPressed: busy ? null : () => c.resend('retry'),
                child: Text(tr.retryRequest),
              ),
              TextButton(
                onPressed: busy ? null : c.restart,
                child: Text(tr.changeContact),
              ),
            ] else ...[
              TextFormField(
                key: const Key('link-contact'),
                initialValue: c.contact,
                enabled: !busy,
                autofocus: true,
                autocorrect: false,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  labelText: c.delivery.phoneAvailable.value
                      ? c.delivery.emailAvailable.value
                            ? tr.contactLabel
                            : tr.phoneLabel
                      : tr.emailLabel,
                  helperText: c.phone ? tr.phoneCountryHint : null,
                  helperMaxLines: 4,
                ),
                onChanged: c.changeContact,
                onFieldSubmitted: (_) => c.submit(),
              ),
              if (c.phone && c.delivery.phoneAvailable.value)
                OtpMethodPicker(state: c.delivery, contact: c.contact),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: c.recovery,
                onChanged: busy ? null : c.changeRecovery,
                title: Text(tr.recoveryEligible),
                controlAffinity: ListTileControlAffinity.leading,
              ),
              if (c.delivery.remaining.value > 0)
                Text(tr.resendCountdown(c.delivery.remaining.value)),
            ],
          ],
          if (sent) ...[
            TextField(
              key: const Key('security-code'),
              autofocus: true,
              controller: c.code,
              keyboardType: TextInputType.number,
              enabled: !busy,
              autofillHints: const [AutofillHints.oneTimeCode],
              decoration: InputDecoration(
                labelText: enrollment ? tr.authenticatorCode : tr.otpLabel,
              ),
              onSubmitted: (_) => c.submit(),
            ),
            if (!enrollment) ...[
              OtpDeliveryControls(
                state: c.delivery,
                onResend: c.resend,
                onRetry: () => c.resend('retry'),
                onSms: () => c.resend('sms'),
                onWhatsApp: () => c.resend('whatsapp'),
              ),
              TextButton(
                onPressed: busy ? null : c.restart,
                child: Text(tr.changeContact),
              ),
            ],
          ],
          if (enrollment || sent || !c.delivery.retryable.value)
            FilledButton(
              key: const Key('security-submit'),
              onPressed: ready ? c.submit : null,
              child: Text(
                sent
                    ? tr.verifyCodeButton
                    : enrollment
                    ? t('Commencer', 'Get started')
                    : tr.sendCodeButton,
              ),
            ),
        ],
        if (busy) const LinearProgressIndicator(),
      ],
    );
  }
}

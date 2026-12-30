import 'localized_auth_error.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../../access/personal_task.dart';
import '../../l10n/l10n_extension.dart';
import 'app_session_controller.dart';
import 'login_page.dart';
import 'otp_delivery_state.dart';
import 'otp_delivery_controls.dart';
import '../../l10n/l10n_lookup.dart';

class AccountSecurityController extends LevitController with LevitTasksMixin {
  AccountSecurityController(this.auth, this.session);
  final AuthClient auth;
  final AppSessionController session;
  final _identifiers = LxVar<List<Map<String, dynamic>>>([], isSensitive: true);
  late final identifiers = _identifiers.asReadable;
  final _value = LxVar('', isSensitive: true);
  late final value = _value.asReadable;
  void changeValue(String next) => _value.value = next;
  final _channel = LxVar('email');
  late final channel = _channel.asReadable;
  void changeChannel(String next) => _channel.value = next;
  String get selectedChannel =>
      delivery.phoneAvailable.value ? channel.value : 'email';
  final _code = LxVar('', isSensitive: true);
  late final code = _code.asReadable;
  void changeCode(String next) => _code.value = next;
  final codeText = TextEditingController();
  late final delivery = OtpDeliveryState(
    auth,
    input: codeText,
    onInputChanged: (next) => _code.value = next,
    active: () => challengeSent.value,
    busy: () => isBusy.value,
  );
  final _challengeSent = LxVar(false);
  late final challengeSent = _challengeSent.asReadable;
  final _recoveryEligible = LxVar(false);
  late final recoveryEligible = _recoveryEligible.asReadable;
  void changeRecoveryEligible(bool next) => _recoveryEligible.value = next;
  final _error = LxVar('', isSensitive: true);
  late final error = _error.asReadable;
  final _totpEnabled = LxVar<bool?>(null);
  late final totpEnabled = _totpEnabled.asReadable;
  @override
  void onInit() {
    super.onInit();

    delivery.start();
    load();
  }

  @override
  Future<void> onClose() async {
    await delivery.onClose();
    codeText.dispose();
    await super.onClose();
  }

  Future<void> load() async {
    final security = await auth.authenticatorEnabled();
    if (security.isSuccess) _totpEnabled.value = security.data;

    final result = await auth.identifiers();
    if (result.isSuccess) {
      _identifiers.value = result.data ?? [];
    } else {
      _error.value = localizedAuthError(
        result.error,
        systemL10n().accountActionFailed,
      );
    }
  }

  void _deliveryError(AuthError? failure) {
    if (failure?.code == 'delivery_unavailable') {
      _challengeSent.value = false;
      _code.value = '';
      codeText.clear();
      _error.value = systemL10n().otpSendFailed;
    } else if (failure?.code == 'NETWORK_ERROR') {
      _error.value = systemL10n().emailSendUnconfirmed;
    } else {
      _error.value = localizedAuthError(
        failure,
        systemL10n().accountActionFailed,
      );
    }
  }

  Future<void> link() async {
    if (isBusy.value) return;
    if (!challengeSent.value) {
      final identifier = LoginIdentifier.detect(value.value);
      if (identifier?.kind == 'email' && !delivery.emailAvailable.value) {
        _error.value = systemL10n().messagingUnavailable;
        return;
      }
      if (identifier?.kind == 'phone' &&
          (!delivery.phoneAvailable.value ||
              delivery.phoneMethods.value.isNotEmpty &&
                  delivery.selectedMethod(value.value) == null)) {
        _error.value = systemL10n().phoneUnavailable;
        return;
      }
      if (identifier == null || identifier.kind != selectedChannel) {
        _error.value = systemL10n().invalidContact;
        return;
      }
      _value.value = identifier.value;
    }
    await runJoin('link', (task) async {
      _error.value = '';
      final result = challengeSent.value
          ? await auth.verifyIdentifier(code.value.trim())
          : await auth.linkIdentifier(
              value: value.value.trim(),
              channel: selectedChannel == 'phone'
                  ? delivery.selectedMethod(value.value) ?? 'phone'
                  : 'email',
              recoveryEligible: recoveryEligible.value,
              locale: systemL10n().localeName.startsWith('en') ? 'en' : 'fr',
            );
      task.throwIfCancelled();
      delivery.refresh();
      if (!result.isSuccess) {
        _deliveryError(result.error);
        return;
      }
      if (challengeSent.value) {
        _challengeSent.value = false;
        _value.value = '';
        _code.value = '';
        codeText.clear();
        await load();
        task.throwIfCancelled();
      } else {
        delivery.refresh();
        _challengeSent.value = true;
      }
    }, metadata: personalTask);
  }

  Future<void> resend({String action = 'resend'}) async {
    if (action == 'retry'
        ? !delivery.retryable.value
        : action == 'sms'
        ? !delivery.canSms
        : action == 'whatsapp'
        ? !delivery.canWhatsApp
        : !delivery.canResend) {
      return;
    }
    await runJoin('resend-link', (task) async {
      _error.value = '';
      final result = action == 'retry'
          ? await auth.retryOtpRequest()
          : await auth.resendOtp(action: action);
      task.throwIfCancelled();
      delivery.refresh();
      if (!result.isSuccess) {
        _deliveryError(result.error);
      } else {
        _code.value = '';
        codeText.clear();
      }
    }, metadata: personalTask);
  }

  Future<void> selectPrimary(String id) async {
    if (isBusy.value) return;
    await runJoin('select-primary', (task) async {
      _error.value = '';
      final result = await auth.selectMessagingPrimary(id);
      task.throwIfCancelled();
      if (result.isSuccess) {
        await load();
        task.throwIfCancelled();
      } else {
        _error.value = localizedAuthError(
          result.error,
          systemL10n().accountActionFailed,
        );
      }
    }, metadata: personalTask);
  }

  Future<void> unlink(String id) async {
    await runJoin('unlink', (task) async {
      final result = await auth.unlinkIdentifier(id);
      task.throwIfCancelled();
      if (!result.isSuccess) {
        _error.value = localizedAuthError(
          result.error,
          systemL10n().accountActionFailed,
        );
        return;
      }
      await session.signOut();
      task.throwIfCancelled();
    }, metadata: personalTask);
  }
}

class AccountSecurityPage extends LScopedView<AccountSecurityController> {
  const AccountSecurityPage({super.key, this.embedded = false});
  final bool embedded;
  @override
  void onConfigureScope(LevitScope scope) =>
      scope.put<AccountSecurityController>(
        () => AccountSecurityController(
          scope.find<AuthClient>(),
          scope.find<AppSessionController>(),
        ),
      );
  @override
  Widget buildView(BuildContext context, AccountSecurityController controller) {
    return Scaffold(
      appBar: embedded ? null : AppBar(title: Text(context.tr.accountSecurity)),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        children: [
          Text(context.tr.recentSignInHint),
          if (controller.error.value.isNotEmpty)
            Text(
              controller.error.value,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          for (final identifier in controller.identifiers.value)
            ListTile(
              title: Text(identifier['value'] as String),
              subtitle:
                  controller.identifiers.value
                          .where((row) => row['kind'] == identifier['kind'])
                          .length <
                      2
                  ? null
                  : identifier['messagingPrimary'] == true
                  ? Text(context.tr.messagingPrimary)
                  : Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        onPressed: controller.isBusy.value
                            ? null
                            : () => controller.selectPrimary(
                                identifier['id'] as String,
                              ),
                        child: Text(context.tr.messagingMakePrimary),
                      ),
                    ),
              trailing: IconButton(
                icon: const Icon(Icons.link_off),
                tooltip: context.tr.unlinkIdentifier,
                onPressed: controller.isBusy.value
                    ? null
                    : () async {
                        final confirmed = await showLevitDialog<bool>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: Text(context.tr.unlinkIdentifier),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context, false),
                                child: Text(
                                  MaterialLocalizations.of(
                                    context,
                                  ).cancelButtonLabel,
                                ),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(context, true),
                                child: Text(
                                  MaterialLocalizations.of(
                                    context,
                                  ).okButtonLabel,
                                ),
                              ),
                            ],
                          ),
                        );
                        if (confirmed == true) {
                          await controller.unlink(identifier['id'] as String);
                        }
                      },
              ),
            ),
          const SizedBox(height: 24),
          Text(
            context.tr.linkIdentifier,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (!controller.challengeSent.value) ...[
            if (controller.delivery.phoneAvailable.value)
              DropdownButtonFormField<String>(
                key: const Key('auth-link-channel'),
                initialValue: controller.selectedChannel,
                items: [
                  DropdownMenuItem(
                    value: 'email',
                    child: Text(context.tr.emailLabel),
                  ),
                  if (controller.delivery.phoneAvailable.value)
                    DropdownMenuItem(
                      value: 'phone',
                      child: Text(context.tr.phoneLabel),
                    ),
                ],
                onChanged: controller.isBusy.value
                    ? null
                    : (value) {
                        if (value != null) controller.changeChannel(value);
                      },
              ),
            TextFormField(
              key: const Key('auth-link-contact'),
              onChanged: (next) => controller.changeValue(next),
              enabled: !controller.isBusy.value,
              keyboardType: controller.selectedChannel == 'email'
                  ? TextInputType.emailAddress
                  : TextInputType.phone,
              decoration: InputDecoration(
                labelText: controller.selectedChannel == 'email'
                    ? context.tr.emailLabel
                    : context.tr.phoneCountryHint,
              ),
            ),
            if (controller.selectedChannel == 'phone')
              OtpMethodPicker(
                state: controller.delivery,
                contact: controller.value.value,
              ),
            CheckboxListTile(
              value: controller.recoveryEligible.value,
              onChanged: (value) =>
                  controller.changeRecoveryEligible(value ?? false),
              title: Text(context.tr.recoveryEligible),
            ),
          ] else
            TextFormField(
              key: const Key('auth-link-code'),
              controller: controller.codeText,
              enabled: !controller.isBusy.value,
              onChanged: (next) => controller.changeCode(next),
              decoration: InputDecoration(
                labelText: context.tr.otpLabel,
                helperText:
                    controller.delivery.isTestAutofilled(controller.code.value)
                    ? context.tr.testCodeAutofilled
                    : null,
                helperMaxLines: 3,
              ),
            ),
          if (!controller.challengeSent.value &&
              controller.delivery.remaining.value > 0)
            Text(
              context.tr.resendCountdown(controller.delivery.remaining.value),
            ),
          FilledButton(
            key: const Key('auth-link-submit'),
            onPressed:
                controller.isBusy.value ||
                    (!controller.challengeSent.value &&
                        controller.delivery.remaining.value > 0) ||
                    (controller.challengeSent.value &&
                        controller.delivery.status.value?.lifecycle !=
                            'pending')
                ? null
                : controller.link,
            child: Text(
              controller.challengeSent.value
                  ? context.tr.verifyCodeButton
                  : context.tr.sendCodeButton,
            ),
          ),
          if (controller.challengeSent.value)
            OtpDeliveryControls(
              state: controller.delivery,
              onResend: () => controller.resend(),
              onWhatsApp: () => controller.resend(action: 'whatsapp'),
              onSms: () => controller.resend(action: 'sms'),
              onRetry: () => controller.resend(action: 'retry'),
            ),
          const SizedBox(height: 24),
          if (controller.totpEnabled.value == false)
            OutlinedButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (context) => LoginPage(
                    appTitle: context.tr.accountSecurity,
                    subtitle: context.tr.authenticatorSetup,
                    defaultEmail: '',
                    startWithEnrollment: true,
                    onSignInSuccess: () async {
                      if (context.mounted) Navigator.of(context).pop();
                      await controller.load();
                    },
                  ),
                ),
              ),
              child: Text(context.tr.enableAuthenticator),
            ),
        ],
      ),
    );
  }
}

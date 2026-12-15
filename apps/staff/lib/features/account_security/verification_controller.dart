import 'dart:async';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_shared/passwordless.dart';
import 'package:edaya_staff/services/settings_controller.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'account_security_controller.dart';

/// The login challenge must verify the current user, never switch to another
/// account while editing the first account's credentials.
class ReauthenticationController extends LoginController {
  ReauthenticationController(AccountSecurityController owner)
    : super(
        authClient: owner.newChallenge(),
        session: _SameAccount(owner),
        defaultEmail: owner.account.email,
        // The parent refresh removes this editor. Let its OTP task finish
        // independently before that scope is disposed.
        onSignInSuccess: () async => unawaited(owner.reauthenticated()),
      );
}

class _SameAccount implements LoginSession {
  _SameAccount(this.owner);
  final AccountSecurityController owner;
  @override
  Future<String?> completeSignIn(AuthUser signedInUser) async {
    if (!owner.current) return '';
    if (signedInUser.id != owner.account.id) {
      owner.accountChanged();
      return '';
    }
    return null;
  }

  @override
  Future<void> clearForApiUrlChange() =>
      throw UnsupportedError('Staff uses a fixed Rust origin');
}

enum VerificationError { invalid, unavailable, code, delivery, retry, failed }

class VerificationController extends LevitController
    with LevitReactiveTasksMixin {
  VerificationController(this.owner, this.settings)
    : auth = owner.newChallenge(),
      enrollment = owner.step == SecurityStep.enroll;
  final AccountSecurityController owner;
  final SettingsController settings;
  final AuthClient auth;
  final bool enrollment;
  late final _contact = own(LxVar(owner.linkContact, isSensitive: true));
  String get contact => _contact.value;
  bool get phone =>
      RegExp(r'^[+\d(]').hasMatch(contact.trim()) && !contact.contains('@');
  late final _recovery = own(LxVar(owner.recovery, isSensitive: true));
  bool get recovery => _recovery.value;
  final _sent = LxVar(false, isSensitive: true);
  bool get sent => _sent.value;
  final _secret = LxVar('', isSensitive: true);
  final _codes = LxVar<List<String>>(const [], isSensitive: true);
  final _visible = LxVar(false, isSensitive: true);
  String? get secret => _visible.value ? _secret.value : null;
  String? get codes => _visible.value ? _codes.value.join('\n') : null;
  bool get finished => _codes.value.isNotEmpty;
  final _error = LxVar<VerificationError?>(null, isSensitive: true);
  VerificationError? get error => _error.value;
  late final code = own(TextEditingController());
  late final OtpDeliveryState delivery;
  bool get active =>
      !isClosed &&
      !isClosing &&
      owner.current &&
      owner.step == (enrollment ? SecurityStep.enroll : SecurityStep.link);
  bool get ready =>
      active &&
      !isBusy.value &&
      (enrollment ||
          (!delivery.retryable.value &&
              (sent
                  ? delivery.status.value?.lifecycle == 'pending' &&
                        !delivery.expired.value
                  : delivery.remaining.value == 0)));

  @override
  void didAttachToScope(LevitScope scope, {String? key}) {
    super.didAttachToScope(scope, key: key);
    if (enrollment) return;
    delivery = scope.put<OtpDeliveryState>(
      () => OtpDeliveryState(
        auth,
        input: code,
        onInputChanged: (_) {},
        active: () => sent,
        busy: () => isBusy.value,
      ),
    );
    delivery.start();
  }

  void changeContact(String value) {
    _error.value = null;
    _contact.value = owner.linkContact = value;
    owner.markDirty();
  }

  void changeRecovery(bool? value) {
    _recovery.value = owner.recovery = value == true;
    owner.markDirty();
  }

  void reveal() => _visible.value = !_visible.value;

  void restart() {
    if (!active || isBusy.value) return;
    auth.clearCredentials();
    _sent.value = false;
    _error.value = null;
    code.clear();
    delivery.refresh();
  }

  Future<void> submit() async {
    if (!ready) return;
    if (finished) {
      if (_visible.value) await owner.completed();
      return;
    }
    if (sent && code.text.trim().isEmpty) {
      _error.value = VerificationError.code;
      return;
    }
    if (enrollment) {
      if (!sent) {
        await _run(auth.beginTotpEnrollment);
      } else {
        await _run(() => auth.confirmTotp(code.text.trim()), verify: true);
      }
      return;
    }
    if (sent) {
      await _run(() => auth.verifyIdentifier(code.text.trim()), verify: true);
      return;
    }
    final input = LoginIdentifier.detect(contact);
    if (input == null) {
      _error.value = VerificationError.invalid;
      return;
    }
    final channel = input.kind == 'email'
        ? 'email'
        : delivery.selectedMethod(contact);
    if (input.kind == 'email'
        ? !delivery.emailAvailable.value
        : !delivery.phoneAvailable.value ||
              (channel == null && delivery.phoneMethods.value.isNotEmpty)) {
      _error.value = VerificationError.unavailable;
      return;
    }
    await _run(
      () => auth.linkIdentifier(
        value: input.value,
        channel: channel ?? 'phone',
        locale: settings.language,
        recoveryEligible: recovery,
      ),
    );
  }

  Future<void> resend([String action = 'resend']) async {
    if (!active || enrollment || isBusy.value) return;
    final canSend = switch (action) {
      'retry' => delivery.retryable.value,
      'sms' => delivery.canSms,
      'whatsapp' => delivery.canWhatsApp,
      'resend' => delivery.canResend,
      _ => false,
    };
    if (!canSend) return;
    await _run(
      () => action == 'retry'
          ? auth.retryOtpRequest()
          : auth.resendOtp(action: action),
    );
  }

  Future<void> _run<T>(
    Future<AuthResult<T>> Function() send, {
    bool verify = false,
  }) async {
    _error.value = null;
    owner.markDirty();
    var completed = false;
    try {
      await runJoin<void>('verify', (task) async {
        try {
          final result = await send();
          if (task.isCancelled || !active) return;
          if (result.error != null) throw result.error!;
          code.clear();
          if (!verify) {
            _sent.value = true;
            if (enrollment) _secret.value = auth.enrollmentSecret ?? '';
            return;
          }
          if (enrollment) {
            if ((result.data as AuthUser).id != owner.account.id) {
              return owner.accountChanged();
            }
            _secret.value = '';
            _visible.value = false;
            _codes.value = List.of(auth.recoveryCodes);
            auth.recoveryCodes = [];
            if (finished) return;
          }
          completed = true;
        } catch (e) {
          if (!active || task.isCancelled) return;
          if (e is AuthError && owner.needsVerification(e)) {
            return owner.requireVerification();
          }
          if (e is AuthError && e.code == 'delivery_unavailable') {
            _sent.value = false;
          }
          _error.value = auth.canRetryOtpRequest
              ? VerificationError.retry
              : verify
              ? VerificationError.code
              : enrollment
              ? VerificationError.failed
              : VerificationError.delivery;
        } finally {
          if (!completed && !enrollment && active) delivery.refresh();
        }
      }, metadata: privateTask);
    } on LevitTaskCancelledException {
      return;
    }
    // Closing the editor disposes this scope. Finish its task before asking
    // the parent to close the editor and refresh the account.
    if (completed && active) await owner.completed();
  }

  @override
  Future<void> onClose() async {
    auth.clearCredentials();
    await super.onClose();
  }
}

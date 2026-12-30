import 'localized_auth_error.dart';
import 'dart:async';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../../access/personal_task.dart';
import 'package:levit_flutter/utilities.dart';
import 'package:flutter/widgets.dart';
import 'otp_delivery_state.dart';

import '../../l10n/l10n_lookup.dart';
import '../../config/api_base_url_config.dart';
import '../../config/developer_settings_config.dart';
import 'login_session.dart';

enum LoginMode {
  enterEmail,
  teacherCode,
  verifyOtp,
  register,
  verifyTotp,
  recovery,
  enrollTotp,
  saveRecoveryCodes,
}

class LoginController extends LevitController
    with LevitTasksMixin, LevitTimeMixin {
  LoginController({
    required AuthClient authClient,
    required LoginSession session,
    required String defaultEmail,
    this.startWithEnrollment = false,
    this.clearInvitation,
    this.resumeInvitationAfterSignIn,
    required Future<void> Function() onSignInSuccess,
  }) : _authClient = authClient,
       _session = session,
       _onSignInSuccess = onSignInSuccess {
    _email.value = defaultEmail;
  }

  final bool startWithEnrollment;
  final Future<void> Function()? clearInvitation;
  final bool Function()? resumeInvitationAfterSignIn;
  final _registrationEligible = LxVar(false);
  late final registrationEligible = _registrationEligible.asReadable;
  void _discardProof() {
    cancelTimer('registration-proof');
    _authClient.registration = null;
  }

  final AuthClient _authClient;
  final LoginSession _session;
  final Future<void> Function() _onSignInSuccess;
  final _email = LxVar('', isSensitive: true);
  late final email = _email.asReadable;
  final _otp = LxVar('', isSensitive: true);
  late final otp = _otp.asReadable;
  void changeOtp(String next) => _otp.value = next;
  late final otpText = own(
    TextEditingController(),
    dispose: (field) => field.dispose(),
  );
  late final OtpDeliveryState delivery;
  void _setOtp(String value) {
    _otp.value = value;
    otpText.text = value;
  }

  final _enrollmentSecret = LxVar('', isSensitive: true);
  late final enrollmentSecret = _enrollmentSecret.asReadable;
  final _recoveryCodes = LxVar<List<String>>([], isSensitive: true);
  late final recoveryCodes = _recoveryCodes.asReadable;
  AuthUser? _completedUser;
  final _terms = LxVar<AuthTerms?>(null);
  late final terms = _terms.asReadable;
  final _termsAccepted = LxVar(false);
  late final termsAccepted = _termsAccepted.asReadable;
  final _termsLoading = LxVar(true);
  late final termsLoading = _termsLoading.asReadable;
  final _termsLoadError = LxVar(false);
  late final termsLoadError = _termsLoadError.asReadable;
  String? _termsLocale;
  String? _acceptedIdentifier;
  int _termsRequest = 0;
  bool _closed = false;

  bool get termsReady =>
      terms.value != null &&
      !termsLoading.value &&
      !termsLoadError.value &&
      (!terms.value!.enforced ||
          (terms.value!.document != null &&
              termsAccepted.value &&
              _acceptedIdentifier == email.value.trim().toLowerCase()));

  void setTermsAccepted(bool accepted) {
    _termsAccepted.value = accepted;
    _acceptedIdentifier = accepted ? email.value.trim().toLowerCase() : null;
  }

  void setEmail(String value) {
    if (value.trim().toLowerCase() != email.value.trim().toLowerCase()) {
      setTermsAccepted(false);
      _discardProof();
    }
    _email.value = value;
  }

  Future<void> loadTerms({String? locale}) async {
    final selectedLocale =
        locale ?? (systemL10n().localeName.startsWith('en') ? 'en' : 'fr');
    final request = ++_termsRequest;
    final previous = terms.value?.document;
    if (_termsLocale != selectedLocale) setTermsAccepted(false);
    _termsLocale = selectedLocale;
    _termsLoading.value = true;
    _termsLoadError.value = false;
    final result = await _authClient.getTerms(locale: selectedLocale);
    if (_closed || request != _termsRequest) return;
    if (!result.isSuccess || result.data == null) {
      _terms.value = null;
      setTermsAccepted(false);
      _termsLoadError.value = true;
    } else {
      final document = result.data!.document;
      if (previous?.version != document?.version ||
          previous?.documentHash != document?.documentHash) {
        setTermsAccepted(false);
      }
      _terms.value = result.data;
    }
    _termsLoading.value = false;
  }

  bool get connectionUnavailable => false;

  void retryTerms(String locale) {
    if (termsLoading.value || isBusy.value) return;
    if (delivery.discoverySucceeded == false) delivery.discoverMethods();
    unawaited(loadTerms(locale: locale));
  }

  void syncTermsLocale(String locale) {
    if (!startWithEnrollment && _termsLocale != locale) {
      loadTerms(locale: locale);
    }
  }

  final _errorMessage = LxVar('', isSensitive: true);
  late final errorMessage = _errorMessage.asReadable;
  final _mode = LxVar(LoginMode.enterEmail);
  late final mode = _mode.asReadable;
  void changeMode(LoginMode next) => _mode.value = next;

  @override
  void onInit() {
    super.onInit();

    if (!startWithEnrollment) loadTerms();

    if (startWithEnrollment) {
      _mode.value = LoginMode.enrollTotp;
      beginEnrollment();
    }
  }

  // Levit attaches the registration after onInit. Register delivery in the
  // same route scope so its polling and observer end with this login.
  @override
  void didAttachToScope(LevitScope scope, {String? key}) {
    super.didAttachToScope(scope, key: key);
    delivery = scope.put<OtpDeliveryState>(
      () => OtpDeliveryState(
        _authClient,
        input: otpText,
        onInputChanged: (next) => _otp.value = next,
        active: () => mode.value == LoginMode.verifyOtp,
        busy: () => isBusy.value,
      ),
    );
    delivery.start();
  }

  @override
  Future<void> onClose() async {
    _closed = true;
    _discardProof();
    await super.onClose();
  }

  Future<void> beginEnrollment() async {
    await runJoin('enroll-totp', (task) async {
      final result = await _authClient.beginTotpEnrollment();
      task.throwIfCancelled();
      if (!result.isSuccess) {
        _errorMessage.value = localizedAuthError(
          result.error,
          systemL10n().signInFailed,
        );
        return;
      }
      _enrollmentSecret.value = _authClient.enrollmentSecret ?? '';
    }, metadata: personalTask);
  }

  void showEmailEntry() {
    _afterSocial = null;
    _discardProof();
    setTermsAccepted(false);
    _errorMessage.value = '';
    _setOtp('');
    _mode.value = LoginMode.enterEmail;
  }

  /// Switch the signed-out flow to a new API and request its terms and methods.
  Future<bool> changeApiUrl(String? url) async {
    if (DeveloperSettingsConfig.production ||
        startWithEnrollment ||
        isBusy.value) {
      return false;
    }
    final changed = await runJoin('change-api-url', (task) async {
      if (!await ApiBaseUrlConfig.saveOverride(url)) return false;
      _authClient.clearCredentials();
      if (!_closed) {
        showEmailEntry();
        _completedUser = null;
        _recoveryCodes.value = [];
        _enrollmentSecret.value = '';
        _registrationEligible.value = false;
        _terms.value = null;
        delivery.refresh();
        delivery.discoverMethods();
        unawaited(loadTerms(locale: _termsLocale));
      }
      await clearInvitation?.call();
      task.throwIfCancelled();
      await _session.clearForApiUrlChange();
      task.throwIfCancelled();
      return true;
    }, metadata: personalTask);
    return changed;
  }

  Future<void> submit() async {
    if (isBusy.value) return;
    switch (mode.value) {
      case LoginMode.teacherCode:
        if (!termsReady) return;
        await runJoin('teacher-code', (task) async {
          final document = terms.value?.document;
          final result = await _authClient.teacherCode(
            otp.value,
            terms.value!.enforced && document != null
                ? AuthTermsAcceptance(
                    version: document.version,
                    locale: document.locale,
                    accepted: true,
                  )
                : null,
          );
          task.throwIfCancelled();
          if (result.error?.code == 'terms_version_changed' ||
              result.error?.code == 'terms_acceptance_required') {
            setTermsAccepted(false);
            await loadTerms();
            task.throwIfCancelled();
            _errorMessage.value = systemL10n().termsChanged;
            return;
          }
          if (result.error?.code == 'invalid_code') {
            _errorMessage.value = systemL10n().teacherQuickInvalid;
            return;
          }
          _setOtp('');
          await _finishAuth(result);
          task.throwIfCancelled();
        }, metadata: personalTask);
      case LoginMode.register:
        await createAccount();
      case LoginMode.enterEmail:
        await sendCode();
      case LoginMode.verifyOtp:
        await verifyOtp();
      case LoginMode.verifyTotp:
        await _factor(_authClient.verifyTotp);
      case LoginMode.recovery:
        await _factor(_authClient.recover);
      case LoginMode.enrollTotp:
        await _factor(_authClient.confirmTotp);
      case LoginMode.saveRecoveryCodes:
        final user = _completedUser;
        if (user != null) {
          _recoveryCodes.value = [];
          _authClient.recoveryCodes = [];
          await runJoin(
            'complete-session',
            (task) => _completeSession(user),
            metadata: personalTask,
          );
        }
    }
  }

  Future<void> sendCode() async {
    _errorMessage.value = '';
    final identifier = LoginIdentifier.detect(email.value);
    if (identifier == null) {
      _errorMessage.value = systemL10n().invalidContact;
      return;
    }
    if (identifier.kind == 'email' && !delivery.emailAvailable.value) {
      _errorMessage.value = systemL10n().messagingUnavailable;
      return;
    }
    if (identifier.kind == 'phone' &&
        (!delivery.phoneAvailable.value ||
            delivery.phoneMethods.value.isNotEmpty &&
                delivery.selectedMethod(identifier.value) == null)) {
      _errorMessage.value = delivery.emailAvailable.value
          ? systemL10n().phoneUnavailable
          : systemL10n().messagingUnavailable;
      return;
    }
    if (!termsReady) {
      _errorMessage.value = termsLoadError.value
          ? systemL10n().termsUnavailable
          : systemL10n().termsRequired;
      return;
    }
    await runJoin('send-otp', (task) async {
      final document = terms.value?.document;
      final result = await _authClient.sendOtp(
        termsAcceptance: terms.value!.enforced && document != null
            ? AuthTermsAcceptance(
                version: document.version,
                locale: document.locale,
                accepted: true,
              )
            : null,
        value: identifier.value,
        channel: identifier.kind == 'phone'
            ? delivery.selectedMethod(identifier.value) ?? 'phone'
            : 'email',
        locale: systemL10n().localeName.startsWith('en') ? 'en' : 'fr',
      );
      task.throwIfCancelled();
      delivery.refresh();
      if (!result.isSuccess) {
        if (_deliveryFailure(result.error?.code)) return;
        if (result.error?.code == 'terms_version_changed' ||
            result.error?.code == 'terms_acceptance_required') {
          setTermsAccepted(false);
          await loadTerms();
          task.throwIfCancelled();
          _errorMessage.value = result.error?.code == 'terms_version_changed'
              ? systemL10n().termsChanged
              : systemL10n().termsRequired;
        } else {
          _errorMessage.value = result.error?.code == 'terms_unavailable'
              ? systemL10n().termsUnavailable
              : localizedAuthError(result.error, systemL10n().otpSendFailed);
        }
        return;
      }
      _setOtp('');
      delivery.refresh();
      _mode.value = LoginMode.verifyOtp;
    }, metadata: personalTask);
  }

  Future<void> verifyOtp() async {
    _errorMessage.value = '';
    await runJoin('verify-otp', (task) async {
      final result = await _authClient.signInWithEmailOtp(
        email: email.value.trim(),
        otp: otp.value.trim(),
      );
      task.throwIfCancelled();
      await _finishAuth(result);
      task.throwIfCancelled();
    }, metadata: personalTask);
  }

  Future<void> resendOtp({String action = 'resend'}) async {
    if (action == 'retry'
        ? !delivery.retryable.value
        : action == 'sms'
        ? !delivery.canSms
        : action == 'whatsapp'
        ? !delivery.canWhatsApp
        : !delivery.canResend) {
      return;
    }
    _errorMessage.value = '';
    await runJoin('resend-otp', (task) async {
      final result = action == 'retry'
          ? await _authClient.retryOtpRequest()
          : await _authClient.resendOtp(action: action);
      task.throwIfCancelled();
      delivery.refresh();
      if (!result.isSuccess) {
        if (_deliveryFailure(result.error?.code)) return;
        if (result.error?.code == 'terms_version_changed' ||
            result.error?.code == 'terms_acceptance_required') {
          setTermsAccepted(false);
          await loadTerms();
          task.throwIfCancelled();
          _errorMessage.value = result.error?.code == 'terms_version_changed'
              ? systemL10n().termsChanged
              : systemL10n().termsRequired;
        } else {
          _errorMessage.value = result.error?.code == 'terms_unavailable'
              ? systemL10n().termsUnavailable
              : localizedAuthError(result.error, systemL10n().otpSendFailed);
        }
      } else {
        _setOtp('');
      }
    }, metadata: personalTask);
  }

  Future<void> _factor(
    Future<AuthResult<AuthUser>> Function(String) action,
  ) async {
    _errorMessage.value = '';
    await runJoin('verify-factor', (task) async {
      await _finishAuth(await action(otp.value.trim()));
      task.throwIfCancelled();
    }, metadata: personalTask);
  }

  bool _deliveryFailure(String? code) {
    if (code == 'delivery_unavailable') {
      showEmailEntry();
      _errorMessage.value = systemL10n().otpSendFailed;
      return true;
    }
    if (code == 'NETWORK_ERROR') {
      _errorMessage.value = systemL10n().emailSendUnconfirmed;
      return true;
    }
    return false;
  }

  Future<void> createAccount() async {
    final offer = _authClient.registration;
    if (offer == null || !registrationEligible.value || !termsReady) return;
    await runJoin('register', (task) async {
      _errorMessage.value = '';
      final document = terms.value?.document;
      final accepted = terms.value?.enforced == true && document != null
          ? AuthTermsAcceptance(
              version: document.version,
              locale: document.locale,
              accepted: true,
            )
          : null;
      final result = await _authClient.completeRegistration(offer, accepted);
      task.throwIfCancelled();
      if (_closed) return;
      switch (result.error?.code) {
        case 'terms_version_changed':
        case 'terms_acceptance_required':
          setTermsAccepted(false);
          await loadTerms();
          _errorMessage.value = systemL10n().termsChanged;
          return;
        case 'registration_unavailable':
          _registrationEligible.value = false;
          return;
        case 'NETWORK_ERROR':
        case 'authentication_unavailable':
          final session = await _authClient.getSession();
          if (_closed) return;
          final user = session.data?.user;
          if (user != null &&
              user.email.toLowerCase() == email.value.trim().toLowerCase()) {
            _discardProof();
            await _completeSession(user);
            task.throwIfCancelled();
            return;
          }
          showEmailEntry();
          _errorMessage.value = systemL10n().restartEmailVerification;
          return;
        case 'registration_expired':
          showEmailEntry();
          _errorMessage.value = systemL10n().restartEmailVerification;
          return;
      }
      _discardProof();
      await _finishAuth(result);
      task.throwIfCancelled();
    }, metadata: personalTask);
  }

  bool get needsRecoveryContact => !_authClient.pendingRecoveryEligible;
  void useRecovery() {
    if (needsRecoveryContact) {
      showEmailEntry();
      return;
    }
    _setOtp('');
    _mode.value = LoginMode.recovery;
  }

  Future<void> Function()? _afterSocial;
  Future<void> finishSocial(
    AuthResult<AuthUser> result,
    Future<void> Function()? onAuthenticated,
  ) async {
    _afterSocial =
        result.isSuccess ||
            result.error?.code == 'totp_required' ||
            result.error?.code == 'enrollment_required'
        ? onAuthenticated
        : null;
    await _finishAuth(result);
  }

  Future<void> _finishAuth(AuthResult<AuthUser> result) async {
    if (_closed) {
      _discardProof();
      return;
    }
    if (result.error?.code == 'reauthentication_required' &&
        (mode.value == LoginMode.verifyTotp ||
            mode.value == LoginMode.enrollTotp ||
            mode.value == LoginMode.recovery)) {
      showEmailEntry();
      _errorMessage.value = systemL10n().restartEmailVerification;
      return;
    }
    final offer = _authClient.registration;
    if (result.error?.code == 'registration_required' && offer != null) {
      _setOtp('');
      _registrationEligible.value = offer.eligible;
      _mode.value = LoginMode.register;
      debounce(
        'registration-proof',
        Duration(
          milliseconds:
              offer.expiresAt.toInt() - DateTime.now().millisecondsSinceEpoch,
        ),
        () {
          if (!_closed && mode.value == LoginMode.register && !isBusy.value) {
            showEmailEntry();
            _errorMessage.value = systemL10n().restartEmailVerification;
          }
        },
      );
      return;
    }
    if (result.error?.code == 'totp_required') {
      _setOtp('');
      _mode.value = LoginMode.verifyTotp;
      return;
    }
    if (result.error?.code == 'enrollment_required') {
      final enrollment = await _authClient.beginTotpEnrollment();
      if (!enrollment.isSuccess) {
        _errorMessage.value = localizedAuthError(
          enrollment.error,
          systemL10n().signInFailed,
        );
        return;
      }
      _enrollmentSecret.value = _authClient.enrollmentSecret ?? '';
      _setOtp('');
      _mode.value = LoginMode.enrollTotp;
      return;
    }
    if (!result.isSuccess || result.data == null) {
      _errorMessage.value = localizedAuthError(
        result.error,
        systemL10n().signInFailed,
      );
      return;
    }
    if (_authClient.recoveryCodes.isNotEmpty) {
      _completedUser = result.data!;
      _recoveryCodes.value = List.of(_authClient.recoveryCodes);
      _mode.value = LoginMode.saveRecoveryCodes;
      return;
    }
    await _completeSession(result.data!);
  }

  Future<void> _completeSession(AuthUser signedInUser) async {
    final afterSocial = _afterSocial;
    _afterSocial = null;
    if (afterSocial != null) await afterSocial();
    if (resumeInvitationAfterSignIn?.call() == true) return;
    final sessionError = await _session.completeSignIn(signedInUser);
    if (sessionError != null) {
      _errorMessage.value = sessionError;
      return;
    }
    await _onSignInSuccess();
  }
}

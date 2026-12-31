import 'dart:async';

import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_shared/web_api_settings.dart' show WebApiTargets;
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';

import '../../core/clock.dart';
import '../../core/errors.dart';
import '../../core/preferences.dart';
import '../../core/session.dart' show privateTask;

enum LoginStep { contact, code, registration, authenticator, enrollment, recoveryCodes }

/// Drives the server's sign-in protocol. The auth client owns the state; this
/// controller decides which step it means and what a person can do there.
class SignIn extends LevitController with LevitTasksMixin, LevitTimeMixin, LevitAppLifecycleMixin {
  SignIn(
    this.auth,
    this.preferences, {
    required this.onSignedIn,
    this.knownContact,
    this.enroll = false,
  });

  final AuthClient auth;
  final Preferences preferences;

  /// Runs once the server has accepted the person. The page may close itself
  /// from here.
  final Future<void> Function(AuthUser? user) onSignedIn;

  /// The person already has an account and only proves it is theirs.
  final String? knownContact;

  /// Starts with the authenticator, for an account that must have one.
  final bool enroll;

  late final contact = own(TextEditingController(text: knownContact));
  late final code = own(TextEditingController());

  late final _step = own(LoginStep.contact.lx);
  late final _busy = own(false.lx);
  late final _accepted = own(false.lx);
  late final _recovery = own(false.lx);
  late final _testing = own(false.lx);
  late final _channel = own('email'.lx);
  late final _channels = own(<String>[].lx);
  late final _signup = own(false.lx);
  Map<String, List<String>> _prefixes = const {};
  List<String> _phoneMethods = const [];
  AuthUser? _user;
  late final _seconds = own(0.lx);
  late final _failure = own(LxVar<Object?>(null, isSensitive: true));
  late final _terms = own(LxVar<AuthTerms?>(null, isSensitive: true));

  LoginStep get step => _step();
  bool get busy => _busy();
  bool get accepted => _accepted();
  bool get recovery => _recovery();
  bool get testing => _testing();
  String get channel => _channel();
  List<String> get channels => _channels();
  int get seconds => _seconds();
  Object? get failure => _failure();
  AuthTerms? get terms => _terms();
  bool get ready => terms != null && channels.isNotEmpty || step != LoginStep.contact;

  /// Whether anyone may create an account here.
  bool get publicSignup => _signup();

  OtpStatus? get otp => auth.primaryStatus;
  bool get canRetry => auth.canRetryOtpRequest;
  bool get eligible => auth.registration?.eligible == true;
  String? get secret => auth.enrollmentSecret;
  List<String> get codes => List.unmodifiable(auth.recoveryCodes);

  bool get _needsConsent =>
      (terms?.enforced ?? false) && (step == LoginStep.contact || step == LoginStep.registration);

  bool get canSubmit =>
      ready &&
      !busy &&
      (step != LoginStep.registration || eligible) &&
      (step != LoginStep.code || otp?.lifecycle == 'pending') &&
      (!_needsConsent || accepted);

  set accepted(bool value) => _accepted.value = value;
  set channel(String value) {
    _channel.value = value;
    contact.clear();
    _failure.value = null;
  }

  @override
  void onInit() {
    super.onInit();
    // Terms are written per language, and consent names the one shown.
    own(LxWorker(lxComputed(() => preferences.locale), (_) => load()));
    if (knownContact case final known? when !known.contains('@')) _channel.value = 'phone';
    if (enroll) {
      _step.value = LoginStep.enrollment;
      unawaited(_run(auth.beginTotpEnrollment));
    }
    unawaited(load());
    startInterval('clock', const Duration(seconds: 1), (_) => _tick());
  }

  @override
  Future<void> onBeforeClose() async {
    cancelAllTimers();
    await super.onBeforeClose();
  }

  @override
  void onAppHidden() {
    if (!isClosed) taskEngine.cancel('test-code');
  }

  void _tick() {
    if (isClosed) return;
    final status = auth.primaryStatus;
    _seconds.value = status?.secondsRemaining ?? 0;
    if (status != null && now().millisecondsSinceEpoch + status.clockOffset >= status.expiresAt) {
      code.clear();
    }
  }

  void _sync() {
    _step.value = switch (auth) {
      _ when auth.recoveryCodes.isNotEmpty => LoginStep.recoveryCodes,
      _ when auth.registration != null => LoginStep.registration,
      _ when auth.pendingStep == 'totp_required' => LoginStep.authenticator,
      _ when auth.pendingStep == 'enrollment_required' => LoginStep.enrollment,
      _ when auth.primaryStatus != null => LoginStep.code,
      _ => LoginStep.contact,
    };
  }

  Future<void> load() async {
    final locale = preferences.locale;
    Levit.batch(() {
      _accepted.value = false;
      _failure.value = null;
    });
    await runLatestOrNull<void>('options', (task) async {
      try {
        final methods = await auth.phoneDeliveryOptions();
        final terms = await auth.getTerms(locale: locale);
        if (terms.error != null) throw terms.error!;
        final testing =
            !WebApiTargets.production &&
            auth.testOtpEnabled &&
            await auth.testingOtpAvailable().catchError((_) => false);
        if (isClosed || task.isCancelled) return;
        _prefixes = methods.prefixes;
        _phoneMethods = methods.methods;
        Levit.batch(() {
          _signup.value = methods.publicSignup;
          _channels.value = [if (methods.emailAvailable) 'email', if (methods.available) 'phone'];
          if (_channels.value.isNotEmpty && !_channels.value.contains(_channel.value)) {
            _channel.value = _channels.value.first;
          }
          _terms.value = terms.data;
          _testing.value = testing;
        });
      } catch (error) {
        if (!isClosed && !task.isCancelled) _failure.value = error;
      }
    }, metadata: privateTask);
  }

  void restart() {
    taskEngine.cancel('test-code');
    auth.clearCredentials();
    code.clear();
    Levit.batch(() {
      _recovery.value = false;
      _accepted.value = false;
      _failure.value = null;
      _sync();
    });
  }

  void toggleRecovery() {
    code.clear();
    _failure.value = null;
    _recovery.value = !_recovery.value;
  }

  AuthTermsAcceptance? get _consent {
    final document = _terms.value?.document;
    return _terms.value?.enforced == true && _accepted.value && document != null
        ? AuthTermsAcceptance(version: document.version, locale: document.locale, accepted: true)
        : null;
  }

  Future<void> submit() => canSubmit ? _run(_advance) : Future.value();
  Future<void> resend() => _run(() => auth.resendOtp());
  Future<void> check() => _run(() => auth.otpStatus(), keepCode: true);
  Future<void> retry() => _run(() => auth.retryOtpRequest());

  Future<AuthResult<dynamic>> _advance() {
    final entered = code.text.trim();
    return switch (_step.value) {
      LoginStep.contact => auth.sendOtp(
        value: _identifier().value,
        channel: _delivery(),
        locale: preferences.locale,
        termsAcceptance: _consent,
      ),
      LoginStep.code => auth.verifyOtp(entered),
      LoginStep.registration => auth.completeRegistration(auth.registration!, _consent),
      LoginStep.authenticator => _recovery.value ? auth.recover(entered) : auth.verifyTotp(entered),
      LoginStep.enrollment =>
        auth.enrollmentSecret == null ? auth.beginTotpEnrollment() : auth.confirmTotp(entered),
      LoginStep.recoveryCodes => throw StateError('Recovery codes have nothing to submit'),
    };
  }

  LoginIdentifier _identifier() =>
      LoginIdentifier.detect(contact.text) ??
      (throw const AuthError(message: '', code: 'invalid_identifier'));

  /// Phone codes travel by the messaging service that serves the country.
  String _delivery() {
    final value = _identifier();
    if (value.kind == 'email') return 'email';
    if (_phoneMethods.isEmpty) return 'phone';
    for (final method in _phoneMethods) {
      final served = _prefixes[method];
      if (served == null || served.isEmpty || served.any(value.value.startsWith)) return method;
    }
    throw const AuthError(message: '', code: 'phone_country_unsupported');
  }

  Future<void> _run(Future<AuthResult<dynamic>> Function() request, {bool keepCode = false}) async {
    if (_busy.value || isClosed) return;
    taskEngine.cancel('test-code');
    _busy.value = true;
    _failure.value = null;
    var signedIn = false;
    try {
      await runJoin<void>('authenticate', (task) async {
        final result = await request();
        if (isClosed || task.isCancelled) return;
        if (!keepCode) code.clear();
        switch (result.error?.code) {
          case 'enrollment_required':
            _recovery.value = false;
            final setup = await auth.beginTotpEnrollment();
            if (setup.error != null) throw setup.error!;
          case 'registration_required' || 'totp_required':
            break;
          default:
            if (result.error != null) throw result.error!;
            if (result.data case final AuthUser user) {
              _user = user;
              signedIn = auth.recoveryCodes.isEmpty;
            }
        }
      }, metadata: privateTask);
    } on LevitTaskCancelledException {
      if (!isClosed) rethrow;
    } catch (error) {
      if (!isClosed) _failure.value = error;
    } finally {
      if (!isClosed) {
        Levit.batch(() {
          _sync();
          _tick();
          _busy.value = false;
        });
      }
    }
    // This scope may close with the page, so its own task has to end first.
    if (signedIn && !isClosed) await onSignedIn(_user);
  }

  Future<void> resendBy(String method) => _run(() => auth.resendOtp(action: method));

  Future<void> finish() {
    auth.recoveryCodes = [];
    return onSignedIn(_user);
  }

  /// Development builds only, and only where the server offers it.
  Future<void> fillTestCode() async {
    final challenge = auth.pendingChallenge;
    if (challenge == null) return;
    await runLatestOrNull<void>('test-code', (task) async {
      try {
        final result = await auth.revealTestOtp(challenge);
        if (isClosed || task.isCancelled || result == null) return;
        if (challenge == auth.pendingChallenge && code.text.isEmpty) code.text = result.otp;
      } catch (error) {
        if (!isClosed && !task.isCancelled) _failure.value = error;
      }
    }, metadata: privateTask);
  }

  String describe(Object error, String Function(String, String) t) => switch (errorCode(error)) {
    null => t(
      'Sign-in did not work. Check your entry, then try again.',
      'La connexion a échoué. Vérifiez votre saisie, puis réessayez.',
    ),
    'invalid_request' || 'invalid_code' || 'invalid_otp' => t(
      'This code is not right. Check it, or ask for a new one.',
      'Ce code n’est pas correct. Vérifiez-le ou demandez-en un nouveau.',
    ),
    _ => describeError(error, t),
  };
}

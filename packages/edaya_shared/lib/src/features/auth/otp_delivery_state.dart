import 'package:levit_flutter/utilities.dart';
import 'dart:async';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';

/// Owned by the login or linking controller for the lifetime of its route.
class OtpDeliveryState extends LevitController
    with WidgetsBindingObserver, LevitTimeMixin {
  OtpDeliveryState(
    this.auth, {
    required this.active,
    required this.busy,
    required this.input,
    required this.onInputChanged,
  });
  final AuthClient auth;
  final TextEditingController input;
  final ValueChanged<String> onInputChanged;
  final bool Function() active, busy;
  late final _status = own(LxVar<OtpStatus?>(null, isSensitive: true));
  late final status = _status.asReadable;
  late final _remaining = own(LxVar(0));
  late final remaining = _remaining.asReadable;
  late final _retryable = own(LxVar(false));
  late final retryable = _retryable.asReadable;
  late final _emailAvailable = own(LxVar(true));
  late final emailAvailable = _emailAvailable.asReadable;
  Map<String, List<String>> prefixes = {};
  List<String> eligibleMethods(String contact) {
    final normalized = contact.trim().replaceAll(RegExp(r'[ ().-]'), '');
    return phoneMethods.value
        .where((method) => prefixes[method]?.any(normalized.startsWith) ?? true)
        .toList();
  }

  String? selectedMethod(String contact) {
    final methods = eligibleMethods(contact);
    return methods.contains(phoneMethod.value)
        ? phoneMethod.value
        : methods.firstOrNull;
  }

  late final _phoneMethods = own(LxVar<List<String>>([]));
  late final phoneMethods = _phoneMethods.asReadable;
  void selectPhoneMethod(String? value) => _phoneMethod.value = value;
  late final _phoneMethod = own(LxVar<String?>(null));
  late final phoneMethod = _phoneMethod.asReadable;
  final _publicSignup = LxVar(false);
  bool get publicSignup => _publicSignup.value;
  final _discoverySucceeded = LxVar<bool?>(null);
  bool? get discoverySucceeded => _discoverySucceeded.value;
  late final _phoneAvailable = own(LxVar(false));
  late final phoneAvailable = _phoneAvailable.asReadable;
  late final _teacherCodesAvailable = own(LxVar(false));
  late final teacherCodesAvailable = _teacherCodesAvailable.asReadable;
  late final _testingAvailable = own(LxVar(false));
  late final testingAvailable = _testingAvailable.asReadable;
  late final _testCode = own(LxVar('', isSensitive: true));
  late final testCode = _testCode.asReadable;
  late final _revealing = own(LxVar(false));
  late final revealing = _revealing.asReadable;
  late final _revealFailed = own(LxVar(false));
  late final revealFailed = _revealFailed.asReadable;
  late final _expired = own(LxVar(false));
  late final expired = _expired.asReadable;
  int _revealGeneration = 0;
  bool _visible = true;
  bool get visible => _visible;
  bool isTestAutofilled(String value) =>
      testCode.value == value && value.isNotEmpty;

  void _writeInput(String value) {
    input.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
    onInputChanged(value);
  }

  set visible(bool value) {
    if (value == _visible) return;
    _visible = value;
    if (value) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_closed && !_visible) clearTestCode();
      });
    } else {
      clearTestCode();
    }
  }

  bool get canReveal =>
      (WidgetsBinding.instance.lifecycleState == null ||
          WidgetsBinding.instance.lifecycleState ==
              AppLifecycleState.resumed) &&
      !expired.value &&
      auth.testOtpEnabled &&
      testingAvailable.value &&
      active() &&
      visible &&
      !busy() &&
      status.value?.lifecycle == 'pending' &&
      status.value!.expiresAt >
          DateTime.now().millisecondsSinceEpoch + status.value!.clockOffset;
  void clearTestCode() {
    _revealGeneration++;
    if (isTestAutofilled(input.text)) _writeInput('');
    _testCode.value = '';
    _revealing.value = false;
    _revealFailed.value = false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) clearTestCode();
  }

  Future<void> reveal() async {
    if (!canReveal || revealing.value) return;
    final challenge = auth.pendingChallenge;
    if (challenge == null) return;
    final generation = ++_revealGeneration;
    final initialInput = input.text;
    _revealing.value = true;
    _revealFailed.value = false;
    try {
      final code = await auth.revealTestOtp(challenge);
      if (_closed ||
          generation != _revealGeneration ||
          auth.pendingChallenge != challenge ||
          initialInput != input.text ||
          !canReveal) {
        return;
      }
      if (code != null &&
          code.expiresAt >
              DateTime.now().millisecondsSinceEpoch +
                  status.value!.clockOffset) {
        _writeInput(code.otp);
        _testCode.value = code.otp;
      } else {
        _revealFailed.value = true;
      }
    } catch (_) {
      if (!_closed && generation == _revealGeneration) {
        _revealFailed.value = true;
      }
    } finally {
      if (!_closed && generation == _revealGeneration) _revealing.value = false;
    }
  }

  int _discoveryGeneration = 0;

  Future<void> _discoverTesting() async {
    if (!auth.testOtpEnabled) return;
    final generation = _discoveryGeneration;
    try {
      final available = await auth.testingOtpAvailable();
      if (!_closed && generation == _discoveryGeneration) {
        _testingAvailable.value = available;
      }
    } catch (_) {
      /* Normal servers do not expose testing. */
    }
  }

  bool _polling = false, _closed = false;
  int _ticks = 0;
  bool get canResend =>
      status.value?.canResend == true && remaining.value == 0 && !busy();
  bool get canSms =>
      remaining.value == 0 && !busy() && status.value?.canSms == true;
  bool get canWhatsApp =>
      remaining.value == 0 && !busy() && status.value?.canWhatsApp == true;
  void start() {
    // Ensure cleanup never needs to create a reactive during scope disposal,
    // even if the user leaves before the first polling tick.
    clearTestCode();
    WidgetsBinding.instance.addObserver(this);
    discoverMethods();
    startInterval('timer', const Duration(seconds: 1), (_) {
      _expired.value =
          status.value != null &&
          status.value!.expiresAt <=
              DateTime.now().millisecondsSinceEpoch + status.value!.clockOffset;
      if (!canReveal || busy()) clearTestCode();
      _remaining.value =
          status.value?.secondsRemaining ?? auth.emailRetrySeconds;
      if (!active()) return;
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      if (++_ticks % 3 == 0 &&
          visible &&
          (lifecycle == null || lifecycle == AppLifecycleState.resumed)) {
        unawaited(poll());
      }
    });
  }

  /// Discover the active API's capabilities and discard outstanding discoveries.
  void discoverMethods() {
    _discoveryGeneration++;
    _publicSignup.value = false;
    _discoverySucceeded.value = null;
    _phoneAvailable.value = false;
    _teacherCodesAvailable.value = false;
    prefixes = {};
    _emailAvailable.value = true;
    _phoneMethods.value = [];
    _phoneMethod.value = null;
    _testingAvailable.value = false;
    unawaited(_discoverTesting());
    unawaited(loadMethods());
  }

  Future<void> loadMethods() async {
    final generation = _discoveryGeneration;
    try {
      final options = await auth.phoneDeliveryOptions();
      if (!_closed && generation == _discoveryGeneration) {
        _publicSignup.value = options.publicSignup;
        _discoverySucceeded.value = options.discoverySucceeded;
        prefixes = options.prefixes;
        _emailAvailable.value = options.emailAvailable;
        _phoneMethods.value = options.methods;
        _phoneMethod.value = options.preferred;
        _phoneAvailable.value = options.available;
        _teacherCodesAvailable.value = options.teacherCodesAvailable;
      }
    } catch (_) {
      if (!_closed && generation == _discoveryGeneration) {
        _publicSignup.value = false;
        _discoverySucceeded.value = false;
        _phoneAvailable.value = false;
        _teacherCodesAvailable.value = false;
      }
    }
  }

  void refresh() {
    if (_closed) return;
    if (status.value?.challenge != auth.primaryStatus?.challenge || !active()) {
      clearTestCode();
    }
    _status.value = auth.primaryStatus;
    _expired.value =
        status.value != null &&
        status.value!.expiresAt <=
            DateTime.now().millisecondsSinceEpoch + status.value!.clockOffset;
    if (!canReveal) clearTestCode();
    _retryable.value = auth.canRetryOtpRequest;
    _remaining.value = status.value?.secondsRemaining ?? auth.emailRetrySeconds;
  }

  Future<void> poll() async {
    if (_closed || _polling || busy() || !active()) return;
    _polling = true;
    final challenge = auth.pendingChallenge;
    try {
      await auth.otpStatus();
      if (!_closed &&
          active() &&
          !busy() &&
          auth.pendingChallenge == challenge) {
        refresh();
        if (visible && auth.testOtpEnabled && !testingAvailable.value) {
          await _discoverTesting();
        }
      }
    } catch (_) {
      /* Keep the current challenge on an unavailable status request. */
    } finally {
      _polling = false;
    }
  }

  @override
  Future<void> onClose() async {
    clearTestCode();
    WidgetsBinding.instance.removeObserver(this);
    _closed = true;
    cancelTimer('timer');
    await super.onClose();
  }
}

import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:edaya_shared/passwordless.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/staff_session.dart';

/// Only the panel choice belongs in browser history. Identity, proof and the
/// active verification step live in the page scope.
class StaffLoginController extends LoginController {
  StaffLoginController(this.session, {this.router, super.defaultEmail = ''})
    : super(
        authClient: session.auth,
        session: session,
        onSignInSuccess: () async {
          // Admission removes the login scope. Let the OTP task exit first.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!session.isClosed &&
                session.admission.value == Admission.anonymous) {
              unawaited(session.restore());
            }
          });
          WidgetsBinding.instance.scheduleFrame();
        },
      );

  final StaffSession session;
  final StaffRouter? router;
  Uri? get _address => router?.location.value.uri;
  bool get entering => mode.value == LoginMode.enterEmail;
  bool get canNavigate => entering && !isBusy.value;
  bool get canSwitch => _address?.path == '/login' && delivery.publicSignup;
  bool get signup =>
      canSwitch && _address?.queryParameters['panel'] == 'signup';
  String? get portal => _address?.queryParameters['portal'];
  bool get invalidLink =>
      _address?.queryParameters['error'] == 'INVALID_TOKEN' && entering;
  @override
  bool get connectionUnavailable =>
      delivery.discoverySucceeded == false && termsLoadError.value;

  void togglePanel() {
    if (!canSwitch || !canNavigate) return;
    router!.open(
      Uri(
        path: '/login',
        queryParameters: {'panel': signup ? 'signin' : 'signup'},
      ),
    );
  }

  void openSupport() {
    if (canNavigate) router?.open(Uri(path: '/support'));
  }

  void openDemo() {
    if (canNavigate) router?.open(Uri(path: '/login/demo'));
  }

  @override
  Future<void> submit() async {
    if (entering && (!termsReady || delivery.remaining.value > 0)) return;
    if (mode.value == LoginMode.verifyOtp &&
        delivery.status.value?.lifecycle != 'pending') {
      return;
    }
    await super.submit();
  }
}

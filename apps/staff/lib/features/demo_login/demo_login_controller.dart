import 'package:edaya_shared/passwordless.dart';
import 'package:edaya_staff/features/login/login_controller.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/rust_api.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/foundation.dart';
import 'package:levit_flutter/levit_flutter.dart';

const demoLoginPath = '/login/demo';

bool get demoLoginEnabled => kDebugMode && supportsDemoLogin(apiUrl);

bool supportsDemoLogin(String origin) {
  final uri = Uri.tryParse(origin);
  return uri != null &&
      uri.scheme == 'http' &&
      const ['127.0.0.1', 'localhost'].contains(uri.host) &&
      uri.origin == origin;
}

/// Synthetic identities from web-fixtures/src/demo-login.ts. The display
/// role never confers a grant. Only a verified Staff session grants access.
enum DemoAccount {
  owner('Aminata Koné', 'AK', 'owner', 'a.kone'),
  principal('Jean-Baptiste Aka', 'JA', 'directeur', 'j.aka'),
  deputy('Mme Assi', 'MA', 'deputy_director', 'f.assi'),
  educator('Mme Zongo', 'MZ', 'educateur', 'm.zongo');

  const DemoAccount(this.fullName, this.initials, this.role, this._localPart);
  final String fullName, initials, role, _localPart;
  String get email => '$_localPart@ecole-ci.edaya.dev';
}

class DemoLoginController extends LevitController {
  DemoLoginController(this._router);
  final StaffRouter _router;
  final _selection = LxVar<DemoAccount?>(null, isSensitive: true);
  DemoAccount? get selection => _selection.value;
  bool get _active =>
      !isClosed &&
      _router.session.admission.value == Admission.anonymous &&
      _router.location.value.uri.path == demoLoginPath;

  void choose(DemoAccount account) {
    if (!_active || selection != null) return;
    _router.session.auth.clearCredentials();
    _selection.value = account;
  }

  // An in-flight verification or the final recovery-code acknowledgement
  // must finish before the shared client can be used for another identity.
  bool canLeave(StaffLoginController form) =>
      !form.isClosed &&
      !form.isBusy.value &&
      form.mode.value != LoginMode.saveRecoveryCodes;

  void changeAccount(StaffLoginController form) {
    if (!_active || !canLeave(form)) return;
    _router.session.auth.clearCredentials();
    _selection.value = null;
  }

  void exit([StaffLoginController? form]) {
    if (!_active || (form != null && !canLeave(form))) return;
    _router.session.auth.clearCredentials();
    _router.open(Uri(path: '/login'));
  }
}

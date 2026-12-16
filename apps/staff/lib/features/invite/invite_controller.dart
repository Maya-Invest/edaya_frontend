import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart' show ApiError;
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_shared/passwordless.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/services/settings_controller.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';

import 'invite_stub.dart'
    if (dart.library.js_interop) 'invite_browser.dart'
    as browser;

enum InviteError {
  invalid,
  unsupportedIssuer,
  retry,
  rate,
  expired,
  termsChanged,
  enrollment,
  workspace,
  badFactor,
  clipboard,
}

enum InviteRole { guardian, teacher, staff, creation, ownership }

enum InviteAction { accept, register, signIn, switchAccount }

const _roles = {
  'guardian': InviteRole.guardian,
  'teacher': InviteRole.teacher,
  'staff': InviteRole.staff,
  'school-creation': InviteRole.creation,
  'school-ownership': InviteRole.ownership,
};

/// Never include the URI or token in the scope's diagnostic name.
class InviteAddress {
  const InviteAddress(this._uri);
  final Uri _uri;
  @override
  String toString() => 'Invitation';
  @override
  bool operator ==(Object other) =>
      other is InviteAddress && other._uri == _uri;
  @override
  int get hashCode => _uri.hashCode;

  bool get entry => _uri.path == '/invite';
  bool get issuerAllowed {
    final values = _uri.queryParametersAll['b'];
    return values == null || (values.length == 1 && values.single == '1');
  }

  String? get _token {
    final parts = _uri.pathSegments;
    if (!issuerAllowed ||
        parts.length != 3 ||
        !_roles.containsKey(parts[1]) ||
        !const {'invite', 'account_linking'}.contains(parts.first)) {
      return null;
    }
    var value = parts.last;
    if (value == 'link') {
      try {
        final values = Uri(query: _uri.fragment).queryParametersAll['token'];
        if (values == null || values.length != 1) return null;
        value = values.single;
      } on FormatException {
        return null;
      }
    }
    value = value.trim();
    return value.length >= 16 && value.length <= 256 ? value : null;
  }
}

class InviteController extends LevitController with LevitTasksMixin {
  InviteController(this.address, this._session, this._settings, this._replace);
  final InviteAddress address;
  final StaffSession _session;
  final SettingsController _settings;
  final void Function(String path) _replace;
  AuthClient get _auth => _session.auth;
  bool get _active => !isClosed && scope?.isClosing != true;
  final _busy = LxVar(false);
  final _error = LxVar<InviteError?>(null);
  final _review = LxVar<Json?>(null, isSensitive: true);
  final _action = LxVar<InviteAction?>(null, isSensitive: true);
  final _contact = LxVar(false);
  // Only the public terms document is keyed. Claims and acceptance stay
  // private to this controller and never enter the map or its task labels.
  late final _terms = lxAsyncMap<String, AuthTerms>((locale, task) async {
    final result = await _auth.getTerms(locale: locale);
    task.throwIfCancelled();
    return result.data ?? (throw StateError('Terms unavailable'));
  }, maxInactiveEntries: 2);
  final _agreed = LxVar(false);
  final _secret = LxVar<String?>(null, isSensitive: true);
  final _factor = LxVar('', isSensitive: true);
  final _signIn = LxVar(false);
  final _enroll = LxVar(false);
  final _copied = LxVar(false);
  final _codes = LxVar<List<String>?>(null, isSensitive: true);
  String? _schoolId, _creationId, _requestId;
  late final factor = own(TextEditingController());
  late final headingFocus = own(
    FocusNode(debugLabel: 'Invitation step', skipTraversal: true),
  );

  bool get busy => _busy.value;
  InviteError? get error => _error.value;
  bool get entry => address.entry;
  bool get canRetry => address._token != null && !busy;
  String? get school => _review.value?['schoolName'];
  String? get contact => _review.value?['maskedContact'];
  String? get otherAccount => _review.value?['currentAccountMaskedContact'];
  InviteRole? get role => _roles[_review.value?['kind']];
  InviteAction? get action => _action.value;
  bool get handoff => role == InviteRole.teacher || role == InviteRole.guardian;
  bool get registering => !handoff && action == InviteAction.register;
  bool get confirmed => _contact.value;
  LxStatus<AuthTerms> get terms {
    final locale = _settings.language;
    return _terms.containsKey(locale) ? _terms[locale] : LxWaiting<AuthTerms>();
  }

  bool get agreed => _agreed.value;
  String? get secret => _secret.value;
  bool get signIn => _signIn.value;
  bool get copied => _copied.value;
  List<String>? get codes => _codes.value;
  bool get accepted => codes != null;

  bool get canSubmit {
    if (busy || handoff || signIn || action == null || accepted) return false;
    if (!registering) return true;
    final state = terms;
    return confirmed &&
        state is LxSuccess<AuthTerms> &&
        (!state.value.enforced || (state.value.document != null && agreed)) &&
        (secret == null || RegExp(r'^\d{6}$').hasMatch(_factor.value));
  }

  @override
  void onInit() {
    super.onInit();
    LxWorker.onChangeDistinct(lxComputed(() => _settings.language), (_) {
      if (registering) unawaited(loadTerms());
    });
    if (!entry) unawaited(verify());
  }

  void _focus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_active && !signIn && headingFocus.context != null) {
        headingFocus.requestFocus();
      }
    });
  }

  void confirm(bool? value) {
    if (!busy) _contact.value = value == true;
  }

  void agree(bool? value) {
    if (!busy) _agreed.value = value == true;
  }

  void enterFactor(String value) => _factor.value = value;
  void goToLogin() => _replace('/login');

  Future<void> loadTerms() async {
    if (!_active || !registering) return;
    _agreed.value = false;
    try {
      await _terms.refresh(_settings.language);
    } catch (_) {
      // The entry exposes the failure to the retry UI. Only a fresh
      // LxSuccess for the selected language can authorize acceptance.
    }
  }

  Future<void> verify() => _run(_verify);

  Future<void> _verify() async {
    _review.value = null;
    _action.value = null;
    final token = address._token;
    if (token == null) {
      _error.value = address.issuerAllowed
          ? InviteError.invalid
          : InviteError.unsupportedIssuer;
      return;
    }
    final result = await _auth.verifyInvitation(token);
    if (!_active) return;
    final next = switch (result['action']) {
      'accept' => InviteAction.accept,
      'register' => InviteAction.register,
      'sign_in' => InviteAction.signIn,
      'switch_account' => InviteAction.switchAccount,
      _ => null,
    };
    if (next == null ||
        result['kind'] != address._uri.pathSegments[1] ||
        result['claim'] is! String ||
        result['expiresAt'] is! num ||
        result['maskedContact'] is! String ||
        result['schoolName'] is! String) {
      _error.value = InviteError.invalid;
      return;
    }
    _requestId = _auth.newInvitationRequestId();
    _review.value = result;
    _action.value = next;
    _contact.value = false;
    _secret.value = null;
    _factor.value = '';
    factor.clear();
    if (registering) unawaited(loadTerms());
  }

  Future<void> _run(Future<void> Function() work) async {
    if (!_active || busy) return;
    _error.value = null;
    _busy.value = true;
    await runJoin<void>('invitation', (task) async {
      try {
        await work();
      } on ApiError catch (e) {
        if (!_active || task.isCancelled) return;
        final body = e.body;
        final reason = body is Map ? body['code'] : null;
        if (_review.value != null && reason == 'invitation_account_mismatch') {
          _action.value = InviteAction.switchAccount;
        } else if (_review.value != null &&
            (reason == 'sign_in_required' ||
                reason == 'standard_sign_in_required')) {
          _action.value = InviteAction.signIn;
        } else if (_review.value != null &&
            reason == 'authenticator_required') {
          _enroll.value = true;
          _signIn.value = true;
          _error.value = InviteError.enrollment;
        } else if (registering && reason == 'terms_version_changed') {
          _error.value = InviteError.termsChanged;
          unawaited(loadTerms());
        } else if (e.status == 429 || reason == 'rate_limited') {
          _error.value = InviteError.rate;
        } else if (e.status >= 500) {
          _error.value = InviteError.retry;
        } else if (secret != null && reason != 'invalid_invitation') {
          _error.value = InviteError.badFactor;
        } else {
          _review.value = null;
          _action.value = null;
          _error.value = InviteError.invalid;
        }
      } on Object {
        if (_active && !task.isCancelled) {
          _error.value = accepted ? InviteError.workspace : InviteError.retry;
        }
      } finally {
        if (_active && !task.isCancelled) {
          _busy.value = false;
          _focus();
        }
      }
    }, metadata: privateTask);
  }

  LoginController createLogin() => LoginController(
    authClient: _auth,
    session: _session,
    defaultEmail: '',
    startWithEnrollment: _enroll.value,
    onSignInSuccess: () async {
      if (!_active) return;
      _signIn.value = false;
      _enroll.value = false;
      _error.value = null;
      _action.value = InviteAction.accept;
      _focus();
    },
  );

  Future<void> authorize() async {
    if (!canSubmit) return;
    await _run(() async {
      final review = _review.value!;
      if ((review['expiresAt'] as num) <=
          DateTime.now().millisecondsSinceEpoch) {
        _review.value = null;
        _action.value = null;
        _error.value = InviteError.expired;
        return;
      }
      if (action == InviteAction.switchAccount) {
        await _session.logout();
        if (!_active) return;
        if (_session.admission.value != Admission.anonymous) {
          _error.value = InviteError.retry;
          return;
        }
        await _verify();
        return;
      }
      if (action == InviteAction.signIn) {
        _signIn.value = true;
        return;
      }
      final policy = registering ? (terms as LxSuccess<AuthTerms>).value : null;
      final document = policy?.document;
      final result = await _auth.completeInvitation({
        'claim': review['claim'],
        'requestId': _requestId,
        if (policy?.enforced == true && document != null && agreed)
          'termsAcceptance': {
            'version': document.version,
            'locale': document.locale,
            'accepted': true,
          },
        if (secret != null) 'authenticatorCode': _factor.value,
      });
      if (!_active) return;
      if (result['kind'] != review['kind']) throw const FormatException();
      if (result['state'] == 'enrollment_required') {
        _secret.value = result['secret'] as String;
        return;
      }
      if (result['state'] != 'accepted') throw const FormatException();
      _schoolId = result['schoolId'];
      _creationId = role == InviteRole.creation
          ? result['creationInvitationId']
          : null;
      _codes.value =
          (result['recoveryCodes'] as List?)?.cast<String>() ?? const [];
      _review.value = null;
      _action.value = null;
      _requestId = null;
      _secret.value = null;
      _factor.value = '';
      factor.clear();
      browser.clearAddress();
      if (codes!.isEmpty) await _open();
    });
  }

  Future<void> open() async {
    if (accepted) await _run(_open);
  }

  Future<void> _open() async {
    if (_schoolId == null && _creationId != null) {
      await _session.restore();
      if (!_active) return;
      if (_session.account == null) {
        _error.value = InviteError.workspace;
        return;
      }
      await _session.startOnboarding(_creationId!);
      if (_active) _replace('/onboarding');
      return;
    }
    await _session.restore(targetSchoolId: _schoolId);
    if (!_active) return;
    if (_session.admission.value != Admission.ready ||
        (_schoolId != null && _session.work?.schoolId != _schoolId)) {
      _error.value = InviteError.workspace;
      return;
    }
    _replace('/dashboard');
  }

  void openStore(bool ios) {
    if (!handoff) return;
    final teacher = role == InviteRole.teacher;
    browser.openStore(
      ios
          ? (teacher
                ? 'https://apps.apple.com/ca/app/edaya-prof/id6834696139?l=fr-CA'
                : 'https://apps.apple.com/ca/app/edaya/id6834685070?l=fr-CA')
          : 'https://play.google.com/store/apps/details?id=ca.mayainvest.edaya.${teacher ? "teacher" : "guardian"}',
    );
  }

  void reopen() {
    if (handoff) browser.reopen();
  }

  Future<void> copyLink() async {
    if (!handoff) return;
    try {
      await Clipboard.setData(
        ClipboardData(text: Uri.base.resolveUri(address._uri).toString()),
      );
      if (_active) {
        _copied.value = true;
        _error.value = null;
      }
    } catch (_) {
      if (_active) _error.value = InviteError.clipboard;
    }
  }
}

import 'dart:async';

import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';

import 'account_editor.dart';
import 'account_profile_service.dart';

enum Notice { unavailable, expired, failed, saved }

class AccountNotificationsController extends AccountEditor {
  AccountNotificationsController(
    super.work,
    super.session,
    super.router,
    super.shell,
    super.discard,
  );

  final _staff = LxVar<LxStatus<AccountStaff>>(LxWaiting(), isSensitive: true);
  final _language = LxVar<LxStatus<NotificationLocale>>(
    LxWaiting(),
    isSensitive: true,
  );
  final _draft = LxVar(NotificationLocale.school, isSensitive: true);
  final _contact = LxVar<DeliveryContact>((
    email: null,
    phone: null,
  ), isSensitive: true);
  final _languageSaving = LxVar(false);
  final _contactSaving = LxVar(false);
  final _languageNotice = LxVar<Notice?>(null);
  final _contactNotice = LxVar<Notice?>(null);
  final _invalid = LxVar(false);
  late final email = own(TextEditingController());
  late final phone = own(TextEditingController());
  late final emailFocus = own(FocusNode());
  late final heading = own(FocusNode(skipTraversal: true));

  AccountStaff? get staff => switch (_staff.value) {
    LxSuccess<AccountStaff>(:final value) => value,
    _ => null,
  };
  NotificationLocale get selection => _draft.value;
  bool get languageReady => _language.value is LxSuccess<NotificationLocale>;
  bool get customEmail => _contact.value.email != null;
  bool get invalidEmail => _invalid.value;
  bool get contactSaving => _contactSaving.value;
  bool get languageSaving => _languageSaving.value;
  Notice? get languageNotice => _languageNotice.value;
  Notice? get contactNotice => _contactNotice.value;
  bool get languageDirty => switch (_language.value) {
    LxSuccess<NotificationLocale>(:final value) => value != selection,
    _ => false,
  };
  bool get contactDirty =>
      staff?.linked == true && staff!.contact != _contact.value;
  @override
  bool get dirty => languageDirty || contactDirty;
  @override
  bool get saving => languageSaving || contactSaving;
  bool get returnToProfile =>
      router.address.path == '/account/notifications' &&
      router.address.queryParameters['return'] == 'profile';
  void back() {
    if (!current || saving) return;
    router.returnTo(
      Uri(
        path: '/dashboard',
        queryParameters: returnToProfile
            ? {'modal': 'account-profile', 'modalTab': 'profile'}
            : null,
      ),
    );
  }

  @override
  void onInit() {
    super.onInit();
    unawaited(loadLanguage());
    whenProfileAvailable(() => unawaited(loadContact(cached: true)));
  }

  Notice _failure(Object error, {bool saving = false}) {
    if (error is ApiError && error.status == 401 ||
        error is AuthError &&
            const {
              'reauthentication_required',
              'unauthorized',
              'session_expired',
              'not_authenticated',
            }.contains(error.code)) {
      return Notice.expired;
    }
    return saving ? Notice.failed : Notice.unavailable;
  }

  Future<void> loadLanguage() async {
    if (!current || languageSaving || languageDirty) return;
    _language.value = LxWaiting();
    _languageNotice.value = null;
    await runLatestOrNull<void>('language', (task) async {
      try {
        final result = await api.language();
        if (!current || task.isCancelled) return;
        _draft.value = result;
        _language.value = LxSuccess(result);
      } catch (error, stack) {
        if (!current || task.isCancelled) return;
        _language.value = LxError(error, stack);
        _languageNotice.value = _failure(error);
      }
    }, metadata: privateTask);
  }

  Future<void> loadContact({bool cached = false}) async {
    if (!current || contactSaving || contactDirty) return;
    _staff.value = LxWaiting();
    _contactNotice.value = null;
    await runLatestOrNull<void>('contact', (task) async {
      try {
        final result = await api.load(cached: cached ? shell?.profile : null);
        if (!current || task.isCancelled) return;
        _staff.value = LxSuccess(result);
        _reset(result.contact);
      } catch (error, stack) {
        if (!current || task.isCancelled) return;
        _staff.value = LxError(error, stack);
        _contactNotice.value = _failure(error);
      }
    }, metadata: privateTask);
  }

  void select(NotificationLocale value) {
    if (languageSaving || !languageReady) return;
    _languageNotice.value = null;
    _draft.value = value;
  }

  void discardLanguage() {
    if (_language.value case LxSuccess<NotificationLocale>(:final value)) {
      select(value);
    }
  }

  Future<void> saveLanguage() async {
    if (!current || languageSaving || !languageDirty) return;
    await runJoin<void>('save-language', (task) async {
      _languageSaving.value = true;
      _languageNotice.value = null;
      try {
        final saved = await api.language(save: selection);
        if (!current || task.isCancelled) return;
        _language.value = LxSuccess(saved);
        _draft.value = saved;
        _languageNotice.value = Notice.saved;
      } catch (error) {
        if (current) _languageNotice.value = _failure(error, saving: true);
      } finally {
        if (current) _languageSaving.value = false;
      }
    }, metadata: privateTask);
  }

  void _reset(DeliveryContact value) {
    email.text = value.email ?? '';
    phone.text = value.phone ?? '';
    _contact.value = value;
    _contactNotice.value = null;
    _invalid.value = false;
  }

  void discardContact() {
    if (!contactSaving && staff != null) _reset(staff!.contact);
  }

  void changeDefault(bool? useDefault) {
    if (useDefault == null || contactSaving || staff?.linked != true) return;
    _update(!useDefault);
    if (!useDefault) emailFocus.requestFocus();
  }

  void edit(String _) => _update(customEmail);
  void _update(bool custom) {
    if (contactSaving || staff?.linked != true) return;
    _contact.value = (
      email: custom ? email.text.trim() : null,
      phone: phone.text.trim().isEmpty ? null : phone.text.trim(),
    );
    _contactNotice.value = null;
    _invalid.value = false;
  }

  Future<void> saveContact() async {
    final profile = staff;
    if (!current || contactSaving || !contactDirty || profile == null) return;
    final value = _contact.value;
    if (value.email != null &&
        !RegExp(r'^[^\s@]+@[^\s@]+$').hasMatch(value.email!)) {
      _invalid.value = true;
      emailFocus.requestFocus();
      return;
    }
    await runJoin<void>('save-contact', (task) async {
      _contactSaving.value = true;
      _contactNotice.value = null;
      try {
        final updated = await api.saveContact(profile, value);
        if (!current || task.isCancelled) return;
        _staff.value = LxSuccess(updated);
        _reset(updated.contact);
        _contactNotice.value = Notice.saved;
        await refreshShell();
      } catch (error) {
        if (current) _contactNotice.value = _failure(error, saving: true);
      } finally {
        if (current) _contactSaving.value = false;
      }
    }, metadata: privateTask);
    if (current &&
        returnToProfile &&
        contactNotice == Notice.saved &&
        !languageDirty &&
        !languageSaving) {
      back();
    }
  }
}

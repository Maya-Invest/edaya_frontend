import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:edaya_auth/edaya_auth.dart';
import 'package:edaya_shared/edaya_shared.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../auth/terms_acceptance.dart';

class InvitationPage extends LScopedView<LoginController> {
  const InvitationPage({
    super.key,
    required this.token,
    this.routePath,
    this.profileKind = 'guardian',
    required this.onAccepted,
    required this.onContinueToLogin,
  });
  final String token;
  final String? routePath;
  final String profileKind;
  final Future<void> Function() onAccepted;
  final Future<void> Function() onContinueToLogin;

  @override
  void onConfigureScope(LevitScope scope) => scope.put<LoginController>(
    () => LoginController(
      authClient: scope.find<AuthClient>(),
      session: scope.find<AppSessionController>(),
      defaultEmail: '',
      onSignInSuccess: onAccepted,
    ),
  );

  @override
  Widget buildView(BuildContext context, LoginController controller) =>
      _ClaimForm(page: this, terms: controller);
}

class _ClaimForm extends StatefulWidget {
  const _ClaimForm({required this.page, required this.terms});
  final InvitationPage page;
  final LoginController terms;
  @override
  State<_ClaimForm> createState() => _ClaimFormState();
}

class _ClaimFormDraft {
  Map<String, dynamic>? accepted;
  String? secret;
  String? error;
  bool busy = false;
  bool loading = true;
  bool contactConfirmed = false;
  bool standardSignInRequired = false;
}

class _ClaimFormState extends ScopedEditorState<_ClaimForm, _ClaimFormDraft> {
  @override
  bool get boundToSelection => false;
  @override
  _ClaimFormDraft createDraft() => _ClaimFormDraft();

  final factor = TextEditingController();
  AuthClient get auth => context.levit.find<AuthClient>();
  AppSessionController get session =>
      context.levit.find<AppSessionController>();
  PendingInvitationStore get pending =>
      context.levit.find<PendingInvitationStore>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !editor.isCurrent) return;
      final token = widget.page.token.trim();
      final reuseExisting =
          pending.token == token &&
          pending.origin == auth.baseUrl &&
          pending.review != null &&
          (pending.review!['expiresAt'] as int) >
              DateTime.now().millisecondsSinceEpoch;
      if (reuseExisting) {
        editor.edit((draft) => draft.loading = false);
      } else {
        run(verify);
      }
    });
  }

  @override
  void didUpdateWidget(covariant _ClaimForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page.token != widget.page.token) {
      draft.accepted = null;
      draft.secret = null;
      draft.contactConfirmed = false;
      draft.standardSignInRequired = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && editor.isCurrent) run(verify);
      });
    }
  }

  @override
  void dispose() {
    factor.dispose();
    super.dispose();
  }

  Future<void> run(Future<void> Function() work) async {
    if (draft.busy) return;
    editor.edit((draft) {
      draft.busy = true;
      draft.error = null;
    });
    try {
      await work();
    } on api.ApiError catch (failure) {
      if (!mounted || !editor.isCurrent) return;
      final body = failure.body;
      final reason = body is Map ? body['code'] : null;
      if (reason == 'terms_version_changed') {
        await widget.terms.loadTerms(
          locale: Localizations.localeOf(context).languageCode,
        );
      }
      if (!mounted || !editor.isCurrent) return;
      if (reason == 'standard_sign_in_required') {
        draft.standardSignInRequired = true;
        return;
      }
      if (reason == 'invitation_account_mismatch') {
        pending.signInAfterSwitch = pending.resumeAfterLogin;
        pending.resumeAfterLogin = false;
        pending.review?['action'] = 'switch_account';
      }
      if (reason == 'sign_in_required') pending.review?['action'] = 'sign_in';
      draft.error = reason == 'terms_version_changed'
          ? context.tr.termsChanged
          : reason == 'sign_in_required' ||
                reason == 'invitation_account_mismatch'
          ? null
          : failure.status == 429
          ? context.tr.invitationRateLimit
          : failure.status >= 500
          ? context.tr.retry
          : context.tr.invitationInvalid;
    } catch (_) {
      if (mounted && editor.isCurrent) draft.error = context.tr.retry;
    } finally {
      if (mounted && editor.isCurrent) {
        editor.edit((draft) {
          draft.busy = false;
          draft.loading = false;
        });
      }
    }
  }

  Future<void> verify() async {
    final store = pending;
    final origin = auth.baseUrl;
    final token = widget.page.token.trim();
    if (token.isEmpty) {
      await store.clear();
      if (mounted && editor.isCurrent)
        draft.error = context.tr.invitationInvalid;
      return;
    }
    final review = await auth.verifyInvitation(token);
    if ((!mounted || !editor.isCurrent) || origin != auth.baseUrl) return;
    if (!const {
      'teacher',
      'guardian',
      'staff',
      'school-creation',
      'school-ownership',
    }.contains(review['kind'])) {
      await store.clear();
      if (mounted && editor.isCurrent)
        draft.error = context.tr.invitationInvalid;
      return;
    }
    factor.clear();
    draft.secret = null;
    draft.contactConfirmed = false;
    widget.terms.setTermsAccepted(false);
    store.token = token;
    store.routePath =
        widget.page.routePath ?? '/invite/${widget.page.profileKind}/$token';
    store.review = review;
    store.origin = origin;
    store.requestId = auth.newInvitationRequestId();
    store.resumeAfterLogin = false;

    FocusScope.of(context).unfocus();
  }

  Future<void> confirm() async {
    final store = pending;
    final review = store.review!;
    if (store.origin != auth.baseUrl ||
        (review['expiresAt'] as int) <= DateTime.now().millisecondsSinceEpoch) {
      await store.clear();
      if (mounted && editor.isCurrent)
        draft.error = context.tr.invitationExpired;
      return;
    }
    final action = store.resumeAfterLogin && session.isAuthenticated
        ? 'accept'
        : review['action'];
    if (action == 'switch_account' || action == 'sign_in') {
      if (action == 'switch_account') {
        await session.signOut();
        if (!mounted || !editor.isCurrent) return;
        if (!store.signInAfterSwitch) {
          await verify();
          return;
        }
        store.signInAfterSwitch = false;
        store.review?['action'] = 'sign_in';
      }
      if (!mounted || !editor.isCurrent) return;
      store.resumeAfterLogin = true;
      await widget.page.onContinueToLogin();
      return;
    }
    final terms = widget.terms.terms.value;
    final document = terms?.document;
    final result = await auth.completeInvitation({
      'claim': review['claim'],
      'requestId': store.requestId,
      if (action == 'register' &&
          terms?.enforced == true &&
          document != null &&
          widget.terms.termsAccepted.value)
        'termsAcceptance': {
          'version': document.version,
          'locale': document.locale,
          'accepted': true,
        },
      if (draft.secret != null) 'authenticatorCode': factor.text.trim(),
    });
    if (!mounted || !editor.isCurrent) return;
    if (result['state'] == 'enrollment_required') {
      draft.secret = result['secret'] as String;
      return;
    }
    draft.accepted = result;
    draft.secret = null;
    draft.contactConfirmed = false;
    factor.clear();
    await store.clear();
    if ((result['recoveryCodes'] as List?)?.isNotEmpty != true) await finish();
  }

  Future<void> finish() async {
    final owner = session;
    final snapshot = await auth.getSession();
    final user = snapshot.data?.user;
    if (user == null || await owner.completeSignIn(user) != null) {
      throw StateError('session');
    }
    if (!mounted || !editor.isCurrent) return;
    for (final profile in owner.availableProfiles.value) {
      if (profile.schoolId == draft.accepted?['schoolId'] &&
          profile.kind == widget.page.profileKind) {
        if (await owner.selectProfile(profile) != null) {
          throw StateError('profile');
        }
        if (mounted && editor.isCurrent) await widget.page.onAccepted();
        return;
      }
    }
    throw StateError('profile');
  }

  @override
  Widget buildEditor(BuildContext context) {
    final tr = context.tr;
    final review = pending.review;
    final kind = review?['kind'];
    final wrongApp = review != null && kind != widget.page.profileKind;
    final action = pending.resumeAfterLogin && session.isAuthenticated
        ? 'accept'
        : review?['action'];
    final currentAccount = review?['currentAccountMaskedContact'] as String?;
    return Scaffold(
      appBar: AppBar(title: Text(tr.invitationTitle)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(
                    child: EdayaBrandLogo(
                      variant: EdayaLogoVariant.vertical,
                      width: 112,
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (draft.error != null)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        draft.error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  if (draft.loading &&
                      review == null &&
                      draft.accepted == null) ...[
                    const SizedBox(height: 24),
                    const Center(child: CircularProgressIndicator()),
                  ] else if (draft.accepted != null) ...[
                    if (draft.accepted?['recoveryCodes'] case final List codes
                        when codes.isNotEmpty) ...[
                      Text(tr.saveRecoveryCodes),
                      SelectableText(codes.join('\n')),
                    ],
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      onPressed: draft.busy ? null : () => run(finish),
                      child: Text(tr.invitationContinue),
                    ),
                  ] else if (draft.standardSignInRequired) ...[
                    Text(tr.invitationStandardSignIn),
                    const SizedBox(height: 12),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      onPressed: draft.busy
                          ? null
                          : () => run(() async {
                              await session.signOut();
                              if (!mounted || !editor.isCurrent) return;
                              draft.standardSignInRequired = false;
                              await verify();
                            }),
                      child: Text(tr.invitationSignOutSwitch),
                    ),
                  ] else if (review == null) ...[
                    const SizedBox(height: 16),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      key: const Key('invitation-retry'),
                      onPressed: draft.busy ? null : () => run(verify),
                      child: Text(tr.retry),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      onPressed: draft.busy
                          ? null
                          : () async {
                              await pending.clear();
                              await widget.page.onContinueToLogin();
                            },
                      child: Text(tr.signInTitle),
                    ),
                  ] else ...[
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        '${review['schoolName']} · ${kind == 'teacher'
                            ? tr.teacherSpace
                            : kind == 'guardian'
                            ? tr.guardianSpace
                            : tr.messagingSchoolAuthor}',
                      ),
                    ),
                    Text(review['maskedContact'] as String),
                    const SizedBox(height: 16),
                    if (wrongApp)
                      Text(
                        kind == 'guardian' || kind == 'teacher'
                            ? (kind == 'guardian'
                                  ? tr.openGuardianInvitation
                                  : tr.openTeacherInvitation)
                            : tr.invitationWebRole,
                      )
                    else ...[
                      if (action == 'switch_account') ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Theme.of(
                              context,
                            ).colorScheme.errorContainer.withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(
                              EdayaTokens.radiusControl,
                            ),
                          ),
                          child: Text(
                            currentAccount != null && currentAccount.isNotEmpty
                                ? tr.invitationWrongAccountNamed(currentAccount)
                                : tr.invitationWrongAccount,
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (action == 'register') ...[
                        CheckboxListTile(
                          key: const Key('invitation-confirm-contact'),
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: draft.contactConfirmed,
                          onChanged: draft.busy
                              ? null
                              : (value) => editor.edit(
                                  (draft) =>
                                      draft.contactConfirmed = value ?? false,
                                ),
                          title: Text(
                            tr.invitationConfirmContact(
                              review['maskedContact'] as String,
                            ),
                          ),
                        ),
                        TermsAcceptance(
                          controller: widget.terms,
                          locale: Localizations.localeOf(context).languageCode,
                        ),
                      ],
                      if (draft.secret != null) ...[
                        Text(tr.authenticatorSetup),
                        SelectableText(draft.secret!),
                        TextField(
                          controller: factor,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(labelText: tr.otpLabel),
                        ),
                      ],
                      LWatch(
                        () => FilledButton(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(48, 48),
                          ),
                          key: const Key('auth-submit'),
                          onPressed:
                              draft.busy ||
                                  (action == 'register' &&
                                      (!draft.contactConfirmed ||
                                          !widget.terms.termsReady))
                              ? null
                              : () => run(confirm),
                          child: Text(
                            action == 'register'
                                ? tr.createAndAccept
                                : action == 'accept'
                                ? tr.invitationAcceptCta
                                : action == 'switch_account'
                                ? tr.invitationSignOutSwitch
                                : tr.invitationContinue,
                          ),
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

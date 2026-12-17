import 'dart:async';
import 'package:edaya_auth/edaya_auth.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';
import '../../app/preferences.dart';
import '../../design/edaya.dart';
import '../../session.dart';
import '../../shared/localization/labels.dart';
import '../../shared/widgets/components.dart';

enum LoginStep {
  contact,
  primary,
  registration,
  authenticator,
  enrollment,
  recoveryCodes,
}

class AdminLoginController extends LevitController
    with LevitTasksMixin, LevitTimeMixin, LevitAppLifecycleMixin {
  AdminLoginController(this.s);
  final AdminSession s;
  AuthClient get auth => s.auth;
  late final contact = own(TextEditingController());
  late final code = own(TextEditingController());
  final _busy = LxVar(false),
      _accepted = LxVar(false),
      _recovery = LxVar(false),
      _test = LxVar(false);
  final _channel = LxVar('email');
  final _error = LxVar('', isSensitive: true);
  final _terms = LxVar<AuthTerms?>(null, isSensitive: true);
  final _seconds = LxVar(0);
  final _phone = LxVar(false), _email = LxVar(false);
  LoginStep get step {
    if (auth.recoveryCodes.isNotEmpty) return LoginStep.recoveryCodes;
    if (auth.registration != null) return LoginStep.registration;
    if (auth.pendingStep == 'totp_required') return LoginStep.authenticator;
    if (auth.pendingStep == 'enrollment_required') return LoginStep.enrollment;
    return auth.primaryStatus == null ? LoginStep.contact : LoginStep.primary;
  }

  late final _methodsReady = lxComputed(
    () => terms != null && (phone || email) && !busy,
  );
  bool get canSubmit =>
      _methodsReady.value &&
      auth.registration?.eligible != false &&
      (step != LoginStep.contact && step != LoginStep.registration ||
          terms?.enforced == false ||
          accepted);
  OtpStatus? get otp => auth.primaryStatus;
  bool get canRetry => auth.canRetryOtpRequest;
  List<String> get codes => List.unmodifiable(auth.recoveryCodes);
  String? get enrollmentSecret => auth.enrollmentSecret;
  bool get eligible => auth.registration?.eligible == true;

  int get secondsRemaining => _seconds.value;
  bool get busy => _busy.value;
  bool get accepted => _accepted.value;
  bool get recovery => _recovery.value;
  bool get phone => _phone.value;
  bool get email => _email.value;
  bool get test => _test.value;
  AuthTerms? get terms => _terms.value;
  String get channel => _channel.value;
  String get error => _error.value;
  void accept(bool value) => _accepted.value = value;
  void chooseChannel(String value) => _channel.value = value;
  void toggleRecovery() {
    cancelCapture();
    code.clear();
    _recovery.value = !recovery;
  }

  void restart() {
    cancelCapture();
    auth.clearCredentials();
    _recovery.value = false;
    _accepted.value = false;
    code.clear();
    _error.value = '';
    unawaited(load());
  }

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
    startInterval('expiry', const Duration(seconds: 1), (_) => tick());
  }

  @override
  Future<void> onBeforeClose() async {
    // Stop callbacks synchronously before Levit waits for in-flight I/O.
    cancelAllTimers();
    await super.onBeforeClose();
  }

  void tick() {
    if (isClosed) return;
    final otp = auth.primaryStatus;
    _seconds.value = otp?.secondsRemaining ?? 0;
    if (otp != null &&
        DateTime.now().millisecondsSinceEpoch + otp.clockOffset >=
            otp.expiresAt &&
        code.text.isNotEmpty) {
      code.clear();
    }
  }

  void cancelCapture() => taskEngine.cancel('test-code');
  @override
  void onAppInactive() {
    if (isClosed) return;
    cancelCapture();
    code.clear();
  }

  @override
  void onAppHidden() => onAppInactive();
  @override
  void onAppPaused() => onAppInactive();

  Future<void> load() async {
    final locale = s.locale;
    _terms.value = null;
    _accepted.value = false;
    _error.value = '';
    await runLatestOrNull<void>('methods', (task) async {
      try {
        final methods = await auth.phoneDeliveryOptions();
        task.throwIfCancelled();
        final policy = await auth.getTerms(locale: locale);
        if (isClosed || task.isCancelled || locale != s.locale) return;
        if (policy.error != null) throw policy.error!;
        _phone.value = methods.available;
        _email.value = methods.emailAvailable;
        if (!phone) chooseChannel('email');
        if (!email) chooseChannel('phone');
        _terms.value = policy.data;
        if (!production && auth.testOtpEnabled) {
          final available = await auth.testingOtpAvailable().catchError(
            (_) => false,
          );
          if (!isClosed && !task.isCancelled) _test.value = available;
        }
      } catch (_) {
        if (!isClosed && !task.isCancelled) {
          _error.value = s.t(
            'Unable to load sign-in options',
            'Options de connexion indisponibles',
          );
        }
      }
    }, metadata: privateTask);
  }

  AuthTermsAcceptance? get consent => terms?.enforced == true && accepted
      ? AuthTermsAcceptance(
          version: terms!.document!.version,
          locale: terms!.document!.locale,
          accepted: true,
        )
      : null;
  Future<void> run([String action = 'next']) async {
    if (busy || isClosed || action == 'next' && !canSubmit) return;

    cancelCapture();
    _busy.value = true;
    _error.value = '';
    try {
      await runJoin<void>('authenticate', (task) async {
        try {
          AuthResult<dynamic> result;
          if (action == 'retry') {
            result = await auth.retryOtpRequest();
          } else if (action == 'status') {
            result = await auth.otpStatus();
          } else if (action == 'resend' || action == 'sms') {
            result = await auth.resendOtp(action: action);
          } else if (auth.registration != null) {
            result = await auth.completeRegistration(
              auth.registration!,
              consent,
            );
          } else if (auth.pendingStep == 'totp_required') {
            result = recovery
                ? await auth.recover(code.text.trim())
                : await auth.verifyTotp(code.text.trim());
          } else if (auth.pendingStep == 'enrollment_required') {
            result = auth.enrollmentSecret == null
                ? await auth.beginTotpEnrollment()
                : await auth.confirmTotp(code.text.trim());
          } else if (auth.primaryStatus != null) {
            result = await auth.verifyOtp(code.text.trim());
          } else {
            result = await auth.sendOtp(
              value: contact.text.trim(),
              channel: channel,
              locale: s.locale,
              termsAcceptance: consent,
            );
          }
          if (isClosed || task.isCancelled) return;
          if (action != 'status') code.clear();
          if (result.error?.code == 'enrollment_required') {
            _recovery.value = false;
            final setup = await auth.beginTotpEnrollment();
            if (setup.error != null) throw setup.error!;
          } else if (result.error != null &&
              ![
                'registration_required',
                'totp_required',
              ].contains(result.error!.code)) {
            throw result.error!;
          } else if (result.data is AuthUser && auth.recoveryCodes.isEmpty) {
            await s.restore();
          }
        } catch (e) {
          if (isClosed || task.isCancelled) return;
          _error.value = e is AuthError
              ? e.message
              : s.t(
                  'Verification failed. Retry.',
                  'Échec de vérification. Réessayez.',
                );
        } finally {
          if (!isClosed) {
            tick();
            _busy.value = false;
          }
        }
      }, metadata: privateTask);
    } on LevitTaskCancelledException {
      if (!isClosed) rethrow;
    }
  }

  Future<void> reveal() async {
    final challenge = auth.pendingChallenge!;
    await runLatestOrNull<void>('test-code', (task) async {
      try {
        final result = await auth.revealTestOtp(challenge);
        if (!isClosed &&
            !task.isCancelled &&
            result != null &&
            challenge == auth.pendingChallenge &&
            code.text.isEmpty &&
            result.expiresAt >
                DateTime.now().millisecondsSinceEpoch +
                    auth.primaryStatus!.clockOffset) {
          code.text = result.otp;
        }
      } catch (_) {
        if (!isClosed && !task.isCancelled) {
          _error.value = s.t('Code unavailable', 'Code indisponible');
        }
      }
    }, metadata: privateTask);
  }
}

class Login extends LScopedView<AdminLoginController> {
  const Login({super.key});
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<AdminLoginController>(
      () => AdminLoginController(scope.find<AdminSession>()),
    );
  }

  @override
  Widget buildView(BuildContext context, AdminLoginController controller) {
    final c = controller;
    final s = c.s,
        terms = c.terms,
        accepted = c.accepted,
        phone = c.phone,
        email = c.email;
    final busy = c.busy,
        recovery = c.recovery,
        test = c.test,
        channel = c.channel,
        error = c.error;
    final code = c.code, contact = c.contact, run = c.run, reveal = c.reveal;
    final t = s.t, otp = c.otp;
    final step = c.step;
    final totp = step == LoginStep.authenticator,
        enroll = step == LoginStep.enrollment;
    final start = step == LoginStep.contact,
        register = step == LoginStep.registration;
    final document = terms?.document;
    final canSubmit = c.canSubmit;
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Desk.group),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.inset,
            children: [
              Semantics(
                header: true,
                child: Text(
                  t('Platform sign in', 'Connexion à la plateforme'),
                  style: theme.textTheme.headlineLarge,
                ),
              ),
              if (start)
                Padding(
                  padding: const EdgeInsets.only(bottom: Desk.inset),
                  child: Text(
                    t(
                      'Use your operator account to access EDAYA Admin.',
                      'Utilisez votre compte opérateur pour accéder à EDAYA Admin.',
                    ),
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              if (c.codes.isNotEmpty) ...[
                Text(
                  t(
                    'Save your recovery codes',
                    'Enregistrez vos codes de récupération',
                  ),
                ),
                for (final value in c.codes) SelectableText(value),
                FilledButton(
                  onPressed: s.restore,
                  child: Text(
                    t('I saved my codes', 'J’ai enregistré mes codes'),
                  ),
                ),
              ] else if (terms == null) ...[
                if (error.isEmpty)
                  const LinearProgressIndicator()
                else
                  TextButton(
                    onPressed: c.load,
                    child: Text(t('Retry', 'Réessayer')),
                  ),
              ] else ...[
                if (start) ...[
                  if (email && phone)
                    choice(t('Method', 'Méthode'), channel, {
                      'email': t('Email', 'Courriel'),
                      'phone': t('Phone', 'Téléphone'),
                    }, c.chooseChannel),
                  TextField(
                    controller: contact,
                    keyboardType: channel == "email"
                        ? TextInputType.emailAddress
                        : TextInputType.phone,
                    enabled: !busy,
                    autofillHints: [
                      channel == 'email'
                          ? AutofillHints.email
                          : AutofillHints.telephoneNumber,
                    ],
                    decoration: InputDecoration(
                      isDense: false,
                      floatingLabelBehavior: FloatingLabelBehavior.always,
                      prefixIcon: Icon(
                        channel == 'email'
                            ? Icons.mail_outline
                            : Icons.phone_outlined,
                      ),
                      labelText: channel == 'email'
                          ? t('Email address', 'Adresse courriel')
                          : t('Phone number', 'Numéro de téléphone'),
                    ),
                    onSubmitted: (_) {
                      if (canSubmit) run();
                    },
                  ),
                ] else if (register)
                  Text(
                    c.eligible
                        ? t(
                            'No account exists. Create one to continue.',
                            'Aucun compte existant. Créez un compte pour continuer.',
                          )
                        : t(
                            'Account creation is unavailable',
                            'Création de compte indisponible',
                          ),
                  )
                else ...[
                  if (enroll && c.enrollmentSecret != null) ...[
                    Text(
                      t(
                        'Add this secret to your authenticator',
                        'Ajoutez cette clé à votre application d’authentification',
                      ),
                    ),
                    SelectableText(c.enrollmentSecret!),
                  ],
                  if (otp != null)
                    Text(
                      '${label(s, otp.channel)} · ${label(s, otp.delivery)}',
                    ),
                  if (!enroll || c.enrollmentSecret != null)
                    TextField(
                      key: ValueKey((step, recovery)),
                      controller: code,
                      enabled: !busy,
                      autofocus: true,
                      onChanged: (_) => c.cancelCapture(),
                      decoration: InputDecoration(
                        isDense: false,
                        floatingLabelBehavior: FloatingLabelBehavior.always,
                        labelText: recovery
                            ? t('Recovery code', 'Code de récupération')
                            : t('Verification code', 'Code de vérification'),
                      ),
                      onSubmitted: (_) {
                        if (canSubmit) run();
                      },
                    ),
                  if (otp != null && test)
                    TextButton(
                      onPressed: busy ? null : reveal,
                      child: Text(
                        t('Enter test code', 'Saisir le code de test'),
                      ),
                    ),
                  if (totp)
                    TextButton(
                      onPressed: busy ? null : c.toggleRecovery,
                      child: Text(
                        recovery
                            ? t(
                                'Use authenticator',
                                'Utiliser l’authentificateur',
                              )
                            : t(
                                'Use a recovery code',
                                'Utiliser un code de récupération',
                              ),
                      ),
                    ),
                ],
                if ((start || register) &&
                    terms.enforced &&
                    document != null) ...[
                  ExpansionTile(
                    title: Text(document.title),
                    children: [
                      for (final section in document.sections)
                        ListTile(
                          title: Text(section.heading),
                          subtitle: Text(section.paragraphs.join('\n')),
                        ),
                    ],
                  ),
                  CheckboxListTile(
                    value: accepted,
                    title: Text(
                      t('I accept the terms', 'J’accepte les conditions'),
                    ),
                    onChanged: (v) => c.accept(v!),
                  ),
                ],
                FilledButton(
                  onPressed: canSubmit ? () => run() : null,
                  child: Text(
                    !register
                        ? t('Continue', 'Continuer')
                        : t('Create account', 'Créer le compte'),
                  ),
                ),
                if (otp != null)
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: Desk.related,
                    runSpacing: Desk.related,
                    children: [
                      TextButton(
                        onPressed:
                            busy ||
                                c.secondsRemaining > 0 ||
                                ['pending', 'uncertain'].contains(otp.delivery)
                            ? null
                            : () => run('resend'),
                        child: Text(
                          '${t('Resend', 'Renvoyer')}${c.secondsRemaining > 0 ? ' (${c.secondsRemaining}s)' : ''}',
                        ),
                      ),
                      TextButton(
                        onPressed: busy ? null : () => run('status'),
                        child: Text(t('Check status', 'Vérifier l’état')),
                      ),
                      if (otp.canSms)
                        TextButton(
                          onPressed: busy ? null : () => run('sms'),
                          child: const Text('SMS'),
                        ),
                    ],
                  ),
                if (c.canRetry)
                  TextButton(
                    onPressed: busy ? null : () => run('retry'),
                    child: Text(t('Retry', 'Réessayer')),
                  ),
                if (!start)
                  TextButton(
                    onPressed: busy ? null : c.restart,
                    child: Text(t('Start over', 'Recommencer')),
                  ),
              ],
              if (busy) const LinearProgressIndicator(),
              if (error.isNotEmpty) problem(context, error),
              ApiSettings(s, enabled: !busy),
            ],
          ),
        ),
      ),
    );
  }
}

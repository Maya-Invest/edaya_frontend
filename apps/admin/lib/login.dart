part of 'main.dart';

class Login extends StatefulWidget {
  const Login(this.session, {super.key});
  final AdminSession session;
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> with WidgetsBindingObserver {
  AdminSession get s => widget.session;
  AuthClient get auth => s.auth;
  final contact = TextEditingController(), code = TextEditingController();
  bool busy = false,
      phone = false,
      email = false,
      accepted = false,
      recovery = false,
      test = false;
  AuthTerms? terms;
  String channel = 'email', error = '', locale = '';
  int loadId = 0, capture = 0;
  Timer? clock;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    clock = Timer.periodic(const Duration(seconds: 1), (_) {
      final otp = auth.primaryStatus;
      if (otp != null) {
        if (DateTime.now().millisecondsSinceEpoch + otp.clockOffset >=
                otp.expiresAt &&
            code.text.isNotEmpty) {
          code.clear();
        }
        setState(() {});
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      capture++;
      code.clear();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (locale != Localizations.localeOf(context).languageCode) {
      locale = s.locale;
      load();
    }
  }

  @override
  void dispose() {
    clock?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    code.dispose();
    contact.dispose();
    super.dispose();
  }

  Future<void> load() async {
    final id = ++loadId;
    terms = null;
    accepted = false;
    error = '';
    try {
      final methods = await auth.phoneDeliveryOptions();
      final policy = await auth.getTerms(locale: locale);
      if (!mounted || id != loadId) return;
      if (policy.error != null) throw policy.error!;
      phone = methods.available;
      email = methods.emailAvailable;
      if (!phone) channel = 'email';
      if (!email) channel = 'phone';
      setState(() => terms = policy.data);
      if (!production && auth.testOtpEnabled) {
        final available = await auth.testingOtpAvailable().catchError(
          (_) => false,
        );
        if (mounted && id == loadId) setState(() => test = available);
      }
    } catch (_) {
      if (mounted && id == loadId) {
        setState(
          () => error = s.t(
            'Unable to load sign-in options',
            'Options de connexion indisponibles',
          ),
        );
      }
    }
  }

  AuthTermsAcceptance? get consent => terms?.enforced == true && accepted
      ? AuthTermsAcceptance(
          version: terms!.document!.version,
          locale: terms!.document!.locale,
          accepted: true,
        )
      : null;
  Future<void> run([String action = 'next']) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = '';
    });
    try {
      AuthResult<dynamic> result;
      if (action == 'retry') {
        result = await auth.retryOtpRequest();
      } else if (action == 'status') {
        result = await auth.otpStatus();
      } else if (action == 'resend' || action == 'sms') {
        result = await auth.resendOtp(action: action);
      } else if (auth.registration != null) {
        result = await auth.completeRegistration(auth.registration!, consent);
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
      if (!mounted) return;
      if (action != 'status') code.clear();
      if (result.error?.code == 'enrollment_required') {
        recovery = false;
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
      error = e is AuthError
          ? e.message
          : s.t(
              'Verification failed. Retry.',
              'Échec de vérification. Réessayez.',
            );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> reveal() async {
    final challenge = auth.pendingChallenge!;
    final id = ++capture;
    try {
      final result = await auth.revealTestOtp(challenge);
      if (mounted &&
          id == capture &&
          result != null &&
          challenge == auth.pendingChallenge &&
          code.text.isEmpty &&
          result.expiresAt >
              DateTime.now().millisecondsSinceEpoch +
                  auth.primaryStatus!.clockOffset) {
        code.text = result.otp;
      }
    } catch (_) {
      if (mounted) {
        setState(() => error = s.t('Code unavailable', 'Code indisponible'));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = s.t, otp = auth.primaryStatus, offer = auth.registration;
    final totp = auth.pendingStep == 'totp_required',
        enroll = auth.pendingStep == 'enrollment_required';
    final start = offer == null && otp == null && !totp && !enroll;
    final document = terms?.document;
    final canSubmit =
        terms != null &&
        !busy &&
        (phone || email) &&
        offer?.eligible != false &&
        (!(start || offer != null) || terms!.enforced == false || accepted);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Panel(
            children: [
              const Center(
                child: EdayaBrandLogo(
                  variant: EdayaLogoVariant.symbol,
                  width: 54,
                ),
              ),
              Text(
                t('Platform sign in', 'Connexion à la plateforme'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              if (auth.recoveryCodes.isNotEmpty) ...[
                Text(
                  t(
                    'Save your recovery codes',
                    'Enregistrez vos codes de récupération',
                  ),
                ),
                for (final value in auth.recoveryCodes) SelectableText(value),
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
                    onPressed: () => setState(() {
                      load();
                    }),
                    child: Text(t('Retry', 'Réessayer')),
                  ),
              ] else ...[
                if (start) ...[
                  if (email && phone)
                    choice(t('Method', 'Méthode'), channel, {
                      'email': t('Email', 'Courriel'),
                      'phone': t('Phone', 'Téléphone'),
                    }, (v) => setState(() => channel = v)),
                  TextField(
                    controller: contact,
                    enabled: !busy,
                    autofillHints: [
                      channel == 'email'
                          ? AutofillHints.email
                          : AutofillHints.telephoneNumber,
                    ],
                    decoration: InputDecoration(
                      labelText: channel == 'email'
                          ? t('Email address', 'Adresse courriel')
                          : t('Phone number', 'Numéro de téléphone'),
                    ),
                    onSubmitted: (_) {
                      if (canSubmit) run();
                    },
                  ),
                ] else if (offer != null)
                  Text(
                    offer.eligible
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
                  if (enroll && auth.enrollmentSecret != null) ...[
                    Text(
                      t(
                        'Add this secret to your authenticator',
                        'Ajoutez cette clé à votre application d’authentification',
                      ),
                    ),
                    SelectableText(auth.enrollmentSecret!),
                  ],
                  if (otp != null)
                    Text('${otp.channel} · ${label(s, otp.delivery)}'),
                  if (!enroll || auth.enrollmentSecret != null)
                    TextField(
                      key: ValueKey((auth.pendingStep, recovery)),
                      controller: code,
                      enabled: !busy,
                      autofocus: true,
                      onChanged: (_) => capture++,
                      decoration: InputDecoration(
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
                      onPressed: busy
                          ? null
                          : () => setState(() {
                              code.clear();
                              recovery = !recovery;
                            }),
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
                if ((start || offer != null) &&
                    terms!.enforced &&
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
                    onChanged: (v) => setState(() => accepted = v!),
                  ),
                ],
                FilledButton(
                  onPressed: canSubmit ? () => run() : null,
                  child: Text(
                    offer == null
                        ? t('Continue', 'Continuer')
                        : t('Create account', 'Créer le compte'),
                  ),
                ),
                if (otp != null)
                  Wrap(
                    children: [
                      TextButton(
                        onPressed:
                            busy ||
                                otp.secondsRemaining > 0 ||
                                ['pending', 'uncertain'].contains(otp.delivery)
                            ? null
                            : () => run('resend'),
                        child: Text(
                          '${t('Resend', 'Renvoyer')}${otp.secondsRemaining > 0 ? ' (${otp.secondsRemaining}s)' : ''}',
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
                if (auth.canRetryOtpRequest)
                  TextButton(
                    onPressed: busy ? null : () => run('retry'),
                    child: Text(t('Retry', 'Réessayer')),
                  ),
                if (!start)
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => setState(() {
                            auth.clearCredentials();
                            recovery = false;
                            accepted = false;
                            code.clear();
                            error = '';
                          }),
                    child: Text(t('Start over', 'Recommencer')),
                  ),
              ],
              if (busy) const LinearProgressIndicator(),
              if (error.isNotEmpty) problem(context, error),
              if (!busy) ApiSettings(s),
            ],
          ),
        ),
      ),
    );
  }
}

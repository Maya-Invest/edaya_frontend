import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../demo/demo_store.dart';
import '../features/settings/app_settings_models.dart';
import '../features/settings/app_settings_storage.dart';
import '../l10n/l10n_extension.dart';
import '../ui/edaya_brand_logo.dart';
import '../ui/edaya_startup_screen.dart';
import 'edaya_tokens.g.dart';
import 'mobile_upgrade.dart';
import 'theme.dart';

/// Keep the live session and router unmounted until discovery completes.
class MobileUpgradeGate extends StatefulWidget {
  const MobileUpgradeGate({
    super.key,
    required this.role,
    required this.child,
    this.openStore = _openStore,
  });
  final DemoRole role;
  final Widget child;
  final Future<bool> Function(Uri) openStore;

  static Future<bool> _openStore(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

  @override
  State<MobileUpgradeGate> createState() => _MobileUpgradeGateState();
}

class _MobileUpgradeGateState extends State<MobileUpgradeGate> {
  AppLifecycleListener? _listener;
  bool? _required;
  bool _opening = false;
  bool _failed = false;

  Future<void> _open(Uri uri) async {
    setState(() => _opening = true);
    var opened = false;
    try {
      opened = await widget.openStore(uri);
    } on Exception {
      // The platform can throw instead of returning false.
    }
    if (!mounted) return;
    setState(() {
      _opening = false;
      _failed = !opened;
    });
  }

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    if (_required == true) setState(() => _required = null);
    final required = await requiresMobileUpgrade(widget.role);
    if (!mounted) return;
    if (required) {
      _listener ??= AppLifecycleListener(
        onResume: () {
          if (_required == true) _check();
        },
      );
    } else {
      _listener?.dispose();
      _listener = null;
    }
    setState(() => _required = required);
  }

  @override
  void dispose() {
    _listener?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_required == false) return widget.child;
    final settings = AppSettingsStorage.initial('');
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: settings.theme.themeMode,
      locale: settings.language.locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, _) =>
          _required == null ? const EdayaStartupScreen() : _page(context),
    );
  }

  Widget _page(BuildContext context) {
    final tr = context.tr;
    final errorColor = Theme.of(context).colorScheme.error;
    final teacher = widget.role == DemoRole.teacher;
    final app = teacher ? tr.appTitleTeacher : tr.appTitleGuardian;
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    final store = Uri.parse(
      ios
          ? (teacher
                ? 'https://apps.apple.com/ca/app/edaya-prof/id6834696139?l=fr-CA'
                : 'https://apps.apple.com/ca/app/edaya/id6834685070?l=fr-CA')
          : 'https://play.google.com/store/apps/details?id=ca.mayainvest.edaya.${widget.role.name}',
    );
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(EdayaTokens.spaceXl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const EdayaBrandLogo(variant: EdayaLogoVariant.vertical),
                  const SizedBox(height: EdayaTokens.spaceXl),
                  Semantics(
                    header: true,
                    child: Text(
                      tr.upgradeRequired,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                  const SizedBox(height: EdayaTokens.spaceLg),
                  Text(
                    tr.upgradeInstructions(app),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: EdayaTokens.spaceXl),
                  FilledButton(
                    onPressed: _opening ? null : () => _open(store),
                    child: Text(
                      ios ? tr.upgradeApple : tr.upgradePlay,
                      textAlign: TextAlign.center,
                    ),
                  ),
                  if (_failed) ...[
                    const SizedBox(height: EdayaTokens.spaceMd),
                    Semantics(
                      liveRegion: true,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: EdayaTokens.spaceSm,
                        children: [
                          Icon(Icons.error_outline, color: errorColor),
                          Expanded(
                            child: Text(
                              tr.upgradeStoreFailed(app),
                              style: TextStyle(color: errorColor),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: EdayaTokens.spaceSm),
                  TextButton(onPressed: _check, child: Text(tr.retry)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
